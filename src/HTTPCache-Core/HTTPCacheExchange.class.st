"
I am one request that a cache answers, from the decision to the answer. I do what an HTTPCacheDecision says: use, ask again, fetch or refuse. I hold what lasts for one request; the cache holds what lasts longer.
"
Class {
	#name : 'HTTPCacheExchange',
	#superclass : 'Object',
	#instVars : [
		'cache',
		'request',
		'network',
		'decision',
		'flight',
		'event'
	],
	#category : 'HTTPCache-Core-Engine',
	#package : 'HTTPCache-Core',
	#tag : 'Engine'
}

{ #category : 'instance creation' }
HTTPCacheExchange class >> cache: aCache request: aRequest network: aNetwork [

	^ self new cache: aCache request: aRequest network: aNetwork
]

{ #category : 'private - answering' }
HTTPCacheExchange >> answerFrom: anEntry [
	"Make the answer that the request asks for from a stored one: the whole, a part of it, or 304."

	| fields |
	cache store noteUseOf: anEntry.
	event remainingLifetime: (cache policy remainingLifetimeOf: anEntry at: cache now).
	fields := anEntry fields copy.
	fields at: 'Age' put: (anEntry ageAt: cache now) printString.
	(#( 200 206 ) includes: anEntry status) ifTrue: [
			(anEntry isUnchangedFor: request) ifTrue: [ ^ self giveNotModified: fields ].
			(request rangeText isNotNil and: [ anEntry allowsRangeOf: request ]) ifTrue: [ ^ self givePartOf: anEntry fields: fields ] ].
	(#( 204 304 ) includes: anEntry status) ifFalse: [ fields at: 'Content-Length' put: anEntry content size printString ].
	^ self
		  give: anEntry status
		  reason: anEntry reason
		  fields: fields
		  body: [ anEntry content open ]
]

{ #category : 'initialization' }
HTTPCacheExchange >> cache: aCache request: aRequest network: aNetwork [

	cache := aCache.
	request := aRequest.
	network := aNetwork.
	event := HTTPCacheEvent new.
	event cacheName: cache name time: cache now request: aRequest
]

{ #category : 'private - running' }
HTTPCacheExchange >> collapse [
	"The first process that wants an address sends the request. The others wait until its answer is stored, and decide again. They wait once: what cannot be used by them is asked for by each. A process never waits for itself."

	flight := cache flights lead: request url ifTaken: [ :taken |
			          taken isLedByMe ifFalse: [
					          taken waitAtMost: cache collapseLimit.
					          self decide.
					          event isCollapsed: decision usesStore ].
			          ^ decision executeOn: self ].
	^ [ decision executeOn: self ] ifCurtailed: [ self land ]
]

{ #category : 'private - running' }
HTTPCacheExchange >> decide [

	| made |
	made := cache decide: request.
	self decide: (network canSendInBackground
			 ifTrue: [ made ]
			 ifFalse: [ made withoutBackground ])
]

{ #category : 'private - running' }
HTTPCacheExchange >> decide: aDecision [

	decision := aDecision.
	event decision: aDecision
]

{ #category : 'private - fetching' }
HTTPCacheExchange >> entryFrom: aResponse requestTime: seconds [

	| entry fields |
	fields := cache policy storableFieldsOf: aResponse.
	entry := HTTPCacheEntry new
		         id: HTTPCacheEntry newId;
		         url: request url;
		         status: aResponse status;
		         reason: aResponse reason;
		         fields: fields;
		         requestTime: seconds;
		         responseTime: cache now;
		         yourself.
	aResponse isPartial ifTrue: [ entry range: (HTTPCacheRange fromContentRange: (fields at: 'Content-Range' ifAbsent: [ '' ])) ].
	entry
		selectors: (self selectorsOf: entry by: (cache policy selectingNamesOf: aResponse));
		unusableAfter: (cache policy unusableAfter: entry).
	^ entry
]

{ #category : 'decisions' }
HTTPCacheExchange >> fetch: aDecision [
	"Send the request. When the server fails, the stored answer can perhaps be given all the same."

	| ticket requestTime response |
	ticket := cache store ticket.
	requestTime := cache now.
	response := [ self send: (aDecision requestFrom: request) ]
		            on: NetworkError , ZnParseError
		            do: [ :error |
			            (self staleReasonFor: aDecision)
				            ifNil: [ error pass ]
				            ifNotNil: [ :reason | ^ self giveStale: aDecision entry reason: reason ] ].
	response isError ifTrue: [
			(self staleReasonFor: aDecision) ifNotNil: [ :reason |
					response close.
					^ self giveStale: aDecision entry reason: reason ] ].
	(response isNotModified and: [ aDecision validatesEntry ]) ifTrue: [
			^ self
				  renew: aDecision entry
				  with: response
				  ticket: ticket
				  requestTime: requestTime ].
	self forgetOutdated: aDecision entry after: response.
	^ self keep: response ticket: ticket requestTime: requestTime
]

{ #category : 'running' }
HTTPCacheExchange >> follow: aDecision [
	"I run behind an answer, in a process of my own. Nobody can handle an error there, so I keep its text in the log. The next request finds out itself."

	self decide: aDecision.
	flight := cache flights lead: request url ifTaken: [ ^ self ].
	[
		[ (self fetch: aDecision) body ifNotNil: [ :body | body drain ] ]
			on: Error
			do: [ :error |
					event failure: error messageText.
					cache log: event ] ] ensure: [ self land ]
]

{ #category : 'private - fetching' }
HTTPCacheExchange >> forgetOutdated: anEntry after: aResponse [
	"The server gave something else in the place of a stored answer. An answer that says no more than ''not now'' or ''not you'' leaves it, and so does a 304 to the condition of the client, which is about what the client holds."

	anEntry ifNil: [ ^ self ].
	(request isGet not or: [ aResponse isNotModified ]) ifTrue: [ ^ self ].
	(aResponse isNonError or: [ #( 404 410 ) includes: aResponse status ]) ifTrue: [ cache store remove: anEntry ]
]

{ #category : 'private - answering' }
HTTPCacheExchange >> give: aResponse [
	"The last step of every way: say what was done."

	event status: aResponse status.
	aResponse event: event.
	aResponse fields add: 'Cache-Status' value: event cacheStatus.
	cache log: event.
	^ aResponse
]

{ #category : 'private - answering' }
HTTPCacheExchange >> give: aStatus reason: aString fields: someFields body: aBlock [

	| response |
	response := HTTPCacheResponse status: aStatus fields: someFields body: nil.
	(request isHead or: [ response neverHasBody ]) ifFalse: [ response body: aBlock value ].
	response reason: aString.
	^ self give: response
]

{ #category : 'private - answering' }
HTTPCacheExchange >> giveNotModified: someFields [
	"Without what describes a content that is not sent (RFC 9110 section 15.4.5)."

	someFields removeAll: #( 'Content-Length' 'Content-Encoding' 'Content-Language' 'Content-Range' 'Content-Type' ).
	^ self
		  give: 304
		  reason: 'Not Modified'
		  fields: someFields
		  body: [ nil ]
]

{ #category : 'private - answering' }
HTTPCacheExchange >> givePartOf: anEntry fields: someFields [

	| part offset |
	part := (anEntry partFor: request) ifNil: [
			        someFields
				        at: 'Content-Range' put: 'bytes */' , anEntry totalSize printString;
				        at: 'Content-Length' put: '0'.
			        ^ self
				          give: 416
				          reason: 'Range Not Satisfiable'
				          fields: someFields
				          body: [ nil ] ].
	offset := anEntry isPartial
		          ifTrue: [ anEntry range first ]
		          ifFalse: [ 0 ].
	someFields
		at: 'Content-Range' put: part printString;
		at: 'Content-Length' put: part size printString.
	^ self
		  give: 206
		  reason: 'Partial Content'
		  fields: someFields
		  body: [ anEntry content openFrom: part first - offset to: part last - offset ]
]

{ #category : 'private - fetching' }
HTTPCacheExchange >> giveStale: anEntry reason: aReason [

	event note: aReason.
	self land.
	^ self answerFrom: anEntry
]

{ #category : 'private - running' }
HTTPCacheExchange >> invalidateFor: aResponse since: aTicket [
	"The addresses that the answer names go too, but only those of the same origin: a server must not empty the cache of another. Answer the ticket with which the answer itself can be stored."

	| urls ticket |
	urls := OrderedCollection with: request url.
	#( 'Location' 'Content-Location' ) do: [ :name |
			(aResponse fields linesAt: name) do: [ :value |
				(request resolve: value) ifNotNil: [ :url | (request isSameOrigin: url) ifTrue: [ urls addIfNotPresent: url ] ] ] ].
	ticket := cache store invalidate: request url since: aTicket.
	urls allButFirstDo: [ :each | cache store invalidate: each ].
	event note: (HTTPCacheReason rule: #invalidated detail: (' ' join: urls)).
	^ ticket
]

{ #category : 'private - fetching' }
HTTPCacheExchange >> is: anEntry inPlaceOf: anOldEntry [
	"Would the same request have been given the old one? A part does not replace the whole that it is a part of, nor another part of it."

	(anOldEntry matches: request) ifFalse: [ ^ false ].
	(anEntry isMoreRecentThan: anOldEntry) ifFalse: [ ^ false ].
	anEntry isPartial ifFalse: [ ^ true ].
	(anOldEntry entityTag = anEntry entityTag and: [ anOldEntry lastModified = anEntry lastModified ]) ifFalse: [ ^ true ].
	^ anOldEntry isPartial and: [ anEntry range includes: anOldEntry range ]
]

{ #category : 'private - fetching' }
HTTPCacheExchange >> keep: aResponse ticket: aTicket requestTime: seconds [
	"Answer the answer, and store it while it is read, if that is allowed."

	| candidate verdict |
	request isHead ifTrue: [
			self learnFromHead: aResponse requestTime: seconds.
			^ self give: aResponse ].
	candidate := self entryFrom: aResponse requestTime: seconds.
	verdict := cache policy verdictOn: candidate to: request.
	verdict isStorable ifTrue: [ (self objectionToSizeOf: aResponse as: candidate) ifNotNil: [ :objection | verdict := objection ] ].
	event verdict: verdict.
	verdict isStorable
		ifTrue: [ self record: aResponse as: candidate ticket: aTicket ]
		ifFalse: [ self land ].
	^ self give: aResponse
]

{ #category : 'private - running' }
HTTPCacheExchange >> land [

	flight ifNotNil: [ :mine |
			flight := nil.
			cache flights land: mine ]
]

{ #category : 'private - fetching' }
HTTPCacheExchange >> learnFromHead: aResponse requestTime: seconds [
	"RFC 9111 section 4.3.5: an answer to HEAD with the validators of a stored answer renews it, and one with others says that it is outdated. One without validators proves nothing, so it does not renew. A request with no-store changes nothing."

	(aResponse status ~= 200 or: [ request directives includes: 'no-store' ]) ifTrue: [ ^ self ].
	(cache store entriesFor: request url) select: [ :each | each matches: request ] thenDo: [ :each |
			(each hasSameValidatorsAs: aResponse)
				ifTrue: [ self renewFromHead: each with: aResponse requestTime: seconds ]
				ifFalse: [ cache store remove: each ] ]
]

{ #category : 'private - running' }
HTTPCacheExchange >> lookUp [

	self decide.
	(request isGet and: [ request hasRange not and: [ decision isCollapsible ] ]) ifTrue: [ ^ self collapse ].
	^ decision executeOn: self
]

{ #category : 'private - running' }
HTTPCacheExchange >> lookUpOrFetch [
	"A store on disk can find out late that a content is gone or broken. Nothing was given of it, so the request can still be sent."

	| lost |
	[ ^ self lookUp ]
		on: HTTPCacheLostContent
		do: [ :error | lost := error messageText ].
	self land.
	self decide: (cache policy decideWithout: lost for: request).
	^ decision executeOn: self
]

{ #category : 'private' }
HTTPCacheExchange >> objectionToSizeOf: aResponse as: anEntry [
	"When the size is not known yet, the writer finds out later."

	| size |
	size := (aResponse body ifNil: [ ^ nil ]) size ifNil: [ ^ nil ].
	size > cache store entryLimit ifTrue: [ ^ HTTPCacheVerdict refuse: #tooLarge detail: size printString , ' bytes' ].
	(anEntry isWholeWith: size) ifFalse: [
		^ HTTPCacheVerdict refuse: #partOfWrongSize detail: size printString , ' bytes for ' , anEntry range printString ].
	^ nil
]

{ #category : 'private - running' }
HTTPCacheExchange >> pass: aString rule: aSymbol [

	self decide: (HTTPCacheFetch forwardReason: aString reason: (HTTPCacheReason rule: aSymbol detail: request method) entry: nil).
	^ self give: (self send: request)
]

{ #category : 'private - fetching' }
HTTPCacheExchange >> record: aResponse as: anEntry ticket: aTicket [
	"An answer without a content is stored at once."

	| writer |
	writer := cache store writerFor: anEntry ticket: aTicket superseding: [ :old | self is: anEntry inPlaceOf: old ].
	writer doneAction: [ self land ].
	aResponse body ifNil: [ ^ writer commit ].
	aResponse body isExhausted ifTrue: [ writer commit ].
	aResponse body: (HTTPCacheRecordedBody on: aResponse body writer: writer)
]

{ #category : 'decisions' }
HTTPCacheExchange >> refuse: aDecision [

	| fields |
	fields := HTTPCacheFields new.
	fields
		add: 'Date' value: (HTTPCacheDate print: cache now);
		add: 'Content-Length' value: '0'.
	^ self give: (HTTPCacheResponse status: 504 fields: fields body: nil)
]

{ #category : 'private - fetching' }
HTTPCacheExchange >> renew: anEntry with: aResponse requestTime: seconds [
	"The server says that this request would have been given the stored content. A 304 can bring another Vary, so what the request holds for the fields that it names is what chose the content now. It can also bring a no-cache or a private that names a field that is already stored."

	| renewed |
	renewed := anEntry renewedBy: (cache policy storableFieldsOf: aResponse) requestTime: seconds responseTime: cache now.
	renewed fields removeAll: (cache policy unstorableNamesIn: renewed directives).
	renewed
		selectors: (self selectorsOf: renewed by: (cache policy selectingNamesOf: renewed));
		unusableAfter: (cache policy unusableAfter: renewed).
	^ renewed
]

{ #category : 'private - fetching' }
HTTPCacheExchange >> renew: anEntry with: aResponse ticket: aTicket requestTime: seconds [
	"RFC 9111 section 4.3.4. A 304 that speaks of another content than the stored one says nothing about it: then the request is sent again as the client made it. A 304 to HEAD renews the stored answer to GET."

	| renewed verdict |
	aResponse close.
	(anEntry isNamedBy: aResponse) ifFalse: [ ^ self sendAgainWithout: anEntry ticket: aTicket ].
	renewed := self renew: anEntry with: aResponse requestTime: seconds.
	event note: (HTTPCacheReason rule: #validated).
	verdict := cache policy verdictOn: renewed to: request asGet.
	event verdict: verdict.
	verdict isStorable
		ifTrue: [ cache store replace: anEntry by: renewed ]
		ifFalse: [ cache store remove: anEntry ].
	self land.
	^ self answerFrom: renewed
]

{ #category : 'private - fetching' }
HTTPCacheExchange >> renewFromHead: anEntry with: aResponse requestTime: seconds [

	| renewed |
	renewed := self renew: anEntry with: aResponse requestTime: seconds.
	event note: (HTTPCacheReason rule: #freshenedByHead).
	(cache policy verdictOn: renewed to: request asGet) isStorable
		ifTrue: [ cache store replace: anEntry by: renewed ]
		ifFalse: [ cache store remove: anEntry ]
]

{ #category : 'private - fetching' }
HTTPCacheExchange >> renewInBackground: aDecision [

	| behind |
	behind := request copy.
	behind fields removeAll: #( 'If-None-Match' 'If-Modified-Since' 'If-Range' 'Range' ).
	behind method: 'GET'.
	[ (self class cache: cache request: behind network: network asBackground) follow: aDecision ] forkNamed:
		'HTTP cache: ' , request url
]

{ #category : 'running' }
HTTPCacheExchange >> run [

	cache isEnabled ifFalse: [ ^ self pass: 'bypass' rule: #disabled ].
	request isAnswerableFromStore ifFalse: [ ^ self writeThrough ].
	request hasContent ifTrue: [ ^ self pass: 'bypass' rule: #requestWithContent ].
	^ self lookUpOrFetch
]

{ #category : 'private - fetching' }
HTTPCacheExchange >> selectorsOf: anEntry by: someNames [

	^ someNames sorted collect: [ :each | HTTPCacheSelector fieldName: each request: request salt: anEntry id ]
]

{ #category : 'private - running' }
HTTPCacheExchange >> send: aRequest [
	"An answer without a Date gets the time at which it came, when it is kept and when it is passed on (RFC 9110 section 6.6.1)."

	| response |
	response := network send: aRequest.
	(response fields includes: 'Date') ifFalse: [ response fields add: 'Date' value: (HTTPCacheDate print: cache now) ].
	event forwardStatus: response status.
	^ response
]

{ #category : 'private - fetching' }
HTTPCacheExchange >> sendAgainWithout: anEntry ticket: aTicket [
	"The age of the answer counts from this second request."

	| seconds |
	cache store remove: anEntry.
	seconds := cache now.
	^ self keep: (self send: request) ticket: aTicket requestTime: seconds
]

{ #category : 'private - fetching' }
HTTPCacheExchange >> staleReasonFor: aDecision [

	^ aDecision entry ifNotNil: [ :entry | cache policy staleReasonFor: entry to: request at: cache now ]
]

{ #category : 'decisions' }
HTTPCacheExchange >> use: aDecision [

	^ self answerFrom: aDecision entry
]

{ #category : 'decisions' }
HTTPCacheExchange >> useAndRenew: aDecision [
	"Open the stored answer first: what is asked behind it can take its place."

	| response |
	response := self answerFrom: aDecision entry.
	self renewInBackground: aDecision asRenewal.
	^ response
]

{ #category : 'private - running' }
HTTPCacheExchange >> writeThrough [
	"Any other method goes to the server. When it is not known to be safe, and the server did not refuse it, what is stored for its address goes (RFC 9111 section 4.4). When nobody knows if the server did it, that goes too."

	| ticket response |
	self decide:
		(HTTPCacheFetch forwardReason: 'method' reason: (HTTPCacheReason rule: #methodForwarded detail: request method) entry: nil).
	request isSafe ifTrue: [ ^ self give: (self send: request) ].
	ticket := cache store ticket.
	response := [ self send: request ] ifCurtailed: [ cache store invalidate: request url ].
	response isNonError ifTrue: [ ticket := self invalidateFor: response since: ticket ].
	request isPost ifTrue: [ ^ self keep: response ticket: ticket requestTime: event time ].
	^ self give: response
]
