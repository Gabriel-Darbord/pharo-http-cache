"
I am a body that is read once, from its start to its end: a binary read stream that never holds more than a block in memory.

	body := HTTPCacheBytesBody on: 'hello' asByteArray.
	body upToEnd utf8Decoded

A subclass says where the bytes come from, with readSome:startingAt:count:, which answers 0 only at the end.

My endAction is run once, when I was read to my end or when I was closed, with whether I was read to my end.
"
Class {
	#name : 'HTTPCacheBody',
	#superclass : 'Object',
	#instVars : [
		'buffer',
		'position',
		'limit',
		'endAction',
		'isDone'
	],
	#category : 'HTTPCache-Core-Bodies',
	#package : 'HTTPCache-Core',
	#tag : 'Bodies'
}

{ #category : 'testing' }
HTTPCacheBody >> atEnd [

	position < limit ifTrue: [ ^ false ].
	isDone ifTrue: [ ^ true ].
	self fillBuffer.
	^ position = limit
]

{ #category : 'accessing' }
HTTPCacheBody >> bufferSize [

	^ 16384
]

{ #category : 'closing' }
HTTPCacheBody >> close [
	"Give up what was not read."

	position := limit := 0.
	self finish: false
]

{ #category : 'reading' }
HTTPCacheBody >> drain [
	"Read me to my end and forget the bytes."

	| block |
	block := ByteArray new: 65536.
	[ (self readAvailableInto: block startingAt: 1 count: block size) = 0 ] whileFalse
]

{ #category : 'accessing' }
HTTPCacheBody >> endAction: aBlock [
	"The block is given true when I was read to my end, false when I was closed before."

	endAction := aBlock
]

{ #category : 'private' }
HTTPCacheBody >> fillBuffer [

	buffer ifNil: [ buffer := ByteArray new: self bufferSize ].
	position := 0.
	limit := 0.
	limit := self pull: buffer startingAt: 1 count: buffer size
]

{ #category : 'private' }
HTTPCacheBody >> finish: isComplete [

	isDone ifTrue: [ ^ self ].
	isDone := true.
	endAction ifNotNil: [ :action |
			endAction := nil.
			action value: isComplete ]
]

{ #category : 'initialization' }
HTTPCacheBody >> initialize [

	super initialize.
	position := limit := 0.
	isDone := false
]

{ #category : 'testing' }
HTTPCacheBody >> isBinary [

	^ true
]

{ #category : 'private' }
HTTPCacheBody >> isConnection: aBinaryStream [
	"Zinc uses one of these two, and the program can choose which."

	^ (aBinaryStream isKindOf: SocketStream) or: [ aBinaryStream isKindOf: ZdcAbstractSocketStream ]
]

{ #category : 'testing' }
HTTPCacheBody >> isExhausted [
	"Is it known, without reading, that there is no more?"

	^ self subclassResponsibility
]

{ #category : 'reading' }
HTTPCacheBody >> next [

	self atEnd ifTrue: [ ^ nil ].
	position := position + 1.
	^ buffer at: position
]

{ #category : 'reading' }
HTTPCacheBody >> next: count [

	| result read |
	result := ByteArray new: count.
	read := self readInto: result startingAt: 1 count: count.
	^ read = count
		  ifTrue: [ result ]
		  ifFalse: [ result first: read ]
]

{ #category : 'reading' }
HTTPCacheBody >> next: count into: aCollection [

	| read |
	read := self readInto: aCollection startingAt: 1 count: count.
	^ read = aCollection size
		  ifTrue: [ aCollection ]
		  ifFalse: [ aCollection first: read ]
]

{ #category : 'reading' }
HTTPCacheBody >> peek [

	self atEnd ifTrue: [ ^ nil ].
	^ buffer at: position + 1
]

{ #category : 'private' }
HTTPCacheBody >> pull: aByteArray startingAt: start count: count [
	"Read from where my bytes come from, and notice the end as soon as it is known."

	| read |
	(isDone or: [ count = 0 ]) ifTrue: [ ^ 0 ].
	read := self readSome: aByteArray startingAt: start count: count.
	(read = 0 or: [ self isExhausted ]) ifTrue: [ self finish: true ].
	^ read
]

{ #category : 'private' }
HTTPCacheBody >> read: aByteArray startingAt: start count: count from: aBinaryStream [
	"A connection gives what has come, so that a slow body is passed on as it comes. Any other stream gives all that was asked for."

	^ (self isConnection: aBinaryStream)
		  ifTrue: [ aBinaryStream readAvailableInto: aByteArray startingAt: start count: count ]
		  ifFalse: [ aBinaryStream readInto: aByteArray startingAt: start count: count ]
]

{ #category : 'reading' }
HTTPCacheBody >> readAvailableInto: aCollection startingAt: start count: count [
	"Read some bytes, as many as come at once, and answer how many: 0 only at the end."

	| read |
	(position = limit and: [ count >= self bufferSize and: [ aCollection class isBytes ] ]) ifTrue: [
		^ self pull: aCollection startingAt: start count: count ].
	(position = limit and: [ self atEnd ]) ifTrue: [ ^ 0 ].
	read := limit - position min: count.
	aCollection
		replaceFrom: start
		to: start + read - 1
		with: buffer
		startingAt: position + 1.
	position := position + read.
	^ read
]

{ #category : 'reading' }
HTTPCacheBody >> readInto: aCollection startingAt: start count: count [
	"Read count bytes, fewer only at the end, and answer how many."

	| total |
	total := 0.
	[ total < count ] whileTrue: [
			| read |
			read := self readAvailableInto: aCollection startingAt: start + total count: count - total.
			read = 0 ifTrue: [ ^ total ].
			total := total + read ].
	^ total
]

{ #category : 'reading' }
HTTPCacheBody >> readSome: aByteArray startingAt: start count: count [
	"Read up to count bytes, and answer how many: 0 only at the end."

	^ self subclassResponsibility
]

{ #category : 'accessing' }
HTTPCacheBody >> size [
	"Answer my size where it is known before reading, or nil."

	^ nil
]

{ #category : 'reading' }
HTTPCacheBody >> skip: count [

	count timesRepeat: [ self next ]
]

{ #category : 'reading' }
HTTPCacheBody >> upToEnd [
	"The size helps allocate the result. HTTP/2 can still reset the stream after the last promised byte."

	self size ifNotNil: [ :size |
			size <= self wholeReadLimit ifTrue: [
					| bytes |
					bytes := self next: size.
					self atEnd ifFalse: [ HTTPCacheIncomplete signal: 'More bytes than promised' ].
					^ bytes ] ].
	^ ByteArray streamContents: [ :output | self writeOn: output ]
]

{ #category : 'private' }
HTTPCacheBody >> wholeReadLimit [
	"A size that a server says can be a lie. Up to this size it is believed before the bytes are there."

	^ 16 * 1024 * 1024
]

{ #category : 'reading' }
HTTPCacheBody >> writeOn: aBinaryStream [
	"Each block is sent before the next one is read: a SocketStream keeps in memory all that was not flushed."

	| block read |
	block := ByteArray new: 65536.
	[ (read := self readAvailableInto: block startingAt: 1 count: block size) > 0 ] whileTrue: [
			aBinaryStream
				next: read putAll: block startingAt: 1;
				flush ]
]
