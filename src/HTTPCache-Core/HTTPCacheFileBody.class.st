"
I am a body that is read from a file, block by block. No byte is given before the checksum of its block was compared: a file that is not what was written is an HTTPCacheIncomplete, and never wrong bytes.

I am made by an HTTPCacheFileContent.
"
Class {
	#name : 'HTTPCacheFileBody',
	#superclass : 'HTTPCacheBody',
	#instVars : [
		'content',
		'stream',
		'index',
		'last',
		'block',
		'blockNumber'
	],
	#category : 'HTTPCache-Core-Bodies',
	#package : 'HTTPCache-Core',
	#tag : 'Bodies'
}

{ #category : 'instance creation' }
HTTPCacheFileBody class >> on: aContent stream: aStream from: firstIndex to: lastIndex [

	^ self new
		  on: aContent
		  stream: aStream
		  from: firstIndex
		  to: lastIndex;
		  yourself
]

{ #category : 'private' }
HTTPCacheFileBody >> blockAtIndex [
	"Answer the block with the byte that I read next."

	| number |
	number := index // content class blockSize.
	blockNumber = number ifFalse: [
			block := content block: number from: stream.
			blockNumber := number ].
	^ block
]

{ #category : 'private' }
HTTPCacheFileBody >> finish: isComplete [

	isDone ifTrue: [ ^ self ].
	stream close.
	block := nil.
	blockNumber := nil.
	super finish: isComplete
]

{ #category : 'testing' }
HTTPCacheFileBody >> isExhausted [

	^ index > last
]

{ #category : 'initialization' }
HTTPCacheFileBody >> on: aContent stream: aStream from: firstIndex to: lastIndex [

	content := aContent.
	stream := aStream.
	index := firstIndex.
	last := lastIndex
]

{ #category : 'reading' }
HTTPCacheFileBody >> openFirstBlock [

	self isExhausted ifFalse: [ self blockAtIndex ]
]

{ #category : 'reading' }
HTTPCacheFileBody >> readSome: aByteArray startingAt: start count: count [

	| from read |
	self isExhausted ifTrue: [ ^ 0 ].
	self blockAtIndex.
	from := index \\ content class blockSize.
	read := (last - index + 1 min: count) min: block size - from.
	aByteArray
		replaceFrom: start
		to: start + read - 1
		with: block
		startingAt: from + 1.
	index := index + read.
	^ read
]

{ #category : 'accessing' }
HTTPCacheFileBody >> size [

	^ last - index + 1 + (limit - position)
]
