"
I am a ZnClient whose requests go through a cache. All that ZnClient does, I do in the same way: options, redirects, cookies, authentication, retries, streaming.

	client := HTTPCacheClient on: (HTTPCache onDisk: 'cache' asFileReference).
	client get: 'https://example.org/data.json'.
	client event explanation

I open a connection only when the server must be asked. My event says what the cache did for the last answer, and why.
When I am streaming, the answer is stored once it was read to its end.
In one thing I differ: a ZnClient sends the contents of a POST again with a GET that follows it. I do not, because the answer to a GET with contents cannot be kept.
"
Class {
	#name : 'HTTPCacheClient',
	#superclass : 'ZnClient',
	#instVars : [
		'cache',
		'event',
		'answerStream',
		'isReceiving',
		'sentEntity'
	],
	#category : 'HTTPCache-Core-Zinc',
	#package : 'HTTPCache-Core',
	#tag : 'Zinc'
}

{ #category : 'instance creation' }
HTTPCacheClient class >> on: aCache [

	^ self new
		  cache: aCache;
		  yourself
]

{ #category : 'private protocol' }
HTTPCacheClient >> answerThroughCache [

	| call answer start |
	start := Time millisecondClockValue.
	call := HTTPCacheZincCall on: request.
	answer := self cache
		          execute: call request
		          through: [ :each | self send: each of: call ]
		          inBackground: [ :each | self forBackground sendAlone: each ].
	event := answer event.
	[ self readAnswer: answer ] ensure: [ self cleanupConnection ].
	self logClientTransactionRequestDuration: 0 responseDuration: (Time millisecondsSince: start)
]

{ #category : 'private protocol' }
HTTPCacheClient >> around: aSelector do: aBlock [
	"Up to Pharo 14, ZnClient has a message for each of its limits, that sets it for a block. From Pharo 15 on, it sets all of them around the whole request."

	^ (self respondsTo: aSelector)
		  ifTrue: [ self perform: aSelector with: aBlock ]
		  ifFalse: [ aBlock value ]
]

{ #category : 'private protocol' }
HTTPCacheClient >> beForBackground [
	"I am a copy."

	connection := nil.
	answerStream := nil.
	isReceiving := false.
	session := nil.
	options := options copy.
	self
		streaming: false;
		beOneShot
]

{ #category : 'accessing' }
HTTPCacheClient >> cache [
	"Without another one, I have a cache in memory for me alone."

	^ cache ifNil: [ cache := HTTPCache inMemory ]
]

{ #category : 'accessing' }
HTTPCacheClient >> cache: aCache [

	cache := aCache
]

{ #category : 'accessing' }
HTTPCacheClient >> close [

	| stream |
	self closeConnection.
	stream := answerStream.
	answerStream := nil.
	stream ifNotNil: [ stream close ]
]

{ #category : 'private protocol' }
HTTPCacheClient >> closeConnection [
	"What the reader of the last answer did not take yet stays. To close sends what still waits, which fails when the server has gone: nobody needs it then."

	isReceiving := false.
	[ super close ]
		on: NetworkError
		do: [ :error | connection := nil ]
]

{ #category : 'accessing' }
HTTPCacheClient >> event [
	"Answer what the cache did for my last answer, or nil before the first one."

	^ event
]

{ #category : 'private protocol' }
HTTPCacheClient >> finishAnswer [
	"The user of a streaming client read the answer before, or gave it up."

	answerStream ifNil: [ ^ self ].
	answerStream finishReading.
	answerStream := nil
]

{ #category : 'private protocol' }
HTTPCacheClient >> forBackground [
	"Another process asks behind an answer, so it needs a connection of its own. The options are mine."

	^ self copy beForBackground
]

{ #category : 'private protocol' }
HTTPCacheClient >> forgetSentEntity [
	"The contents of a POST or PUT are still in the request that follows. A GET does not mean them."

	request method = #GET ifFalse: [
			sentEntity := request entity.
			^ self ].
	(request hasEntity and: [ request entity == sentEntity ]) ifTrue: [ request resetEntity: nil ].
	sentEntity := nil
]

{ #category : 'private protocol' }
HTTPCacheClient >> getConnectionAndExecute [
	"This is the step of ZnClient that sends the request and reads the answer. Here the cache decides if there is something to send. When a stored body turns out to be broken, it was removed, and the request is made once more."

	self finishAnswer.
	self forgetSentEntity.
	[ self answerThroughCache ]
		on: HTTPCacheLostContent
		do: [ :error | error return: self answerThroughCache ]
]

{ #category : 'initialization' }
HTTPCacheClient >> initialize [

	super initialize.
	isReceiving := false
]

{ #category : 'private protocol' }
HTTPCacheClient >> readAnswer: anAnswer [
	"As ZnClient>>readResponse, with its limits and options, but not from the connection."

	| stream |
	self signalHTTPProgress: 'Reading response'.
	stream := HTTPCacheAnswerStream on: anAnswer.
	[
		self withDefaultCharacterEncoderDo: [
			self around: #withMaximumNumberOfDictionaryEntriesDo: do: [ response := self readResponseFrom: stream ] ] ] ifCurtailed: [
		stream close ].
	self streaming
		ifTrue: [ answerStream := stream ]
		ifFalse: [ stream finishReading ].
	lastUsed := Time totalSeconds
]

{ #category : 'private protocol' }
HTTPCacheClient >> readResponseFrom: aStream [

	(#( HEAD CONNECT ) includes: request method) ifTrue: [ ^ ZnResponse readHeaderFrom: aStream ].
	self streaming ifTrue: [ ^ ZnResponse readStreamingFrom: aStream ].
	^ self reader value: aStream
]

{ #category : 'private protocol' }
HTTPCacheClient >> receiveCookies [
	"They are taken when an answer comes from the network, in transmit:. Those of a stored answer are old: a cookie that came since then must stay."

	^ self
]

{ #category : 'private protocol' }
HTTPCacheClient >> receiveCookiesOf: anAnswer from: aZnUrl [

	(anAnswer fields linesAt: 'Set-Cookie') do: [ :each |
			| cookie |
			cookie := ZnCookie fromString: each.
			cookie defaultDomain: aZnUrl host.
			self session cookieJar add: cookie ]
]

{ #category : 'private protocol' }
HTTPCacheClient >> send: aRequest of: aCall [
	"A server can close a connection that waits for a next request at any time, so a failure there counts only on a new one. A body that was a stream cannot be sent again."

	(self canReuseConnection and: [ isReceiving not ]) ifTrue: [
			[ ^ self transmit: aRequest ]
				on: NetworkError - ConnectionTimedOut
				do: [ :error |
						aRequest body ifNotNil: [ aRequest body: (aCall newBody ifNil: [ error pass ]) ].
						self logIgnoringExceptionOnReusedConnection: error.
						self closeConnection ] ].
	self closeConnection.
	self newConnectionTo: aRequest origin asZnUrl.
	^ self transmit: aRequest
]

{ #category : 'private protocol' }
HTTPCacheClient >> sendAlone: aRequest [
	"Send a request of the cache, without what a client adds."

	^ self withDynamicVariablesDo: [
			  self around: #withTimeoutDo: do: [
					  self newConnectionTo: aRequest origin asZnUrl.
					  self transmit: aRequest ] ]
]

{ #category : 'private protocol' }
HTTPCacheClient >> transmit: aRequest [

	| wire answer |
	self signalHTTPProgress: 'Writing request'.
	wire := HTTPCacheWire on: connection.
	wire keepsConnection: self isOneShot not.
	answer := [
		          wire writeRequest: aRequest.
		          wire readResponseTo: aRequest ] ifCurtailed: [ self closeConnection ].
	self receiveCookiesOf: answer from: aRequest origin asZnUrl.
	answer body ifNil: [ wire keepsConnection ifFalse: [ self closeConnection ] ] ifNotNil: [ :body |
			isReceiving := true.
			body endAction: [ :isComplete |
					(isComplete and: [ wire keepsConnection ])
						ifTrue: [ isReceiving := false ]
						ifFalse: [ self closeConnection ] ] ].
	^ answer
]
