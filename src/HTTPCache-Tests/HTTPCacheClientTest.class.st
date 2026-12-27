"
I test that a ZnClient in front of which a cache stands still does all that ZnClient does, with a server of Zinc on this computer.
"
Class {
	#name : 'HTTPCacheClientTest',
	#superclass : 'HTTPCacheServerTestCase',
	#instVars : [
		'cache',
		'client'
	],
	#category : 'HTTPCache-Tests-Clients',
	#package : 'HTTPCache-Tests',
	#tag : 'Clients'
}

{ #category : 'running' }
HTTPCacheClientTest >> ask: aZnRequest [
	"As another client than ZnClient does, that speaks with the messages of Zinc."

	^ cache executeZinc: aZnRequest through: [ :each |
			  | other |
			  other := ZnClient new.
			  other
				  beOneShot;
				  request: each;
				  execute.
			  other response ]
]

{ #category : 'running' }
HTTPCacheClientTest >> askStreaming: aZnRequest [
	"As ask:, with a client that does not read the content. The cache reads it from the connection."

	^ cache executeZinc: aZnRequest through: [ :each |
			  ZnClient new
				  streaming: true;
				  numberOfRetries: 0;
				  request: each;
				  execute;
				  response ]
]

{ #category : 'running' }
HTTPCacheClientTest >> breakLastBlockIn: aFolder [
	"The one body file is the only large file."

	| file |
	file := aFolder allFiles detect: [ :each | each size > 300000 ].
	file binaryWriteStreamDo: [ :stream |
			stream
				position: file size - 10;
				nextPut: 99 ]
]

{ #category : 'running' }
HTTPCacheClientTest >> gzipped: aString [

	| response |
	response := self text: aString cacheControl: 'max-age=60'.
	response headers at: 'ETag' put: '"one"'.
	response setContentEncodingGzip.
	response setTransferEncodingChunked.
	^ response
]

{ #category : 'running' }
HTTPCacheClientTest >> manualClock [

	| clock |
	clock := HTTPCacheManualClock new.
	clock now: cache now.
	cache clock: clock.
	^ clock
]

{ #category : 'running' }
HTTPCacheClientTest >> setUp [

	super setUp.
	cache := HTTPCache inMemory.
	client := cache newClient
]

{ #category : 'running' }
HTTPCacheClientTest >> tearDown [

	client ifNotNil: [ client close ].
	super tearDown
]

{ #category : 'tests' }
HTTPCacheClientTest >> testAccountsInTheAddressAreKeptApart [
	"With a client that takes the account from the address."

	self answer: [ :request | self text: 'page of ' , request basicAuthentication first cacheControl: 'private, max-age=100' ].
	2 timesRepeat: [
			#( 'al' 'bo' ) do: [ :each |
					| request response |
					request := ZnRequest get: (self url copyReplaceAll: '//' with: ('//{1}:x@' format: { each })).
					response := cache executeZinc: request through: [ :sent |
							            ZnClient new
								            beOneShot;
								            get: sent url;
								            response ].
					self assert: response contents equals: 'page of ' , each ] ].
	self assert: count equals: 2
]

{ #category : 'tests' }
HTTPCacheClientTest >> testAnyClientOfZincMessages [

	| response |
	2 timesRepeat: [ response := self ask: (ZnRequest get: self url) ].
	self assert: response contents equals: 'number 1'.
	self assert: ((response headers at: 'Cache-Status') beginsWith: 'Pharo; hit').
	self assert: (self ask: (ZnRequest head: self url)) entity isNil.
	self assert: count equals: 1
]

{ #category : 'tests' }
HTTPCacheClientTest >> testAnyClientOfZincMessagesSendsABody [

	| request |
	self answer: [ :each | ZnResponse ok: (ZnEntity text: each method , ' ' , each contents) ].
	request := ZnRequest post: self url.
	request entity: (ZnEntity text: 'hello').
	self assert: (self ask: request) contents equals: 'POST hello'
]

{ #category : 'tests' }
HTTPCacheClientTest >> testBinary [

	client beBinary.
	2 timesRepeat: [ self assert: (client get: self url) equals: 'number 1' asByteArray ].
	self assert: count equals: 1
]

{ #category : 'tests' }
HTTPCacheClientTest >> testBrokenBodyIsFetchedAgain [

	| folder bytes |
	folder := FileReference newTempFilePrefix: 'http-cache-' suffix: ''.
	bytes := ByteArray new: 400000 withAll: 3.
	self answer: [ :request |
			| response |
			response := ZnResponse ok: (ZnEntity bytes: bytes).
			response headers at: 'Cache-Control' put: 'max-age=60'.
			response ].
	[
		cache := HTTPCache onDisk: folder.
		client := cache newClient.
		client get: self url.
		self breakLastBlockIn: folder.
		self assert: (client get: self url) equals: bytes.
		self assert: count equals: 2 ] ensure: [ folder ensureDeleteAll ]
]

{ #category : 'tests' }
HTTPCacheClientTest >> testCloseOfADeadConnection [

	client instVarNamed: #connection put: HTTPCacheDeadStream new.
	client close.
	self deny: client isConnected
]

{ #category : 'tests' }
HTTPCacheClientTest >> testCodingIsStoredAndDecoded [

	| text |
	text := String new: 10000 withAll: $a.
	self answer: [ :request | self gzipped: text ].
	2 timesRepeat: [ self assert: (client get: self url) equals: text ].
	self assert: count equals: 1.
	self assert: cache store entries anyOne content size < 1000
]

{ #category : 'tests' }
HTTPCacheClientTest >> testConnectionIsUsedAgain [

	self answer: [ :request | self text: 'x' cacheControl: 'no-store' ].
	client get: self url.
	self assert: client isConnected.
	client get: self url.
	self assert: client isConnected.
	self assert: count equals: 2
]

{ #category : 'tests' }
HTTPCacheClientTest >> testCookieOfAStoredAnswerIsOld [

	self answer: [ :request |
			| response |
			response := self text: 'x' cacheControl: (count = 1
					             ifTrue: [ 'max-age=60' ]
					             ifFalse: [ 'no-store' ]).
			response addCookie: (ZnCookie name: 'visit' value: count printString).
			response ].
	client get: self url.
	client get: self url , '/other'.
	client get: self url.
	self assert: client event isHit.
	self assert: (client session cookieJar cookiesForUrl: self url asZnUrl) anyOne value equals: '2'
]

{ #category : 'tests' }
HTTPCacheClientTest >> testDecodedContentHasAWeakTag [
	"The other client gives the cache what gzip had coded. Later requests validate it all the same, and a client that keeps the bytes as they came can use the same store."

	| clock tag |
	clock := self manualClock.
	self answer: [ :request |
			| response |
			tag := request headers at: 'If-None-Match' ifAbsent: [ nil ].
			response := tag ifNil: [ self gzipped: 'coded' ] ifNotNil: [ ZnResponse notModified ].
			response headers at: 'ETag' put: '"one"'.
			response ].
	self assert: (self ask: (ZnRequest get: self url)) contents equals: 'coded'.
	clock advance: 100.
	self assert: (self ask: (ZnRequest get: self url)) contents equals: 'coded'.
	self assert: tag equals: 'W/"one"'.
	self assert: count equals: 2
]

{ #category : 'tests' }
HTTPCacheClientTest >> testDecodedContentServesAnyClient [

	self answer: [ :request | self gzipped: 'coded' ].
	self assert: (self ask: (ZnRequest get: self url)) contents equals: 'coded'.
	self assert: (client get: self url) equals: 'coded'.
	self assert: count equals: 1
]

{ #category : 'tests' }
HTTPCacheClientTest >> testGetOfTheCacheRefusesAFailure [

	self answer: [ :request | ZnResponse notFound: request url ].
	self should: [ cache get: self url ] raise: ZnHttpUnsuccessful
]

{ #category : 'tests' }
HTTPCacheClientTest >> testHeadAfterGet [

	client get: self url.
	client head: self url.
	self assert: client event isHit.
	self assert: client response contentLength equals: 'number 1' size.
	self assert: client response entity isNil
]

{ #category : 'tests' }
HTTPCacheClientTest >> testOldAnswerWhenTheServerIsDown [

	| clock |
	clock := self manualClock.
	self answer: [ :request | self text: 'old' cacheControl: 'max-age=10, stale-if-error=60' ].
	client get: self url.
	server stop.
	clock advance: 30.
	self assert: (client get: self url) equals: 'old'.
	clock advance: 60.
	self should: [ client get: self url ] raise: NetworkError
]

{ #category : 'tests' }
HTTPCacheClientTest >> testOtherClientOfTheSameCache [

	client get: self url.
	self assert: (cache newClient get: self url) equals: 'number 1'.
	self assert: (cache get: self url) equals: 'number 1'.
	self assert: count equals: 1
]

{ #category : 'tests' }
HTTPCacheClientTest >> testPasswordInTheAddressIsNotStored [

	self answer: [ :request | self text: (request headers at: 'Authorization' ifAbsent: [ 'none' ]) cacheControl: 'max-age=60' ].
	self assert: (client get: (self url copyReplaceAll: '//' with: '//user:secret@')) equals: 'Basic dXNlcjpzZWNyZXQ='.
	self deny: (cache store entries anyOne url includesSubstring: 'secret').
	self assert: (cache newClient get: self url) equals: 'none'
]

{ #category : 'tests' }
HTTPCacheClientTest >> testPostSendsItsBodyAndInvalidates [

	client get: self url.
	self answer: [ :request | ZnResponse ok: (ZnEntity text: request method , ' ' , (request contents ifNil: [ '' ])) ].
	self assert: (client post: self url contents: 'hello') equals: 'POST hello'.
	self assert: (client get: self url) equals: 'GET '
]

{ #category : 'tests' }
HTTPCacheClientTest >> testRedirect [

	self answer: [ :request |
			request uri lastPathSegment = 'data'
				ifTrue: [ ZnResponse redirect: '/target' ]
				ifFalse: [ self text: 'target' cacheControl: 'max-age=60' ] ].
	2 timesRepeat: [ self assert: (client get: self url) equals: 'target' ].
	self assert: count equals: 3
]

{ #category : 'tests' }
HTTPCacheClientTest >> testRenewed [

	| clock |
	clock := self manualClock.
	self answer: [ :request |
			| response |
			response := (request headers at: 'If-None-Match' ifAbsent: [ '' ]) = '"one"'
				            ifTrue: [ ZnResponse notModified ]
				            ifFalse: [ self text: 'first' cacheControl: 'max-age=60' ].
			response headers at: 'ETag' put: '"one"'.
			response ].
	self assert: (client get: self url) equals: 'first'.
	clock advance: 100.
	self assert: (client get: self url) equals: 'first'.
	self assert: count equals: 2.
	self assert: client response code equals: 200
]

{ #category : 'tests' }
HTTPCacheClientTest >> testRenewedBehindTheAnswer [

	| clock |
	clock := self manualClock.
	self answer: [ :request | self text: 'number ' , count printString cacheControl: 'max-age=10, stale-while-revalidate=60' ].
	client get: self url.
	clock advance: 30.
	self assert: (client get: self url) equals: 'number 1'.
	100 timesRepeat: [ (cache store entries anySatisfy: [ :each | each responseTime = clock now ]) ifFalse: [ 20 milliSeconds wait ] ].
	self assert: (client get: self url) equals: 'number 2'.
	self assert: count equals: 2
]

{ #category : 'tests' }
HTTPCacheClientTest >> testSecondGetSendsNothing [

	self assert: (client get: self url) equals: 'number 1'.
	self deny: client event isHit.
	self assert: (client get: self url) equals: 'number 1'.
	self assert: client event isHit.
	self assert: count equals: 1
]

{ #category : 'tests' }
HTTPCacheClientTest >> testServerClosedTheConnectionThatWaited [

	self answer: [ :request | self text: 'number ' , count printString cacheControl: 'no-store' ].
	self assert: (client get: self url) equals: 'number 1'.
	server
		stop;
		start.
	self assert: (client post: self url contents: 'x') equals: 'number 2'
]

{ #category : 'tests' }
HTTPCacheClientTest >> testStreamIsStoredOnceRead [

	| bytes |
	bytes := ByteArray new: 300000 withAll: 9.
	self answer: [ :request |
			| response |
			response := ZnResponse ok: (ZnEntity bytes: bytes).
			response headers at: 'Cache-Control' put: 'max-age=60'.
			response ].
	client streaming: true.
	self assert: ((client get: self url) next: 10) equals: (bytes first: 10).
	self assertEmpty: cache store entries.
	self assert: client entity stream upToEnd size equals: bytes size - 10.
	self assert: cache store entries size equals: 1.
	self assert: (client get: self url) upToEnd equals: bytes.
	self assert: count equals: 1
]

{ #category : 'tests' }
HTTPCacheClientTest >> testStreamOfAnotherClient [
	"Zinc says that the size of a chunked answer that it did not read is 0."

	{
		[ :response | response ].
		[ :response | response setTransferEncodingChunked ].
		[ :response |
			response
				setContentEncodingGzip;
				setTransferEncodingChunked ] } do: [ :block |
			cache := HTTPCache inMemory.
			count := 0.
			self answer: [ :request |
					| response |
					response := self text: 'number ' , count printString cacheControl: 'max-age=60'.
					block value: response.
					response ].
			2 timesRepeat: [ self assert: (self askStreaming: (ZnRequest get: self url)) contents equals: 'number 1' ].
			self assert: count equals: 1 ]
]

{ #category : 'tests' }
HTTPCacheClientTest >> testStreamOfAnotherClientThatIsCut [
	"In a chunk, between two chunks, and without a size."

	#( #( 'Transfer-Encoding: chunked' '' '9' 'abc' ) #( 'Transfer-Encoding: chunked' '' '3' 'abc' '' )
	   #( '' 'abc' ) ) do: [ :lines |
			count := 0.
			self answerConnections: [ :stream |
					[ (stream upTo: 10) size > 1 ] whileTrue.
					stream
						nextPutAll: (String crlf join: #( 'HTTP/1.1 200 OK' 'Cache-Control: max-age=600' ) , lines) asByteArray;
						flush.
					HTTPCacheRawServer reset: stream socket ].
			2 timesRepeat: [ self should: [ (self askStreaming: (ZnRequest get: self url)) contents ] raise: HTTPCacheIncomplete ].
			self assert: count equals: 2 ]
]

{ #category : 'tests' }
HTTPCacheClientTest >> testTwoProcessesSendOneRequest [

	| gate results done |
	gate := Semaphore new.
	done := Semaphore new.
	results := OrderedCollection new.
	self answer: [ :request |
			gate waitTimeoutSeconds: 5.
			self text: 'number ' , count printString cacheControl: 'max-age=60' ].
	2 timesRepeat: [ [ [ results add: (cache newClient get: self url) ] ensure: [ done signal ] ] forkNamed: 'client of a test' ].
	100 milliSeconds wait.
	gate signal.
	2 timesRepeat: [ done waitTimeoutSeconds: 5 ].
	self assert: results asArray equals: #( 'number 1' 'number 1' ).
	self assert: count equals: 1
]
