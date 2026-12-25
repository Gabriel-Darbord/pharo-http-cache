"
I am a body that ends when the server closes the connection. Nothing tells if it is complete.

	HTTPCacheUntilCloseBody on: aBinaryStream
"
Class {
	#name : 'HTTPCacheUntilCloseBody',
	#superclass : 'HTTPCacheBody',
	#instVars : [
		'stream',
		'isExhausted'
	],
	#category : 'HTTPCache-Core-Bodies',
	#package : 'HTTPCache-Core',
	#tag : 'Bodies'
}

{ #category : 'instance creation' }
HTTPCacheUntilCloseBody class >> on: aStream [

	^ self new on: aStream
]

{ #category : 'testing' }
HTTPCacheUntilCloseBody >> isExhausted [

	^ isExhausted
]

{ #category : 'initialization' }
HTTPCacheUntilCloseBody >> on: aStream [

	stream := aStream.
	isExhausted := false
]

{ #category : 'reading' }
HTTPCacheUntilCloseBody >> readSome: aByteArray startingAt: start count: count [

	| read |
	isExhausted ifTrue: [ ^ 0 ].
	read := [
		        self
			        read: aByteArray
			        startingAt: start
			        count: count
			        from: stream ]
		        on: ConnectionClosed
		        do: [ :closed | closed return: 0 ].
	isExhausted := read = 0.
	^ read
]
