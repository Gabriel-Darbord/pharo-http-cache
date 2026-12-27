Extension { #name : 'ZdcAbstractSocketStream' }

{ #category : '*HTTPCache-Core' }
ZdcAbstractSocketStream >> readAvailableInto: aByteArray startingAt: start count: count [
	"Wait until some bytes are there, and read up to count of them. Answer how many: 0 only when the connection is closed. readInto:startingAt:count: waits for all. An empty buffer does not allow to read even 0 bytes."

	readBuffer isEmpty ifTrue: [
			self fillReadBuffer.
			readBuffer isEmpty ifTrue: [ ^ 0 ] ].
	^ readBuffer readInto: aByteArray startingAt: start count: (readBuffer availableForReading min: count)
]
