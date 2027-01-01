"
I am one request of a program that speaks with the messages of Zinc, on its way through a cache. I make an HTTPCacheRequest from its ZnRequest, and back, and the same for the answers.

	(HTTPCacheZincCall on: aZnRequest) executeWith: aCache through: [ :each | aClient execute: each ]

Zinc removes the gzip coding when it reads an answer. What I then give to the cache is another representation than the one the server named, so its entity tag becomes a weak one.
"
Class {
	#name : 'HTTPCacheZincCall',
	#superclass : 'Object',
	#instVars : [
		'znRequest',
		'request'
	],
	#category : 'HTTPCache-Core-Zinc',
	#package : 'HTTPCache-Core',
	#tag : 'Zinc'
}

{ #category : 'instance creation' }
HTTPCacheZincCall class >> on: aZnRequest [

	^ self new on: aZnRequest
]

{ #category : 'private' }
HTTPCacheZincCall >> bodyFrom: anEntity [

	anEntity ifNil: [ ^ HTTPCacheBytesBody on: #[  ] ].
	^ (self isStream: anEntity)
		  ifTrue: [ self bodyOver: anEntity ]
		  ifFalse: [
		  HTTPCacheBytesBody on: (ByteArray streamContents: [ :stream | anEntity writeOn: (ZnBivalentWriteStream on: stream) ]) ]
]

{ #category : 'private' }
HTTPCacheZincCall >> bodyOf: anExchange response: aZnResponse [
	"A fallback to HTTP/1.1 uses its own connection. On HTTP/2 only gzip needs the decoder Zinc started when it read the headers."

	| stream body |
	stream := anExchange stream.
	(stream isNil or: [ stream hasAnswer not ]) ifTrue: [
			^ (self bodyFrom: aZnResponse entity)
				  endAction: [ :complete | anExchange cancel ];
				  yourself ].
	(aZnResponse headers at: 'Content-Encoding' ifAbsent: [ '' ]) = 'gzip' ifFalse: [
		^ HTTPCacheHTTP2Body on: stream size: aZnResponse contentLength ].
	body := self bodyFrom: aZnResponse entity.
	body endAction: [ :complete |
			complete
				ifTrue: [
						stream atEnd ifFalse: [
								anExchange cancel.
								HTTPCacheIncomplete signal: 'Bytes after the gzip content' ] ]
				ifFalse: [ anExchange cancel ] ].
	^ body
]

{ #category : 'private' }
HTTPCacheZincCall >> bodyOver: aZnStreamingEntity [
	"Zinc says that the size of a chunked entity is 0 when nothing of it is read yet, and fills a chunk that was cut with zeros. So I read the chunks myself."

	| stream |
	stream := aZnStreamingEntity stream.
	(stream isKindOf: ZnChunkedReadStream) ifTrue: [ ^ HTTPCacheChunkedBody on: stream chunkedStream ].
	^ aZnStreamingEntity contentLength
		  ifNil: [ HTTPCacheUntilCloseBody on: stream ]
		  ifNotNil: [ :size | HTTPCacheLengthBody on: stream size: size ]
]

{ #category : 'private' }
HTTPCacheZincCall >> encodedContents [
	"As Zinc writes it, with its content coding and without a transfer coding."

	| headers |
	headers := znRequest headers copy.
	headers removeKey: 'Transfer-Encoding' ifAbsent: [ ].
	^ ByteArray streamContents: [ :stream |
			  ZnEntityWriter new
				  headers: headers;
				  stream: (ZnBivalentWriteStream on: stream);
				  writeEntity: znRequest entity ]
]

{ #category : 'private' }
HTTPCacheZincCall >> executeOnceWith: aCache through: aBlock [

	^ self znResponseFrom:
		  (aCache execute: request through: [ :each | self responseFrom: (aBlock value: (self znRequestFor: each)) to: each ])
]

{ #category : 'running' }
HTTPCacheZincCall >> executeWith: aCache through: aBlock [
	"The block is given a ZnRequest and answers a ZnResponse. So do I. When a stored body turns out to be broken, it was removed, and the request is made once more."

	^ [ self executeOnceWith: aCache through: aBlock ]
		  on: HTTPCacheLostContent
		  do: [ :error | error return: (self executeOnceWith: aCache through: aBlock) ]
]

{ #category : 'converting' }
HTTPCacheZincCall >> fieldsFrom: someZnHeaders [

	| fields |
	fields := HTTPCacheFields new.
	someZnHeaders headersDo: [ :name :value | fields add: name value: value asString ].
	^ fields
]

{ #category : 'testing' }
HTTPCacheZincCall >> isAboutDecodedContent: someFields to: aRequest [
	"ZnEntityReader decodes gzip and no other coding. A 304 does not always name the coding, but it answers to the weak entity tag that I gave."

	(someFields at: 'Content-Encoding' ifAbsent: [ '' ]) = 'gzip' ifTrue: [ ^ true ].
	^ (aRequest fields membersAt: 'If-None-Match') includes: 'W/' , (someFields at: 'ETag' ifAbsent: [ ^ false ])
]

{ #category : 'testing' }
HTTPCacheZincCall >> isStream: anEntity [

	^ anEntity isKindOf: ZnStreamingEntity
]

{ #category : 'converting' }
HTTPCacheZincCall >> newBody [
	"Answer the content of the request from its start, or nil when there is none, or when it was a stream that was read already."

	| entity |
	entity := znRequest entity ifNil: [ ^ nil ].
	(self isStream: entity) ifFalse: [ ^ HTTPCacheBytesBody on: self encodedContents ].
	request body ifNotNil: [ ^ nil ].
	^ (znRequest headers at: 'Content-Encoding' ifAbsent: [ nil ]) = 'gzip'
		  ifTrue: [ HTTPCacheBytesBody on: self encodedContents ]
		  ifFalse: [ self bodyOver: entity ]
]

{ #category : 'initialization' }
HTTPCacheZincCall >> on: aZnRequest [

	znRequest := aZnRequest.
	request := HTTPCacheRequest
		           method: aZnRequest method
		           url: aZnRequest url printString
		           fields: (self fieldsFrom: aZnRequest headers).
	request body: self newBody
]

{ #category : 'accessing' }
HTTPCacheZincCall >> request [

	^ request
]

{ #category : 'converting' }
HTTPCacheZincCall >> responseFrom: aZnResponse to: aRequest [

	^ self responseFrom: aZnResponse to: aRequest body: [ self bodyFrom: aZnResponse entity ]
]

{ #category : 'private' }
HTTPCacheZincCall >> responseFrom: aZnResponse to: aRequest body: aBlock [

	| response fields |
	fields := (self fieldsFrom: aZnResponse headers) withoutHopByHop.
	response := HTTPCacheResponse status: aZnResponse code fields: fields body: nil.
	response reason: (aZnResponse statusLine reason ifNil: [ '' ]).
	(self isAboutDecodedContent: fields to: aRequest) ifTrue: [
			fields removeAll: #( 'Content-Encoding' 'Content-Length' ).
			self weakenEntityTagOf: fields ].
	(aRequest isHead or: [ response neverHasBody ]) ifFalse: [ response body: aBlock value ].
	^ response
]

{ #category : 'private' }
HTTPCacheZincCall >> send: aRequest through: anH2Client [

	| exchange response answer |
	exchange := anH2Client executeAsync: (self znRequestFor: aRequest).
	^ [
		  response := exchange response.
		  answer := self responseFrom: response to: aRequest body: [ self bodyOf: exchange response: response ].
		  (answer body isNil and: [ response hasEntity ]) ifTrue: [ exchange cancel ].
		  answer ] ifCurtailed: [ exchange cancel ]
]

{ #category : 'running' }
HTTPCacheZincCall >> streamWith: aCache through: anH2Client [

	| answer |
	answer := aCache
		          execute: request
		          on: (HTTPCacheHTTP2Network foreground: [ :each | self send: each through: anH2Client ] background: nil).
	^ [ self streamingResponseFrom: answer ] ifCurtailed: [ answer close ]
]

{ #category : 'converting' }
HTTPCacheZincCall >> streamingResponseFrom: aResponse [
	"Give the caller the body itself. Neither a chunk decoder nor a length limit should hide its end or its close."

	| response length |
	response := ZnResponse new.
	response statusLine: ((ZnStatusLine code: aResponse status)
			 reason: aResponse reason;
			 yourself).
	aResponse fields namesAndValuesDo: [ :name :value | response headers at: name add: value ].
	aResponse body ifNotNil: [ :body |
			length := response contentLength.
			response entity: ((ZnStreamingEntity type: response headers contentType length: length)
					 stream: body;
					 yourself).
			length ifNil: [ response headers clearContentLength ] ].
	^ response
]

{ #category : 'private' }
HTTPCacheZincCall >> weakenEntityTagOf: someFields [

	| tag |
	tag := someFields at: 'ETag' ifAbsent: [ ^ self ].
	(tag beginsWith: 'W/') ifFalse: [ someFields at: 'ETag' put: 'W/' , tag ]
]

{ #category : 'converting' }
HTTPCacheZincCall >> znRequestFor: aRequest [
	"The cache can have changed the fields, and asks with GET behind an answer to HEAD."

	| changed |
	changed := znRequest copy.
	changed
		method: aRequest method;
		headers: ZnHeaders new.
	aRequest fields namesAndValuesDo: [ :name :value | changed headers at: name add: value ].
	^ changed
]

{ #category : 'converting' }
HTTPCacheZincCall >> znResponseFrom: aResponse [

	| stream |
	stream := HTTPCacheAnswerStream on: aResponse.
	^ [
		  request isHead
			  ifTrue: [ ZnResponse readHeaderFrom: stream ]
			  ifFalse: [ ZnResponse readFrom: stream ] ] ensure: [ stream finishReading ]
]
