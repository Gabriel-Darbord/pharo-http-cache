"
I am a body on its way from the server to a client, that a store writes down as it passes. At its end the writer commits, before the reader gets the last bytes: who asks again after reading finds the answer stored. When the body breaks or is given up, the writer abandons.

A writer that fails does not disturb the reader.

	HTTPCacheRecordedBody on: aBody writer: aWriter
"
Class {
	#name : 'HTTPCacheRecordedBody',
	#superclass : 'HTTPCacheBody',
	#instVars : [
		'source',
		'writer'
	],
	#category : 'HTTPCache-Core-Bodies',
	#package : 'HTTPCache-Core',
	#tag : 'Bodies'
}

{ #category : 'instance creation' }
HTTPCacheRecordedBody class >> on: aBody writer: aWriter [

	^ self new on: aBody writer: aWriter
]

{ #category : 'private' }
HTTPCacheRecordedBody >> finish: isComplete [

	isDone ifTrue: [ ^ self ].
	isComplete
		ifTrue: [ writer commit ]
		ifFalse: [ writer abandon ].
	super finish: isComplete.
	source close
]

{ #category : 'testing' }
HTTPCacheRecordedBody >> isExhausted [

	^ source isExhausted
]

{ #category : 'initialization' }
HTTPCacheRecordedBody >> on: aBody writer: aWriter [

	source := aBody.
	writer := aWriter
]

{ #category : 'reading' }
HTTPCacheRecordedBody >> readSome: aByteArray startingAt: start count: count [

	| read |
	read := [ source readAvailableInto: aByteArray startingAt: start count: count ] ifCurtailed: [ self finish: false ].
	read > 0 ifTrue: [ writer next: read putAll: aByteArray startingAt: start ].
	^ read
]

{ #category : 'accessing' }
HTTPCacheRecordedBody >> size [

	^ source size
]
