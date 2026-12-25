"
I am a body with the chunked transfer coding (RFC 9112 section 7.1). I give the bytes without the coding, and drop the trailer section.

A chunk of any size is read piece by piece. ZnChunkedReadStream keeps a whole chunk in memory, and takes a closed connection as the end.

	HTTPCacheChunkedBody on: aBinaryStream
"
Class {
	#name : 'HTTPCacheChunkedBody',
	#superclass : 'HTTPCacheBody',
	#instVars : [
		'stream',
		'chunkRemaining',
		'isExhausted'
	],
	#category : 'HTTPCache-Core-Bodies',
	#package : 'HTTPCache-Core',
	#tag : 'Bodies'
}

{ #category : 'instance creation' }
HTTPCacheChunkedBody class >> on: aStream [

	^ self new on: aStream
]

{ #category : 'testing' }
HTTPCacheChunkedBody >> isExhausted [

	^ isExhausted
]

{ #category : 'initialization' }
HTTPCacheChunkedBody >> on: aStream [

	stream := aStream.
	chunkRemaining := 0.
	isExhausted := false
]

{ #category : 'private' }
HTTPCacheChunkedBody >> readChunkSize [
	"After the last chunk, of size 0, comes the trailer section. RFC 9111 section 3.1 lets a cache drop it."

	| digits |
	digits := (self readLine copyUpTo: $;) trimBoth.
	(digits isNotEmpty and: [ digits size <= 15 and: [ digits allSatisfy: [ :each | each digitValue between: 0 and: 15 ] ] ])
		ifFalse: [ HTTPCacheIncomplete signal: 'A chunk has no size' ].
	chunkRemaining := Integer readFrom: digits asUppercase base: 16.
	chunkRemaining = 0 ifTrue: [
			[ self readLine isEmpty ] whileFalse.
			isExhausted := true ]
]

{ #category : 'private' }
HTTPCacheChunkedBody >> readLine [

	| line byte |
	line := WriteStream on: String new.
	[
		byte := HTTPCacheIncomplete during: [ stream next ].
		byte ifNil: [ HTTPCacheIncomplete signal: 'The connection closed before the last chunk' ].
		byte = 10 ] whileFalse: [
			line position > 8192 ifTrue: [ HTTPCacheIncomplete signal: 'A line of the chunked coding is too long' ].
			line nextPut: (Character value: byte) ].
	^ line contents withoutSuffix: String cr
]

{ #category : 'reading' }
HTTPCacheChunkedBody >> readSome: aByteArray startingAt: start count: count [

	| read |
	isExhausted ifTrue: [ ^ 0 ].
	chunkRemaining = 0 ifTrue: [ self readChunkSize ].
	isExhausted ifTrue: [ ^ 0 ].
	read := HTTPCacheIncomplete during: [
			        self
				        read: aByteArray
				        startingAt: start
				        count: (count min: chunkRemaining)
				        from: stream ].
	read = 0 ifTrue: [ HTTPCacheIncomplete signal: 'The connection closed inside of a chunk' ].
	chunkRemaining := chunkRemaining - read.
	chunkRemaining = 0 ifTrue: [ self readLine ifNotEmpty: [ HTTPCacheIncomplete signal: 'A chunk is longer than its size' ] ].
	^ read
]
