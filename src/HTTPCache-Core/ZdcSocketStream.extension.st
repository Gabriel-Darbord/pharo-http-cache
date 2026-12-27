Extension { #name : 'ZdcSocketStream' }

{ #category : '*HTTPCache-Core' }
ZdcSocketStream >> readAvailableInto: aByteArray startingAt: start count: count [
	"Without a copy into the buffer, which is small."

	| read |
	readBuffer isEmpty ifFalse: [ ^ super readAvailableInto: aByteArray startingAt: start count: count ].
	[ (read := self fillBytes: aByteArray startingAt: start count: count) = 0 and: [ self isConnected ] ] whileTrue: [
		self socketWaitForData ].
	^ read
]
