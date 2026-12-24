"
I am an answer as the bytes of HTTP/1.1, so that Zinc reads it as if it came from a connection, with the reader that its user chose:

	ZnResponse readFrom: (HTTPCacheAnswerStream on: anHTTPCacheResponse)

I never hold more than a block. A body whose size is not known goes with the chunked coding.
"
Class {
	#name : 'HTTPCacheAnswerStream',
	#superclass : 'HTTPCacheBody',
	#instVars : [
		'body',
		'pending',
		'index',
		'isFramed',
		'isOver'
	],
	#category : 'HTTPCache-Core-Zinc',
	#package : 'HTTPCache-Core',
	#tag : 'Zinc'
}

{ #category : 'instance creation' }
HTTPCacheAnswerStream class >> on: aResponse [

	^ self new on: aResponse
]

{ #category : 'private' }
HTTPCacheAnswerStream >> finish: isComplete [
	"A body of no byte is read to its end too, so that it is stored."

	isDone ifTrue: [ ^ self ].
	super finish: isComplete.
	body ifNil: [ ^ self ].
	isComplete
		ifTrue: [ body drain ]
		ifFalse: [ body close ]
]

{ #category : 'closing' }
HTTPCacheAnswerStream >> finishReading [
	"Some readers stop before the end, because what they decode ends before: gzip does. Read a small rest, so that the answer is stored and the connection stays of use. Give up a large one."

	| block left read |
	block := ByteArray new: 4096.
	left := 65536.
	[
		[
			read := self readAvailableInto: block startingAt: 1 count: block size.
			read > 0 and: [ left > 0 ] ] whileTrue: [ left := left - read ] ]
		on: NetworkError , HTTPCacheLostContent
		do: [ :error | error return: nil ].
	self close
]

{ #category : 'testing' }
HTTPCacheAnswerStream >> isExhausted [

	^ index = pending size and: [ isOver and: [ isFramed or: [ body isNil or: [ body isExhausted ] ] ] ]
]

{ #category : 'initialization' }
HTTPCacheAnswerStream >> on: aResponse [

	| fields |
	body := aResponse body.
	isFramed := body isNotNil and: [ body size isNil ].
	isOver := isFramed not.
	fields := aResponse fields withoutHopByHop.
	isFramed ifTrue: [ fields remove: 'Content-Length' ].
	isFramed ifTrue: [ fields at: 'Transfer-Encoding' put: 'chunked' ].
	body ifNotNil: [ body size ifNotNil: [ :size | fields at: 'Content-Length' put: size printString ] ].
	self pend: (ByteArray streamContents: [ :stream | (HTTPCacheWire on: stream) writeHeadOf: aResponse fields: fields ])
]

{ #category : 'private' }
HTTPCacheAnswerStream >> pend: aByteArray [

	pending := aByteArray.
	index := 0
]

{ #category : 'private' }
HTTPCacheAnswerStream >> pendChunk [

	| block read |
	block := ByteArray new: self bufferSize.
	read := body readAvailableInto: block startingAt: 1 count: block size.
	isOver := read = 0.
	self pend: (ByteArray streamContents: [ :stream |
				 stream
					 nextPutAll: (read printStringBase: 16) asByteArray;
					 nextPutAll: String crlf asByteArray;
					 next: read putAll: block startingAt: 1;
					 nextPutAll: String crlf asByteArray ])
]

{ #category : 'reading' }
HTTPCacheAnswerStream >> readSome: aByteArray startingAt: start count: count [

	| read |
	index = pending size ifTrue: [
			isFramed ifFalse: [
					body ifNil: [ ^ 0 ].
					^ body readAvailableInto: aByteArray startingAt: start count: count ].
			isOver ifTrue: [ ^ 0 ].
			self pendChunk ].
	read := pending size - index min: count.
	aByteArray
		replaceFrom: start
		to: start + read - 1
		with: pending
		startingAt: index + 1.
	index := index + read.
	^ read
]
