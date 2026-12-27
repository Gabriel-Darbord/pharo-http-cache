"
I am a cache in front of a server: a server of my own, that answers from the cache or asks the other one, the origin.

	origin := ZnServer startOn: 8081.
	proxy := HTTPCacheProxy on: 8080 origin: 'http://localhost:8081'.
	proxy start.
	ZnClient new get: 'http://localhost:8080/random/64'.
	proxy cache log last explanation

My cache is shared: nothing that is marked private or that was asked for with Authorization is kept, unless the origin allows it. It is in memory, unless I am given another: see cache:.

I pass on any method and any status, and the bytes as they came. Each request to the origin has its own connection. I speak HTTP/1.1, without TLS.

I take as many connections at the same time as Zinc allows, 32, and answer 503 to one more. Each client can need a second socket, to the origin, and a socket needs three of the 256 semaphores that the VM has for them at the start. Who raises maximumNumberOfConcurrentConnections: raises that number too, with Smalltalk vm maxExternalSemaphoresSilently:, or the image ends when they are used up.
"
Class {
	#name : 'HTTPCacheProxy',
	#superclass : 'ZnManagingMultiThreadedServer',
	#instVars : [
		'cache',
		'originUrl',
		'sender'
	],
	#category : 'HTTPCache-Proxy',
	#package : 'HTTPCache-Proxy'
}

{ #category : 'instance creation' }
HTTPCacheProxy class >> on: aPort origin: aString [

	^ (self on: aPort)
		  originUrl: aString;
		  yourself
]

{ #category : 'request handling' }
HTTPCacheProxy >> answerTo: aRequest [
	"An error of mine is told to the client without its text, and does not stop me, unless I am in debug mode. My log has it: see ZnServer>>logToTranscript."

	^ [
		  [ cache execute: aRequest through: [ :request | self send: request ] inBackground: [ :request | self send: request ] ]
			  on: NetworkError , ZnParseError
			  do: [ :error | self failure: 502 text: error messageText ] ]
		  on: Error
		  do: [ :error |
				  self debugMode ifTrue: [ error pass ].
				  self logServerHandlerError: error.
				  self failure: 500 text: 'The cache failed.' ]
]

{ #category : 'accessing' }
HTTPCacheProxy >> cache [

	^ cache
]

{ #category : 'accessing' }
HTTPCacheProxy >> cache: aCache [
	"Take another cache. Make it follow the rules for many users with beShared."

	cache := aCache
]

{ #category : 'request handling' }
HTTPCacheProxy >> executeOneRequestResponseOn: stream [
	"Answer true when the connection is to be closed. A body that breaks on its way closes it: the client then sees that the answer is not whole. See give:to:on: for how a client of HTTP/1.0 does."

	| wire request |
	wire := HTTPCacheWire on: stream.
	^ [
		  request := self readRequestFrom: wire.
		  request isNil or: [ self serve: request on: wire ] ]
		  on: Error
		  do: [ :error |
				  self debugMode ifTrue: [ error pass ].
				  self logServerWriteError: error.
				  error return: true ]
]

{ #category : 'private' }
HTTPCacheProxy >> failure: aStatus text: aString [

	| fields |
	fields := HTTPCacheFields new.
	fields
		add: 'Date' value: (HTTPCacheDate print: cache now);
		add: 'Content-Type' value: 'text/plain;charset=utf-8';
		add: 'Cache-Control' value: 'no-store'.
	^ HTTPCacheResponse status: aStatus fields: fields body: (HTTPCacheBytesBody on: aString asString utf8Encoded)
]

{ #category : 'private' }
HTTPCacheProxy >> give: aResponse to: aRequest on: aWire [
	"When the client goes away, what was not read is closed and not kept. For a client of HTTP/1.0 an answer without a size ends when the connection does, so only a reset can say that it was cut."

	| write |
	write := [ aWire writeResponse: aResponse to: aRequest ].
	[
		aWire isOldPeer
			ifTrue: [ aWire stream socket resetUnlessDone: write ]
			ifFalse: [ write value ] ] ensure: [ aResponse close ]
]

{ #category : 'initialization' }
HTTPCacheProxy >> initialize [

	super initialize.
	cache := HTTPCache inMemory.
	cache beShared.
	sender := HTTPCacheSender new
]

{ #category : 'accessing' }
HTTPCacheProxy >> originUrl [

	^ originUrl
]

{ #category : 'accessing' }
HTTPCacheProxy >> originUrl: aString [
	"The scheme, host and port of the server behind me."

	originUrl := aString asString withoutSuffix: '/'
]

{ #category : 'request handling' }
HTTPCacheProxy >> readRequestFrom: aWire [
	"Answer nil when there is no request to serve."

	^ [ aWire readRequestFor: originUrl ]
		  on: self readRequestBadExceptionSet
		  do: [ :error |
				  self give: (self failure: 400 text: error messageText) to: (HTTPCacheRequest method: 'GET' url: originUrl) on: aWire.
				  error return: nil ]
]

{ #category : 'private' }
HTTPCacheProxy >> send: aRequest [

	| request |
	request := aRequest copy.
	request fields add: 'Via' value: '1.1 ' , cache name.
	^ sender send: request
]

{ #category : 'accessing' }
HTTPCacheProxy >> sender: aSender [

	sender := aSender
]

{ #category : 'request handling' }
HTTPCacheProxy >> serve: aRequest on: aWire [
	"Answer whether the client wants no other answer on this connection."

	aRequest interimHandler: [ :interim | aWire writeInterim: interim ].
	self give: (self answerTo: aRequest) to: aRequest on: aWire.
	aRequest body ifNotNil: [ :body | body drain ].
	^ aWire isOldPeer or: [ aRequest fields includesMember: 'close' at: 'Connection' ]
]

{ #category : 'private' }
HTTPCacheProxy >> socketStreamOn: aSocket [
	"Zinc gives its sockets a buffer of 4 KB. On Linux a large body then waits for the client after each few of them."

	aSocket setOption: 'SO_SNDBUF' value: 262144.
	^ super socketStreamOn: aSocket
]
