"
I read from the stream of an H2Exchange. Its readInto:startingAt:count: gives what has arrived, while the stream of the Zinc entity waits for the full count. Only END_STREAM proves the body complete, even when Content-Length bytes have arrived. Closing early cancels just this stream.
"
Class {
	#name : 'HTTPCacheHTTP2Body',
	#superclass : 'HTTPCacheBody',
	#instVars : [
		'stream',
		'size'
	],
	#category : 'HTTPCache-Core-Bodies',
	#package : 'HTTPCache-Core',
	#tag : 'Bodies'
}

{ #category : 'instance creation' }
HTTPCacheHTTP2Body class >> on: aStream size: anIntegerOrNil [

	^ self new on: aStream size: anIntegerOrNil
]

{ #category : 'private' }
HTTPCacheHTTP2Body >> finish: isComplete [

	isDone ifTrue: [ ^ self ].
	super finish: isComplete.
	isComplete ifFalse: [ stream cancel ]
]

{ #category : 'testing' }
HTTPCacheHTTP2Body >> isExhausted [

	^ stream isWithoutBody
]

{ #category : 'initialization' }
HTTPCacheHTTP2Body >> on: aStream size: anIntegerOrNil [

	stream := aStream.
	size := anIntegerOrNil
]

{ #category : 'reading' }
HTTPCacheHTTP2Body >> readSome: aByteArray startingAt: start count: count [

	^ stream readInto: aByteArray startingAt: start count: count
]

{ #category : 'accessing' }
HTTPCacheHTTP2Body >> size [

	^ size
]
