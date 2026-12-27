"
I stand for a SocketStream, which keeps in memory what was not flushed. I say how much that was at most.

	stream := HTTPCacheUnsentStream new.
	body writeOn: stream.
	stream mostUnsent
"
Class {
	#name : 'HTTPCacheUnsentStream',
	#superclass : 'Object',
	#instVars : [
		'unsent',
		'mostUnsent'
	],
	#category : 'HTTPCache-Tests-Parts',
	#package : 'HTTPCache-Tests',
	#tag : 'Parts'
}

{ #category : 'writing' }
HTTPCacheUnsentStream >> flush [

	unsent := 0
]

{ #category : 'initialization' }
HTTPCacheUnsentStream >> initialize [

	super initialize.
	unsent := mostUnsent := 0
]

{ #category : 'accessing' }
HTTPCacheUnsentStream >> mostUnsent [

	^ mostUnsent
]

{ #category : 'writing' }
HTTPCacheUnsentStream >> next: count putAll: aCollection startingAt: start [

	unsent := unsent + count.
	mostUnsent := mostUnsent max: unsent
]

{ #category : 'writing' }
HTTPCacheUnsentStream >> nextPutAll: aCollection [

	self next: aCollection size putAll: aCollection startingAt: 1
]
