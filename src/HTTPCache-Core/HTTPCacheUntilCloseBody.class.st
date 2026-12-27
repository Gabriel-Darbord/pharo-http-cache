"
I am a body that ends when the server closes the connection. Nothing says how long it should be. When the connection breaks, by a reset or in any other way than a close, it is an error and not my end.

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
HTTPCacheUntilCloseBody >> isBroken [
	"RFC 9112 section 8: such a body is complete unless the connection had an error. After a reset the socket has no peer any more, and after a close by the server it still has. Its socketError does not tell: after a close, the VM leaves there the error of what failed last anywhere in it."

	| socket |
	(self isConnection: stream) ifFalse: [ ^ false ].
	socket := stream socket.
	^ socket isValid not or: [ (socket primSocketRemoteAddressSize: socket socketHandle) < 0 ]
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
	"A closed connection is the end. What Zinc puts around a connection knows its own end, so there a closed connection comes before it."

	| read |
	isExhausted ifTrue: [ ^ 0 ].
	read := [
		        self
			        read: aByteArray
			        startingAt: start
			        count: count
			        from: stream ]
		        on: ConnectionClosed
		        do: [ :closed |
				        (self isConnection: stream) ifFalse: [ HTTPCacheIncomplete signal: closed messageText ].
				        closed return: 0 ].
	read = 0 ifTrue: [
			self isBroken ifTrue: [ HTTPCacheIncomplete signal: 'The connection broke before the server closed it' ].
			isExhausted := true ].
	^ read
]
