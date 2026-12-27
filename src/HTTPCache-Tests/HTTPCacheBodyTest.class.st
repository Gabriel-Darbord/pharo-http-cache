"
I test the class that I am named after.
"
Class {
	#name : 'HTTPCacheBodyTest',
	#superclass : 'TestCase',
	#category : 'HTTPCache-Tests-Parts',
	#package : 'HTTPCache-Tests',
	#tag : 'Parts'
}

{ #category : 'running' }
HTTPCacheBodyTest >> connectionsDo: aBlock [
	"Give the block a socket that sends, and what receives from it: once with each class that Zinc can use for a connection."

	{
		SocketStream.
		ZdcSocketStream.
		HTTPCacheOpenSecureStream } do: [ :each |
			| listener sender receiver |
			listener := Socket newTCP.
			sender := Socket newTCP.
			[
				listener listenOn: 0 backlogSize: 4 interface: NetNameResolver loopBackAddress.
				sender connectTo: NetNameResolver loopBackAddress port: listener localPort.
				receiver := (each on: (listener waitForAcceptFor: 5))
					            binary;
					            timeout: 5;
					            yourself.
				aBlock value: sender value: receiver ] ensure: [
					receiver ifNotNil: [ receiver close ].
					sender destroy.
					listener destroy ] ]
]

{ #category : 'tests' }
HTTPCacheBodyTest >> testChunked [

	| stream |
	stream := (String crlf join: #( '3;x=y' 'hel' '2' 'lo' '0' 'Trailer: 1' '' 'next' )) asByteArray readStream.
	self assert: (HTTPCacheChunkedBody on: stream) upToEnd asString equals: 'hello'.
	self assert: stream upToEnd asString equals: 'next'.
	#( '3' '5' ) do: [ :each |
			| text |
			text := String crlf join: {
					        each.
					        'hel' }.
			self should: [ (HTTPCacheChunkedBody on: text asByteArray readStream) upToEnd ] raise: HTTPCacheIncomplete ]
]

{ #category : 'tests' }
HTTPCacheBodyTest >> testConnectionGivesWhatHasCome [

	self connectionsDo: [ :sender :receiver |
			| block |
			block := ByteArray new: 100000.
			#( 'one' 'three' ) do: [ :text |
					sender sendData: text.
					self assert: (receiver readAvailableInto: block startingAt: 11 count: block size - 10) equals: text size.
					self assert: (block copyFrom: 11 to: 10 + text size) asString equals: text ].
			sender sendData: 'last'.
			sender closeAndDestroy.
			self assert: (receiver readAvailableInto: block startingAt: 1 count: 3) equals: 3.
			self assert: (receiver readAvailableInto: block startingAt: 1 count: 3) equals: 1.
			self assertEmpty: (HTTPCacheUntilCloseBody on: receiver) upToEnd ]
]

{ #category : 'tests' }
HTTPCacheBodyTest >> testConnectionThatCloses [
	"It is the end of a body without a size, and an error for one that said more."

	self connectionsDo: [ :sender :receiver |
			sender sendData: 'hello'.
			sender closeAndDestroy.
			self assert: (HTTPCacheUntilCloseBody on: receiver) upToEnd asString equals: 'hello' ].
	self connectionsDo: [ :sender :receiver |
			sender sendData: 'hello'.
			sender closeAndDestroy.
			self should: [ (HTTPCacheLengthBody on: receiver size: 6) upToEnd ] raise: HTTPCacheIncomplete ]
]

{ #category : 'tests' }
HTTPCacheBodyTest >> testConnectionThatClosesInsideOfAStream [
	"The stream that Zinc puts around a connection, to remove gzip, knows its own end. It did not come to it."

	self should: [ (HTTPCacheUntilCloseBody on: HTTPCacheDeadStream new) upToEnd ] raise: HTTPCacheIncomplete
]

{ #category : 'tests' }
HTTPCacheBodyTest >> testConnectionThatIsReset [
	"It is an error, also for a body without a size. A close that comes after it, on another connection, is still an end."

	self connectionsDo: [ :sender :receiver |
			| body |
			sender sendData: 'hello'.
			HTTPCacheRawServer reset: sender.
			body := HTTPCacheUntilCloseBody on: receiver.
			2 timesRepeat: [ self should: [ body upToEnd ] raise: HTTPCacheIncomplete ].
			self deny: body isExhausted ].
	self connectionsDo: [ :sender :receiver |
			| body |
			sender sendData: 'hello'.
			sender closeAndDestroy.
			body := HTTPCacheUntilCloseBody on: receiver.
			self assert: body upToEnd asString equals: 'hello'.
			self assert: body isExhausted ]
]

{ #category : 'tests' }
HTTPCacheBodyTest >> testEndActionRunsOnce [

	| log body |
	log := OrderedCollection new.
	body := HTTPCacheBytesBody on: 'hello' asByteArray.
	body endAction: [ :isComplete | log add: isComplete ].
	body
		upToEnd;
		close.
	body := HTTPCacheBytesBody on: 'hello' asByteArray.
	body endAction: [ :isComplete | log add: isComplete ].
	body
		close;
		upToEnd.
	self assert: log asArray equals: #( true false )
]

{ #category : 'tests' }
HTTPCacheBodyTest >> testLength [

	| stream |
	stream := 'hello world' asByteArray readStream.
	self assert: (HTTPCacheLengthBody on: stream size: 5) upToEnd asString equals: 'hello'.
	self assert: stream upToEnd asString equals: ' world'.
	self should: [ (HTTPCacheLengthBody on: 'hel' asByteArray readStream size: 5) upToEnd ] raise: HTTPCacheIncomplete
]

{ #category : 'tests' }
HTTPCacheBodyTest >> testPart [

	self assert: (HTTPCacheBytesBody on: 'hello' asByteArray from: 1 to: 3) upToEnd asString equals: 'ell'
]

{ #category : 'tests' }
HTTPCacheBodyTest >> testReading [

	| body |
	body := HTTPCacheBytesBody on: 'hello world' asByteArray.
	self assert: body size equals: 11.
	self assert: body peek equals: $h asciiValue.
	self assert: (body next: 5) asString equals: 'hello'.
	body skip: 1.
	self assert: body size equals: 5.
	self assert: (body next: 50) asString equals: 'world'.
	self assert: body atEnd.
	self assert: body next isNil.
	self assertEmpty: body upToEnd
]

{ #category : 'tests' }
HTTPCacheBodyTest >> testRecorded [

	| store writer source body |
	store := HTTPCacheMemoryStore new.
	writer := store
		          writerFor: (HTTPCacheEntry new
				           id: 'a';
				           url: 'http://example.org/';
				           responseTime: 0;
				           fields: HTTPCacheFields new;
				           yourself)
		          ticket: store ticket
		          superseding: [ :old | false ].
	source := HTTPCacheBytesBody on: 'hello' asByteArray.
	body := HTTPCacheRecordedBody on: source writer: writer.
	self assert: body upToEnd asString equals: 'hello'.
	self assert: (store entriesFor: 'http://example.org/') first content open upToEnd asString equals: 'hello'
]
