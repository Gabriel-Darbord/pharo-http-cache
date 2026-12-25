"
I am a body whose size was said before, by Content-Length. A connection that closes before is an error, never an end.

	HTTPCacheLengthBody on: aBinaryStream size: 5
"
Class {
	#name : 'HTTPCacheLengthBody',
	#superclass : 'HTTPCacheBody',
	#instVars : [
		'stream',
		'remaining',
		'size'
	],
	#category : 'HTTPCache-Core-Bodies',
	#package : 'HTTPCache-Core',
	#tag : 'Bodies'
}

{ #category : 'instance creation' }
HTTPCacheLengthBody class >> on: aStream size: anInteger [

	^ self new on: aStream size: anInteger
]

{ #category : 'testing' }
HTTPCacheLengthBody >> isExhausted [

	^ remaining = 0
]

{ #category : 'initialization' }
HTTPCacheLengthBody >> on: aStream size: anInteger [

	stream := aStream.
	size := remaining := anInteger
]

{ #category : 'reading' }
HTTPCacheLengthBody >> readSome: aByteArray startingAt: start count: count [

	| read |
	remaining = 0 ifTrue: [ ^ 0 ].
	read := HTTPCacheIncomplete during: [
			        self
				        read: aByteArray
				        startingAt: start
				        count: (count min: remaining)
				        from: stream ].
	read = 0 ifTrue: [
			HTTPCacheIncomplete signal: ('{1} bytes of {2} did not come' format: {
						 remaining.
						 size }) ].
	remaining := remaining - read.
	^ read
]

{ #category : 'accessing' }
HTTPCacheLengthBody >> size [

	^ size
]
