"
I stand for the stream of a connection that the other side closed, while bytes still wait in it. To close me tries to send them, and fails. To read from me fails too.

	client instVarNamed: #connection put: HTTPCacheDeadStream new.
	client close

"
Class {
	#name : 'HTTPCacheDeadStream',
	#superclass : 'Object',
	#category : 'HTTPCache-Tests-Parts',
	#package : 'HTTPCache-Tests',
	#tag : 'Parts'
}

{ #category : 'closing' }
HTTPCacheDeadStream >> close [

	ConnectionClosed signal: 'Cannot write data'
]

{ #category : 'reading' }
HTTPCacheDeadStream >> readInto: aCollection startingAt: start count: count [

	ConnectionClosed signal: 'Cannot read data'
]
