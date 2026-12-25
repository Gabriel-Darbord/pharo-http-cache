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
