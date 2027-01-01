"
I am an HTTP cache that follows RFC 9111. I keep answers, know how long they are fresh, ask the server if they have changed when they are not, and give an old one when the server is down, if that is allowed.

	cache := HTTPCache onDisk: 'cache' asFileReference.
	cache get: 'https://example.org/data.json'.
	cache explain: 'https://example.org/data.json'

I have three parts, each of which can be replaced: a store (HTTPCacheStore), a policy with the rules (HTTPCachePolicy), and a clock.

I send nothing myself. Who asks me gives a block that sends a request, so that I stand in front of any client:

	cache execute: anHTTPCacheRequest through: [ :request | ""send it, and answer an HTTPCacheResponse"" ]

For ZnClient this is done: see newClient.

I am private, for one user, unless I was made with a shared policy: see beShared.
"
Class {
	#name : 'HTTPCache',
	#superclass : 'Object',
	#instVars : [
		'name',
		'store',
		'policy',
		'clock',
		'flights',
		'log',
		'logLimit',
		'collapseLimit',
		'isEnabled',
		'mutex'
	],
	#category : 'HTTPCache-Core-Engine',
	#package : 'HTTPCache-Core',
	#tag : 'Engine'
}

{ #category : 'instance creation' }
HTTPCache class >> inMemory [
	"Answer a cache that lives as long as the image."

	^ self on: HTTPCacheMemoryStore new
]

{ #category : 'instance creation' }
HTTPCache class >> on: aStore [

	^ self new
		  store: aStore;
		  yourself
]

{ #category : 'instance creation' }
HTTPCache class >> onDisk: aFileReference [
	"Answer a cache in a folder, that other images can use at the same time."

	^ self on: (HTTPCacheDiskStore on: aFileReference)
]

{ #category : 'configuring' }
HTTPCache >> beShared [
	"Follow the rules for a cache that many users share, such as a proxy."

	self policy: (HTTPCacheSharedPolicy new
			 takeSettingsOf: policy;
			 yourself)
]

{ #category : 'accessing' }
HTTPCache >> clock: aClock [

	clock := aClock.
	store clock: aClock
]

{ #category : 'accessing' }
HTTPCache >> collapseLimit [
	"Answer how long a request waits for the same request of another process, before it is sent on its own."

	^ collapseLimit
]

{ #category : 'accessing' }
HTTPCache >> collapseLimit: aDuration [

	collapseLimit := aDuration
]

{ #category : 'seeing' }
HTTPCache >> decide: aRequest [
	"Answer what I would do with a request now, and do nothing."

	^ policy decide: aRequest among: (store entriesFor: aRequest url) at: self now
]

{ #category : 'answering' }
HTTPCache >> execute: aRequest on: aNetwork [

	^ (HTTPCacheExchange cache: self request: aRequest network: aNetwork) run
]

{ #category : 'answering' }
HTTPCache >> execute: aRequest through: aBlock [
	"Answer the answer to a request, from the store or from the block, which sends the request that it is given and answers the answer of the server. Read or close the body of what you get: it is stored while it is read."

	^ self execute: aRequest on: (HTTPCacheNetwork foreground: aBlock background: nil)
]

{ #category : 'answering' }
HTTPCache >> execute: aRequest through: aBlock inBackground: anotherBlock [
	"The second block sends a request that is made behind an answer (stale-while-revalidate). It is evaluated in another process, perhaps while the first block is busy."

	^ self execute: aRequest on: (HTTPCacheNetwork foreground: aBlock background: anotherBlock)
]

{ #category : 'answering' }
HTTPCache >> executeZinc: aZnRequest through: aBlock [
	"For a client that speaks with the messages of Zinc and is no ZnClient. The block is given a ZnRequest, sends it, and answers a ZnResponse. So do I.

	cache executeZinc: aZnRequest through: [ :request | anH2Client execute: request ]"

	^ (HTTPCacheZincCall on: aZnRequest) executeWith: self through: aBlock
]

{ #category : 'seeing' }
HTTPCache >> explain: aUrl [
	"Answer the text of what I would do with a plain GET now, and of what is stored for the address."

	| decision |
	decision := self decide: (HTTPCacheRequest method: 'GET' url: aUrl).
	^ String streamContents: [ :stream |
			  stream
				  nextPutAll: decision verb;
				  nextPutAll: ': ';
				  nextPutAll: decision reason description;
				  cr;
				  tab;
				  nextPut: $";
				  nextPutAll: decision reason rule sentence;
				  nextPut: $" ]
]

{ #category : 'accessing' }
HTTPCache >> flights [

	^ flights
]

{ #category : 'answering' }
HTTPCache >> get: aUrl [
	"Answer the contents of an address, as ZnClient does: a string for a text, else bytes. A status that is no success is an error. For all else, use newClient."

	^ self newClient
		  beOneShot;
		  enforceHttpSuccess: true;
		  get: aUrl
]

{ #category : 'initialization' }
HTTPCache >> initialize [

	super initialize.
	name := 'Pharo'.
	policy := HTTPCachePrivatePolicy new.
	clock := HTTPCacheClock new.
	flights := HTTPCacheFlights new.
	log := OrderedCollection new.
	logLimit := 200.
	collapseLimit := 10 seconds.
	isEnabled := true.
	mutex := Mutex new
]

{ #category : 'removing' }
HTTPCache >> invalidate: aUrl [
	"Forget what is stored for an address."

	store invalidate: (HTTPCacheRequest normalize: aUrl asString)
]

{ #category : 'testing' }
HTTPCache >> isEnabled [

	^ isEnabled
]

{ #category : 'seeing' }
HTTPCache >> log [
	"Answer the last events, the newest at the end. Those of one address: log select: [ :each | each url = '...' ]."

	^ mutex critical: [ log asArray ]
]

{ #category : 'seeing' }
HTTPCache >> log: anEvent [

	mutex critical: [
			log add: anEvent.
			[ log size > logLimit ] whileTrue: [ log removeFirst ] ]
]

{ #category : 'seeing' }
HTTPCache >> logLimit: anInteger [
	"Say how many events are kept in memory: 0 for none."

	logLimit := anInteger
]

{ #category : 'accessing' }
HTTPCache >> name [
	"Answer how I call myself in Cache-Status."

	^ name
]

{ #category : 'accessing' }
HTTPCache >> name: aToken [

	name := aToken
]

{ #category : 'answering' }
HTTPCache >> newClient [
	"Answer a ZnClient whose requests go through me."

	^ HTTPCacheClient on: self
]

{ #category : 'accessing' }
HTTPCache >> now [

	^ clock now
]

{ #category : 'accessing' }
HTTPCache >> policy [

	^ policy
]

{ #category : 'accessing' }
HTTPCache >> policy: aPolicy [

	policy := aPolicy.
	store isShared: policy isShared
]

{ #category : 'printing' }
HTTPCache >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: store;
		nextPut: $)
]

{ #category : 'removing' }
HTTPCache >> removeAll [

	store removeAll
]

{ #category : 'configuring' }
HTTPCache >> sizeLimit: bytes [

	store sizeLimit: bytes
]

{ #category : 'configuring' }
HTTPCache >> staleWhenUnreachable: aDuration [
	"Allow to give an answer that is stale by this much when the server cannot be reached, where its server did not forbid it."

	policy staleWhenUnreachable: aDuration asSeconds
]

{ #category : 'accessing' }
HTTPCache >> store [

	^ store
]

{ #category : 'accessing' }
HTTPCache >> store: aStore [

	store := aStore.
	store
		clock: clock;
		isShared: policy isShared
]

{ #category : 'answering' }
HTTPCache >> streamHTTP2: aZnRequest through: anH2Client [
	"Answer a ZnResponse as soon as its headers arrive. Read its entity stream to the end or close it to cancel only this download."

	^ (HTTPCacheZincCall on: aZnRequest) streamWith: self through: anH2Client
]

{ #category : 'configuring' }
HTTPCache >> switchOff [
	"Send every request on and keep nothing, until switchOn. What is stored stays."

	isEnabled := false
]

{ #category : 'configuring' }
HTTPCache >> switchOn [

	isEnabled := true
]
