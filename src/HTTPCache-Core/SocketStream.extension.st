Extension { #name : 'SocketStream' }

{ #category : '*HTTPCache-Core' }
SocketStream >> readAvailableInto: aByteArray startingAt: start count: count [
	"Wait until some bytes are there, and read up to count of them. Answer how many: 0 only when the connection is closed. readInto:startingAt:count: waits for all. What my small buffer does not hold goes past it."

	| read |
	self isInBufferEmpty ifFalse: [ ^ self readInto: aByteArray startingAt: start count: (count min: self inBufferSize) ].
	[
		read := socket
			        primSocket: socket socketHandle
			        receiveDataInto: aByteArray
			        startingAt: start
			        count: count.
		read = 0 and: [ self isConnected ] ] whileTrue: [
			[
				self shouldTimeout
					ifTrue: [ socket waitForDataFor: timeout ]
					ifFalse: [ socket waitForData ] ]
				on: ConnectionClosed
				do: [ :closed | closed return: nil ] ].
	^ read
]
