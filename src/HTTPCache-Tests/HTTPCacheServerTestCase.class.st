"
I am the superclass of the tests that need a real server: I start one of Zinc on a free port of this computer, count its requests, and answer them with a block that a test gives with answer:.
"
Class {
	#name : 'HTTPCacheServerTestCase',
	#superclass : 'TestCase',
	#instVars : [
		'server',
		'count',
		'handler'
	],
	#category : 'HTTPCache-Tests-Support',
	#package : 'HTTPCache-Tests',
	#tag : 'Support'
}

{ #category : 'running' }
HTTPCacheServerTestCase >> answer: aBlock [
	"The block is given a ZnRequest and answers a ZnResponse."

	handler := aBlock
]

{ #category : 'running' }
HTTPCacheServerTestCase >> answerConnections: aBlock [
	"Put a server in the place of the one of Zinc that gives each connection to the block, for what Zinc never sends."

	server stop.
	server := HTTPCacheRawServer on: self freePort.
	server
		bindingAddress: NetNameResolver loopBackAddress;
		onConnection: [ :stream |
				count := count + 1.
				aBlock value: stream ];
		start
]

{ #category : 'running' }
HTTPCacheServerTestCase >> freePort [

	| socket |
	socket := Socket newTCP.
	^ [
		  socket listenOn: 0 backlogSize: 1.
		  socket localPort ] ensure: [ socket closeAndDestroy ]
]

{ #category : 'running' }
HTTPCacheServerTestCase >> setUp [

	super setUp.
	count := 0.
	self answer: [ :request | self text: 'number ' , count printString cacheControl: 'max-age=60' ].
	server := self startServer
]

{ #category : 'running' }
HTTPCacheServerTestCase >> startServer [

	| new |
	new := ZnManagingMultiThreadedServer on: self freePort.
	new
		bindingAddress: NetNameResolver loopBackAddress;
		onRequestRespond: [ :request |
				count := count + 1.
				handler value: request ];
		start.
	^ new
]

{ #category : 'running' }
HTTPCacheServerTestCase >> tearDown [

	server ifNotNil: [ server stop ].
	super tearDown
]

{ #category : 'running' }
HTTPCacheServerTestCase >> text: aString cacheControl: aValue [

	| response |
	response := ZnResponse ok: (ZnEntity text: aString).
	response headers at: 'Cache-Control' put: aValue.
	^ response
]

{ #category : 'running' }
HTTPCacheServerTestCase >> url [

	^ self urlOf: server
]

{ #category : 'running' }
HTTPCacheServerTestCase >> urlOf: aServer [

	^ 'http://127.0.0.1:' , aServer port printString , '/data'
]
