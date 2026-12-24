"
I am signalled when a body ends before its end: the connection closed too early, or a stored file is not what was written. What was read of it is not the content.

	[ response contents ] on: HTTPCacheIncomplete do: [ :error | error messageText ]
"
Class {
	#name : 'HTTPCacheIncomplete',
	#superclass : 'NetworkError',
	#category : 'HTTPCache-Core-Bodies',
	#package : 'HTTPCache-Core',
	#tag : 'Bodies'
}

{ #category : 'signalling' }
HTTPCacheIncomplete class >> during: aBlock [
	"A connection that breaks while a body is read leaves it incomplete."

	^ aBlock
		  on: ConnectionClosed , PrimitiveFailed
		  do: [ :error | self signal: error messageText ]
]
