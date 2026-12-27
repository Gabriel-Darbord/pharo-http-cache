"
I test the proxy between a client and a server of Zinc, on ports of this computer.
"
Class {
	#name : 'HTTPCacheProxyTest',
	#superclass : 'HTTPCacheServerTestCase',
	#instVars : [
		'proxy'
	],
	#category : 'HTTPCache-Tests-Clients',
	#package : 'HTTPCache-Tests',
	#tag : 'Clients'
}

{ #category : 'running' }
HTTPCacheProxyTest >> answerOldClientWith: someLines thenDo: aBlock [
	"Ask with HTTP/1.0, where an answer without a size ends when the connection does. The origin sends these lines and closes its connection. The block is given the answer."

	self putBehindProxy: [ :stream |
			[ (stream upTo: 10) size > 1 ] whileTrue.
			stream nextPutAll: (String crlf join: #( 'HTTP/1.1 200 OK' 'Cache-Control: max-age=600' ) , someLines) asByteArray ].
	self sendLines: #( 'GET / HTTP/1.0' '' '' ) thenDo: [ :response |
			self assert: response status equals: 200.
			#( 'Content-Length' 'Transfer-Encoding' ) do: [ :each | self deny: (response fields includes: each) ].
			aBlock value: response ]
]

{ #category : 'running' }
HTTPCacheProxyTest >> assert: aLine isPassedOnAs: anotherLine [
	"Compare the request line that a client sends with the one that the origin gets."

	| came |
	self putBehindProxy: [ :stream |
			came := (stream upTo: 10) asString withoutSuffix: String cr.
			[ (stream upTo: 10) size > 1 ] whileTrue.
			stream nextPutAll: (String crlf join: #( 'HTTP/1.1 200 OK' 'Content-Length: 2' '' 'ok' )) asByteArray ].
	self
		sendLines: {
				aLine.
				'Connection: close'.
				''.
				'' }
		thenDo: [ :response |
				self assert: response status equals: 200.
				self assert: response contents asString equals: 'ok'.
				self assert: came equals: anotherLine ]
]

{ #category : 'running' }
HTTPCacheProxyTest >> get: someHeaders [

	| client |
	client := ZnClient new.
	client
		beOneShot;
		url: (self urlOf: proxy).
	someHeaders do: [ :each | client headerAt: each key put: each value ].
	client get.
	^ client response
]

{ #category : 'running' }
HTTPCacheProxyTest >> putBehindProxy: aBlock [
	"The block is given the connection of each request to the origin."

	self answerConnections: aBlock.
	proxy originUrl: 'http://127.0.0.1:' , server port printString
]

{ #category : 'running' }
HTTPCacheProxyTest >> sendLines: someStrings thenDo: aBlock [
	"Send the bytes of these lines to the proxy, and give the answer to the block while its body is on the way."

	| stream |
	stream := ZnNetworkingUtils socketStreamToUrl: (self urlOf: proxy) asZnUrl.
	^ [
		  stream
			  timeout: 5;
			  nextPutAll: (String crlf join: someStrings) asByteArray;
			  flush.
		  aBlock value: ((HTTPCacheWire on: stream) readResponseTo: (HTTPCacheRequest method: 'GET' url: (self urlOf: proxy))) ]
		  ensure: [ stream close ]
]

{ #category : 'running' }
HTTPCacheProxyTest >> setUp [

	super setUp.
	proxy := HTTPCacheProxy on: self freePort origin: 'http://127.0.0.1:' , server port printString.
	proxy
		bindingAddress: NetNameResolver loopBackAddress;
		start
]

{ #category : 'running' }
HTTPCacheProxyTest >> tearDown [

	proxy ifNotNil: [ proxy stop ].
	super tearDown
]

{ #category : 'tests' }
HTTPCacheProxyTest >> testAnswerOfAConnectionThatIsResetIsCutToo [
	"Nothing in such an answer says how long it is. The client must see that something is missing, and the next one gets a new answer."

	self putBehindProxy: [ :stream |
			[ (stream upTo: 10) size > 1 ] whileTrue.
			stream
				nextPutAll: (String crlf join: #( 'HTTP/1.1 200 OK' 'Cache-Control: max-age=600' '' 'one' )) asByteArray;
				flush.
			HTTPCacheRawServer reset: stream socket ].
	2 timesRepeat: [
			self sendLines: #( 'GET / HTTP/1.1' 'Connection: close' '' '' ) thenDo: [ :response |
					self assert: response status equals: 200.
					self should: [ response contents ] raise: HTTPCacheIncomplete ] ].
	self assert: count equals: 2
]

{ #category : 'tests' }
HTTPCacheProxyTest >> testAnswerSaysWhatTheCacheDid [

	| response |
	self assert: ((self get: #(  )) headers at: 'Cache-Status') equals: 'Pharo; fwd=uri-miss; stored; detail=nothingStored'.
	response := self get: #(  ).
	self assert: ((response headers at: 'Cache-Status') beginsWith: 'Pharo; hit').
	self assert: (response headers includesKey: 'Age')
]

{ #category : 'tests' }
HTTPCacheProxyTest >> testAnswerToAuthorizationIsNotShared [

	| secret |
	secret := { ('Authorization' -> 'Basic YTpi') }.
	self assert: (self get: secret) contents equals: 'number 1'.
	self assert: (self get: #(  )) contents equals: 'number 2'.
	self assert: count equals: 2
]

{ #category : 'tests' }
HTTPCacheProxyTest >> testAnyAddressIsPassedOn [
	"Also one that cannot be decoded."

	{
		'/%E9'.
		'/x?a=%E9'.
		'/%zz'.
		'/x?q=100%'.
		('/' , (Character value: 16rE9) asString) } do: [ :each |
			| line |
			line := 'GET {1} HTTP/1.1' format: { each }.
			self assert: line isPassedOnAs: line ]
]

{ #category : 'tests' }
HTTPCacheProxyTest >> testBodyOfARequestIsPassedOn [

	| client |
	self answer: [ :request | ZnResponse ok: (ZnEntity text: request method , ' ' , request contents) ].
	client := ZnClient new.
	client beOneShot.
	self assert: (client post: (self urlOf: proxy) contents: 'hello') equals: 'POST hello'
]

{ #category : 'tests' }
HTTPCacheProxyTest >> testLargeBodyIsPassedOn [

	| bytes |
	bytes := ByteArray new: 1000000 withAll: 7.
	self answer: [ :request | ZnResponse ok: (ZnEntity bytes: bytes) ].
	self assert: (self get: #(  )) contents equals: bytes
]

{ #category : 'tests' }
HTTPCacheProxyTest >> testOldClientGetsAWholeAnswer [

	#( #( '' 'abc' ) #( 'Transfer-Encoding: chunked' '' '3' 'abc' '0' '' '' ) ) do: [ :lines |
		self answerOldClientWith: lines thenDo: [ :response | self assert: response contents asString equals: 'abc' ] ]
]

{ #category : 'tests' }
HTTPCacheProxyTest >> testOldClientSeesThatAnAnswerIsCut [

	#( #( 'Transfer-Encoding: chunked' '' '9' 'abc' ) #( 'Transfer-Encoding: chunked' '' '3' 'abc' '' ) ) do: [ :lines |
		self answerOldClientWith: lines thenDo: [ :response | self should: [ response contents ] raise: HTTPCacheIncomplete ] ]
]

{ #category : 'tests' }
HTTPCacheProxyTest >> testOldClientSeesThatTheProxyStops [

	| isRead |
	isRead := Semaphore new.
	self putBehindProxy: [ :stream |
			[ (stream upTo: 10) size > 1 ] whileTrue.
			stream
				nextPutAll: (String crlf join: #( 'HTTP/1.1 200 OK' '' 'one' )) asByteArray;
				flush.
			isRead waitTimeoutSeconds: 5 ].
	self sendLines: #( 'GET / HTTP/1.0' '' '' ) thenDo: [ :response |
			self assert: (response body next: 3) asString equals: 'one'.
			proxy stop.
			self should: [ response contents ] raise: HTTPCacheIncomplete.
			isRead signal ]
]

{ #category : 'tests' }
HTTPCacheProxyTest >> testOldClientThatGoesAwayLeavesNoSocket [
	"A socket that is closed and not destroyed keeps three semaphores, and the image ends when there are none left."

	| socket tries |
	self putBehindProxy: [ :stream |
			[ (stream upTo: 10) size > 1 ] whileTrue.
			stream nextPutAll: (String crlf join: #( 'HTTP/1.1 200 OK' '' '' )) asByteArray.
			[
				[
					stream
						nextPutAll: (ByteArray new: 10000);
						flush ] repeat ]
				on: NetworkError
				do: [ :error | error return ] ].
	self sendLines: #( 'GET / HTTP/1.0' '' '' ) thenDo: [ :response |
			self assert: (response body next: 3) equals: #[ 0 0 0 ].
			socket := proxy connections first socket ].
	tries := 0.
	[ socket socketHandle isNil or: [ (tries := tries + 1) > 100 ] ] whileFalse: [ 50 milliSeconds wait ].
	self assert: socket socketHandle isNil
]

{ #category : 'tests' }
HTTPCacheProxyTest >> testOneConnectionTooManyIsRefused [

	| client |
	proxy maximumNumberOfConcurrentConnections: 1.
	client := ZnClient new.
	[
		client get: (self urlOf: proxy).
		self assert: (self get: #(  )) code equals: 503.
		self assert: (client get: (self urlOf: proxy)) equals: 'number 1' ] ensure: [ client close ]
]

{ #category : 'tests' }
HTTPCacheProxyTest >> testOptionsOfTheServer [
	"RFC 9112 section 3.2.4: a star asks about the server and not about a resource, and so does an address without a path."

	self assert: 'OPTIONS * HTTP/1.1' isPassedOnAs: 'OPTIONS * HTTP/1.1'.
	self assert: 'OPTIONS http://example.org HTTP/1.1' isPassedOnAs: 'OPTIONS * HTTP/1.1'.
	self assert: 'OPTIONS http://example.org/ HTTP/1.1' isPassedOnAs: 'OPTIONS / HTTP/1.1'.
	self assert: 'OPTIONS http://example.org?a HTTP/1.1' isPassedOnAs: 'OPTIONS /?a HTTP/1.1'.
	self assert: 'OPTIONS /* HTTP/1.1' isPassedOnAs: 'OPTIONS /* HTTP/1.1'
]

{ #category : 'tests' }
HTTPCacheProxyTest >> testPrivateAnswerIsNotShared [

	self answer: [ :request | self text: 'number ' , count printString cacheControl: 'private, max-age=60' ].
	self assert: (self get: #(  )) contents equals: 'number 1'.
	self assert: (self get: #(  )) contents equals: 'number 2'.
	self assertEmpty: proxy cache store entries
]

{ #category : 'tests' }
HTTPCacheProxyTest >> testSecondRequestIsAnsweredFromTheCache [

	self assert: (self get: #(  )) contents equals: 'number 1'.
	self assert: (self get: #(  )) contents equals: 'number 1'.
	self assert: count equals: 1.
	self assert: proxy cache log last isHit
]

{ #category : 'tests' }
HTTPCacheProxyTest >> testServerThatIsDownIsABadGateway [

	server stop.
	self assert: (self get: #(  )) code equals: 502
]

{ #category : 'tests' }
HTTPCacheProxyTest >> testSlowBodyIsPassedOnAsItComes [
	"The second part is sent only when the client has the first one."

	{
		(#( 'Content-Type: text/event-stream' '' 'one' ) -> 'two').
		(#( 'Content-Length: 6' '' 'one' ) -> 'two').
		(#( 'Transfer-Encoding: chunked' '' '6' 'one' ) -> (String crlf join: #( 'two' '0' '' '' ))) } do: [ :each |
			| hasFirst |
			hasFirst := Semaphore new.
			self putBehindProxy: [ :stream |
					stream upTo: 10.
					stream
						nextPutAll: (String crlf join: #( 'HTTP/1.1 200 OK' ) , each key) asByteArray;
						flush.
					hasFirst waitTimeoutSeconds: 5.
					stream nextPutAll: each value asByteArray ].
			self sendLines: #( 'GET / HTTP/1.1' '' '' ) thenDo: [ :response |
					self assert: (response body next: 3) asString equals: 'one'.
					hasFirst signal.
					self assert: response contents asString equals: 'two' ] ]
]
