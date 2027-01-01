"
I test what a private cache does with requests, from the question to the answer.
"
Class {
	#name : 'HTTPCacheTest',
	#superclass : 'HTTPCacheTestCase',
	#category : 'HTTPCache-Tests-Engine',
	#package : 'HTTPCache-Tests',
	#tag : 'Engine'
}

{ #category : 'tests' }
HTTPCacheTest >> testAccountsAreKeptApart [

	origin answer: 200 fields: { ('Cache-Control' -> 'max-age=60') } body: 'for Ann'.
	origin answer: 200 fields: { ('Cache-Control' -> 'max-age=60') } body: 'for Bob'.
	2 timesRepeat: [
			self assert: (self readWith: { ('Authorization' -> 'Bearer Ann') }) equals: 'for Ann'.
			self assert: (self readWith: { ('Authorization' -> 'Bearer Bob') }) equals: 'for Bob' ].
	self assertAsked: 2
]

{ #category : 'tests' }
HTTPCacheTest >> testAccountsInTheAddressAreKeptApart [

	origin answer: 200 fields: { ('Cache-Control' -> 'max-age=60') } body: 'for Ann'.
	origin answer: 200 fields: { ('Cache-Control' -> 'max-age=60') } body: 'for Bob'.
	2 timesRepeat: [
			#( 'ann:x' 'for Ann' 'bob:y' 'for Bob' ) pairsDo: [ :account :content |
					| request |
					request := HTTPCacheRequest method: 'GET' url: ('http://{1}@example.org/page' format: { account }).
					self assert: (self textOf: (self execute: request)) equals: content ] ].
	self assertAsked: 2
]

{ #category : 'tests' }
HTTPCacheTest >> testAgeFromAnotherCacheCounts [

	self store: 'one' with: {
			('Cache-Control' -> 'max-age=60').
			('Age' -> '50') }.
	clock advance: 9.
	self assert: self get rule: #fresh.
	clock advance: 1.
	self store: 'two' with: { ('Cache-Control' -> 'max-age=60') }
]

{ #category : 'tests' }
HTTPCacheTest >> testAnswerFromBeforeTheInvalidationIsNotKept [
	"The PUT is done while the answer to an earlier GET is still on its way."

	| response |
	origin answer: 200 fields: { ('Cache-Control' -> 'max-age=60') } body: 'old'.
	response := self get.
	origin answer: 200 fields: #(  ) body: 'done'.
	(self ask: 'PUT' with: #(  )) contents.
	self assert: (self textOf: response) equals: 'old'.
	self assertEmpty: cache store entries
]

{ #category : 'tests' }
HTTPCacheTest >> testAnswerWithoutDateGetsOne [
	"RFC 9110 section 6.6.1: when it is kept and when it is passed on."

	#( 'GET' 'POST' 'OPTIONS' ) do: [ :each |
			origin answer: 200 fields: #(  ) body: 'one'.
			self assert: ((self ask: each with: #(  )) fields at: 'Date' ifAbsent: [ nil ]) equals: (self date: 0) ].
	cache switchOff.
	origin answer: 200 fields: #(  ) body: 'one'.
	self assert: (self get fields at: 'Date' ifAbsent: [ nil ]) equals: (self date: 0).
	origin answer: 200 fields: { ('Date' -> 'yesterday') } body: 'one'.
	self assert: (self get fields linesAt: 'Date') equals: #( 'yesterday' )
]

{ #category : 'tests' }
HTTPCacheTest >> testBodyThatBreaksIsNotKept [

	origin do: [ :request |
			HTTPCacheResponse
				status: 200
				fields: (HTTPCacheFields withAll: { ('Cache-Control' -> 'max-age=60') })
				body: (HTTPCacheLengthBody on: 'hel' asByteArray readStream size: 5) ].
	self should: [ self read ] raise: HTTPCacheIncomplete.
	self assertEmpty: cache store entries
]

{ #category : 'tests' }
HTTPCacheTest >> testBodyThatIsGivenUpIsNotKept [

	origin answer: 200 fields: { ('Cache-Control' -> 'max-age=60') } body: (String new: 100000 withAll: $a).
	self get body
		next: 10;
		yourself;
		close.
	self assertEmpty: cache store entries
]

{ #category : 'tests' }
HTTPCacheTest >> testChangedContentReplaces [

	self store: 'one' with: { ('ETag' -> '"a"') }.
	self store: 'two' with: {
			('ETag' -> '"b"').
			('Cache-Control' -> 'max-age=60') }.
	self assert: self read equals: 'two'.
	self assertAsked: 2
]

{ #category : 'tests' }
HTTPCacheTest >> testClientWithTheSameContentGetsNotModified [

	| response |
	self store: 'one' with: {
			('Cache-Control' -> 'max-age=60').
			('ETag' -> '"a"') }.
	response := self getWith: { ('If-None-Match' -> 'W/"a"') }.
	self assert: response status equals: 304.
	self assert: response body isNil.
	self assert: (self readWith: { ('If-None-Match' -> '"b"') }) equals: 'one'.
	self assertAsked: 1
]

{ #category : 'tests' }
HTTPCacheTest >> testClockThatWentBack [

	self store: 'one' with: {
			('Cache-Control' -> 'max-age=60').
			('ETag' -> '"a"') }.
	clock advance: -1000.
	origin answer: 304 fields: #(  ) body: nil.
	self assert: self get rule: #clockWentBack
]

{ #category : 'tests' }
HTTPCacheTest >> testControlCharactersDoNotEndALine [
	"A value with a CR can be read as two lines by another program, and could not be written to a folder."

	self store: 'one' with: {
			('Cache-Control' -> 'max-age=60').
			('X' -> 'a\b' withCRs) }.
	self assert: (self get fields at: 'X' ifAbsent: [ nil ]) equals: 'a b'.
	self assertAsked: 1
]

{ #category : 'tests' }
HTTPCacheTest >> testDelayOfTheSecondRequestCounts [
	"RFC 9111 section 4.2.3: the time that an answer was on its way is a part of its age, also when the request was sent again after a 304 for another content."

	self store: 'one' with: { ('ETag' -> '"a"') }.
	origin answer: 304 fields: { ('ETag' -> '"b"') } body: nil.
	origin do: [ :request |
			clock advance: 30.
			HTTPCacheResponse
				status: 200
				fields: (HTTPCacheFields withAll: {
							 ('Cache-Control' -> 'max-age=20').
							 ('Age' -> '5') })
				body: (HTTPCacheBytesBody on: 'two' asByteArray) ].
	self assert: self read equals: 'two'.
	self store: 'three' with: #(  )
]

{ #category : 'tests' }
HTTPCacheTest >> testErrorBehindAnAnswerIsLogged [
	"An error that nobody handles would stop an image without a window."

	self store: 'one' with: { ('Cache-Control' -> 'max-age=60, stale-while-revalidate=100') }.
	clock advance: 100.
	(cache
		 execute: (HTTPCacheRequest method: 'GET' url: self url)
		 through: [ :request | self fail ]
		 inBackground: [ :request | self error: 'Broken' ]) contents.
	50 timesRepeat: [ cache log last failure ifNil: [ (Delay forMilliseconds: 20) wait ] ].
	self assert: cache log last failure equals: 'Broken'
]

{ #category : 'tests' }
HTTPCacheTest >> testErrorWithoutStaleIfErrorIsGiven [
	"An answer that is fresh, but too old for the client, is not given in the place of an error when nobody allows it."

	self store: 'one' with: { ('Cache-Control' -> 'max-age=60') }.
	clock advance: 10.
	origin answer: 503 fields: #(  ) body: 'down'.
	self assert: (self getWith: { ('Cache-Control' -> 'max-age=0') }) status equals: 503.
	origin answer: 503 fields: #(  ) body: 'down'.
	self assert: (self readWith: { ('Cache-Control' -> 'max-age=0, stale-if-error=5') }) equals: 'one'
]

{ #category : 'tests' }
HTTPCacheTest >> testFreshAnswerIsUsed [

	| response |
	self store: 'one' with: { ('Cache-Control' -> 'max-age=60') }.
	clock advance: 59.
	response := self get.
	self assert: (self textOf: response) equals: 'one'.
	self assert: (response fields at: 'Age' ifAbsent: [ nil ]) equals: '59'.
	self assert: response rule: #fresh.
	self assertAsked: 1
]

{ #category : 'tests - storing' }
HTTPCacheTest >> testGetWithContentIsNotKept [
	"Some servers search with it, so the address alone does not say what the answer is for."

	self store: 'all' with: { ('Cache-Control' -> 'max-age=60') }.
	origin answer: 200 fields: { ('Cache-Control' -> 'max-age=60') } body: 'some'.
	self
		assert: (self execute: ((HTTPCacheRequest method: 'GET' url: self url)
					  body: (HTTPCacheBytesBody on: #[ 1 2 ]);
					  yourself)) contents asString
		equals: 'some'.
	self assert: self read equals: 'all'
]

{ #category : 'tests' }
HTTPCacheTest >> testGuessedFreshness [
	"A tenth of the time since it changed."

	self store: 'one' with: { ('Last-Modified' -> (self date: -1000)) }.
	clock advance: 99.
	self assert: self get rule: #fresh.
	clock advance: 1.
	origin answer: 304 fields: #(  ) body: nil.
	self assert: self get rule: #stale
]

{ #category : 'tests' }
HTTPCacheTest >> testHeadFromGet [

	| response |
	self store: 'one' with: { ('Cache-Control' -> 'max-age=60') }.
	response := self ask: 'HEAD' with: #(  ).
	self assert: response body isNil.
	self assert: (response fields at: 'Content-Length' ifAbsent: [ nil ]) equals: '3'.
	self assertAsked: 1
]

{ #category : 'tests' }
HTTPCacheTest >> testHeadRenewsOrRemoves [

	self store: 'one' with: {
			('Cache-Control' -> 'max-age=60').
			('ETag' -> '"a"') }.
	clock advance: 100.
	origin
		answer: 200
		fields: {
				('Cache-Control' -> 'max-age=60').
				('ETag' -> '"a"') }
		body: nil.
	self ask: 'HEAD' with: #(  ).
	self assert: self read equals: 'one'.
	self assertAsked: 2.
	clock advance: 100.
	origin answer: 200 fields: { ('ETag' -> '"b"') } body: nil.
	self ask: 'HEAD' with: #(  ).
	self assertEmpty: cache store entries
]

{ #category : 'tests' }
HTTPCacheTest >> testHeadThatIsValidatedRenews [

	self store: 'one' with: {
			('Cache-Control' -> 'max-age=60').
			('ETag' -> '"1"') }.
	clock advance: 60.
	origin
		answer: 304
		fields: {
				('Cache-Control' -> 'max-age=60').
				('ETag' -> '"1"') }
		body: nil.
	self assert: (self ask: 'HEAD' with: #(  )) status equals: 200.
	self assert: self read equals: 'one'.
	self assertAsked: 2
]

{ #category : 'tests' }
HTTPCacheTest >> testHeadWithNoStoreLeavesWhatIsStored [

	self store: 'one' with: {
			('Cache-Control' -> 'max-age=60').
			('ETag' -> '"a"') }.
	origin answer: 200 fields: { ('ETag' -> '"b"') } body: nil.
	self ask: 'HEAD' with: { ('Cache-Control' -> 'no-store') }.
	self assert: self read equals: 'one'
]

{ #category : 'tests' }
HTTPCacheTest >> testInvalidateAndRemoveAll [

	self store: 'one' with: { ('Cache-Control' -> 'max-age=60') }.
	cache invalidate: 'HTTP://EXAMPLE.org:80/page#top'.
	self assertEmpty: cache store entries.
	self store: 'two' with: { ('Cache-Control' -> 'max-age=60') }.
	cache removeAll.
	self assertEmpty: cache store entries
]

{ #category : 'tests' }
HTTPCacheTest >> testLargeContent [

	| text |
	text := String streamContents: [ :stream | 1 to: 100000 do: [ :each | stream print: each ] ].
	self store: text with: { ('Cache-Control' -> 'max-age=60') }.
	self assert: self read equals: text.
	self assert: (self readWith: { ('Range' -> 'bytes=262140-262150') }) equals: (text copyFrom: 262141 to: 262151).
	self assertAsked: 1
]

{ #category : 'tests' }
HTTPCacheTest >> testLastModifiedIsAsked [

	| modified |
	modified := self date: -1000.
	self store: 'one' with: { ('Last-Modified' -> modified) }.
	clock advance: 5000.
	origin answer: 304 fields: #(  ) body: nil.
	self assert: self read equals: 'one'.
	self assert: (origin requests last fields at: 'If-Modified-Since' ifAbsent: [ nil ]) equals: modified
]

{ #category : 'tests' }
HTTPCacheTest >> testMaxStaleWithoutNumber [

	self store: 'one' with: { ('Cache-Control' -> 'max-age=60') }.
	clock advance: 100000.
	self assert: (self readWith: { ('Cache-Control' -> 'max-stale') }) equals: 'one'.
	origin answer: 200 fields: #(  ) body: 'two'.
	self assert: (self readWith: { ('Cache-Control' -> 'max-stale=60') }) equals: 'two'
]

{ #category : 'tests' }
HTTPCacheTest >> testMustRevalidateIsNeverGivenStale [

	cache staleWhenUnreachable: 1 day.
	self store: 'one' with: {
			('Cache-Control' -> 'max-age=60, must-revalidate, stale-if-error=1000').
			('ETag' -> '"a"') }.
	clock advance: 100.
	origin fail.
	self should: [ self get ] raise: ConnectionTimedOut
]

{ #category : 'tests' }
HTTPCacheTest >> testNoCacheAsksEachTime [

	self store: 'one' with: {
			('Cache-Control' -> 'max-age=60, no-cache').
			('ETag' -> '"a"') }.
	origin answer: 304 fields: #(  ) body: nil.
	self assert: self get rule: #responseNoCache
]

{ #category : 'tests' }
HTTPCacheTest >> testNoContent [

	origin answer: 204 fields: { ('Cache-Control' -> 'max-age=60') } body: nil.
	self assert: self get status equals: 204.
	self assert: self get body isNil.
	self assertAsked: 1
]

{ #category : 'tests' }
HTTPCacheTest >> testNoStore [

	| response |
	origin answer: 200 fields: { ('Cache-Control' -> 'no-store, max-age=60') } body: 'one'.
	response := self get.
	response contents.
	self assert: response verdict: #responseNoStore.
	self assertEmpty: cache store entries
]

{ #category : 'tests' }
HTTPCacheTest >> testNotModifiedForAnotherContent [
	"The 304 names a content that is not the stored one: the request goes again without a condition."

	self store: 'one' with: { ('ETag' -> '"a"') }.
	origin answer: 304 fields: { ('ETag' -> '"b"') } body: nil.
	origin answer: 200 fields: { ('ETag' -> '"b"') } body: 'two'.
	self assert: self read equals: 'two'.
	self assertAsked: 3.
	self deny: origin requests last isConditional
]

{ #category : 'tests' }
HTTPCacheTest >> testNotModifiedForTheClientLeavesWhatIsStored [
	"There is no validator to ask with. The condition of the client is about what the client holds."

	self store: 'one' with: { ('Cache-Control' -> 'max-age=60') }.
	clock advance: 60.
	origin answer: 304 fields: #(  ) body: nil.
	self assert: (self getWith: { ('If-None-Match' -> '*') }) status equals: 304.
	self assert: (self readWith: { ('Cache-Control' -> 'max-stale=60') }) equals: 'one'
]

{ #category : 'tests' }
HTTPCacheTest >> testNotModifiedRenews [

	| response |
	self store: 'one' with: {
			('Cache-Control' -> 'max-age=60').
			('ETag' -> '"a"').
			('X-Color' -> 'red') }.
	clock advance: 100.
	origin
		answer: 304
		fields: {
				('ETag' -> '"a"').
				('Cache-Control' -> 'max-age=200').
				('X-Color' -> 'blue').
				('Content-Length' -> '99') }
		body: nil.
	response := self get.
	self assert: (origin requests last fields at: 'If-None-Match' ifAbsent: [ nil ]) equals: '"a"'.
	self assert: response status equals: 200.
	self assert: (self textOf: response) equals: 'one'.
	self assert: (response fields at: 'X-Color' ifAbsent: [ nil ]) equals: 'blue'.
	self assert: (response fields at: 'Content-Length' ifAbsent: [ nil ]) equals: '3'.
	self assert: (response fields at: 'Age' ifAbsent: [ nil ]) equals: '0'.
	clock advance: 199.
	self assert: self read equals: 'one'.
	self assertAsked: 2.
	self assert: cache store entries size equals: 1
]

{ #category : 'tests' }
HTTPCacheTest >> testNotModifiedThatNamesAStoredField [
	"A no-cache that comes with a 304 can name a field that was stored before."

	self store: 'one' with: {
			('Cache-Control' -> 'max-age=60').
			('ETag' -> '"1"').
			('X-Token' -> 'secret') }.
	clock advance: 60.
	origin
		answer: 304
		fields: {
				('Cache-Control' -> 'max-age=60, no-cache="x-token"').
				('ETag' -> '"1"') }
		body: nil.
	self read.
	self deny: (self get fields includes: 'X-Token').
	self assertAsked: 2
]

{ #category : 'tests' }
HTTPCacheTest >> testNotModifiedWithAnotherVary [
	"What the request that was validated holds for the new names is what chooses the answer from now on."

	self store: 'one' with: {
			('Cache-Control' -> 'max-age=60').
			('ETag' -> '"1"') }.
	clock advance: 60.
	origin
		answer: 304
		fields: {
				('Cache-Control' -> 'max-age=60').
				('ETag' -> '"1"').
				('Vary' -> 'Accept-Language') }
		body: nil.
	self assert: (self readWith: { ('Accept-Language' -> 'fr') }) equals: 'one'.
	origin answer: 200 fields: #(  ) body: 'english'.
	self assert: (self readWith: { ('Accept-Language' -> 'fr') }) equals: 'one'.
	self assert: (self readWith: { ('Accept-Language' -> 'en') }) equals: 'english'
]

{ #category : 'tests' }
HTTPCacheTest >> testOnlyIfCached [

	| response |
	response := self getWith: { ('Cache-Control' -> 'only-if-cached') }.
	self assert: response status equals: 504.
	self assertAsked: 0.
	self store: 'one' with: { ('Cache-Control' -> 'max-age=60') }.
	self assert: (self readWith: { ('Cache-Control' -> 'only-if-cached') }) equals: 'one'
]

{ #category : 'tests' }
HTTPCacheTest >> testPartOfAPart [

	origin
		answer: 206
		fields: {
				('Cache-Control' -> 'max-age=60').
				('Content-Range' -> 'bytes 5-9/10') }
		body: '56789'.
	self assert: (self readWith: { ('Range' -> 'bytes=5-') }) equals: '56789'.
	self assert: (self readWith: { ('Range' -> 'bytes=6-7') }) equals: '67'.
	self assertAsked: 1.
	self store: '0123456789' with: { ('Cache-Control' -> 'max-age=60') }.
	self assert: (self readWith: { ('Range' -> 'bytes=1-2') }) equals: '12'.
	self assertAsked: 2
]

{ #category : 'tests' }
HTTPCacheTest >> testPartOfWrongSizeIsNotKept [

	| response |
	origin
		answer: 206
		fields: {
				('Cache-Control' -> 'max-age=60').
				('Content-Range' -> 'bytes 5-9/10') }
		body: '567'.
	response := self getWith: { ('Range' -> 'bytes=5-9') }.
	self assert: (self textOf: response) equals: '567'.
	self assert: response verdict: #partOfWrongSize.
	self assertEmpty: cache store entries
]

{ #category : 'tests' }
HTTPCacheTest >> testPostThatIsOvertakenIsNotKept [
	"A PUT is sent and answered while the POST is on its way."

	origin do: [ :request |
			origin answer: 200 fields: #(  ) body: 'done'.
			(self ask: 'PUT' with: #(  )) contents.
			HTTPCacheResponse
				status: 200
				fields: (HTTPCacheFields withAll: {
							 ('Cache-Control' -> 'max-age=100').
							 ('Content-Location' -> '/page') })
				body: (HTTPCacheBytesBody on: 'old' asByteArray) ].
	self assert: (self textOf: (self ask: 'POST' with: #(  ))) equals: 'old'.
	self assertEmpty: cache store entries
]

{ #category : 'tests' }
HTTPCacheTest >> testPostWithContentLocation [

	origin
		answer: 200
		fields: {
				('Cache-Control' -> 'max-age=60').
				('Content-Location' -> '/page') }
		body: 'one'.
	(self ask: 'POST' with: #(  )) contents.
	self assert: self read equals: 'one'.
	self assertAsked: 1
]

{ #category : 'tests' }
HTTPCacheTest >> testRangeFromWhole [

	| response |
	self store: '0123456789' with: { ('Cache-Control' -> 'max-age=60') }.
	response := self getWith: { ('Range' -> 'bytes=2-4') }.
	self assert: response status equals: 206.
	self assert: (response fields at: 'Content-Range' ifAbsent: [ nil ]) equals: 'bytes 2-4/10'.
	self assert: (self textOf: response) equals: '234'.
	self assert: (self readWith: { ('Range' -> 'bytes=-3') }) equals: '789'.
	self assert: (self getWith: { ('Range' -> 'bytes=10-') }) status equals: 416.
	self assertAsked: 1
]

{ #category : 'tests' }
HTTPCacheTest >> testRefusedUnsafeMethodInvalidatesNothing [

	self store: 'one' with: { ('Cache-Control' -> 'max-age=60') }.
	origin answer: 403 fields: #(  ) body: 'no'.
	(self ask: 'DELETE' with: #(  )) contents.
	self assert: self read equals: 'one'
]

{ #category : 'tests' }
HTTPCacheTest >> testRequestDirectives [

	self store: 'one' with: {
			('Cache-Control' -> 'max-age=60').
			('ETag' -> '"a"') }.
	clock advance: 30.
	{
		('no-cache' -> #requestNoCache).
		('max-age=29' -> #requestMaxAge).
		('min-fresh=31' -> #requestMinFresh) } do: [ :each |
			origin answer: 304 fields: { ('Age' -> '30') } body: nil.
			self assert: (self getWith: { ('Cache-Control' -> each key) }) rule: each value ].
	#( 'max-age=30' 'min-fresh=30' ) do: [ :each | self assert: (self getWith: { ('Cache-Control' -> each) }) rule: #fresh ].
	clock advance: 40.
	self assert: (self getWith: { ('Cache-Control' -> 'max-stale=10') }) rule: #maxStale
]

{ #category : 'tests' }
HTTPCacheTest >> testRequestNoStoreLeavesWhatIsStored [

	self store: 'one' with: { ('Cache-Control' -> 'max-age=60') }.
	origin answer: 200 fields: { ('Cache-Control' -> 'max-age=60') } body: 'two'.
	self assert: (self readWith: { ('Cache-Control' -> 'no-store') }) equals: 'two'.
	self assert: self read equals: 'one'
]

{ #category : 'tests' }
HTTPCacheTest >> testServerDown [

	self store: 'one' with: { ('Cache-Control' -> 'max-age=60') }.
	clock advance: 100.
	origin fail.
	self should: [ self get ] raise: ConnectionTimedOut.
	cache staleWhenUnreachable: 1 hour.
	origin fail.
	self assert: self read equals: 'one'
]

{ #category : 'tests' }
HTTPCacheTest >> testSizeStaysUnderTheLimit [

	cache sizeLimit: 200000.
	1 to: 20 do: [ :each |
			clock advance: 1.
			origin answer: 200 fields: { ('Cache-Control' -> 'max-age=60') } body: (String new: 30000 withAll: $a).
			(self execute: (HTTPCacheRequest method: 'GET' url: self url , each printString)) contents.
			self assert: cache store usedSize <= 200000 ].
	self assert: (cache store entriesFor: self url , '20') size equals: 1.
	self assertEmpty: (cache store entriesFor: self url , '1')
]

{ #category : 'tests' }
HTTPCacheTest >> testStaleAnswerIsFetchedAgain [

	self store: 'one' with: { ('Cache-Control' -> 'max-age=60') }.
	clock advance: 60.
	self store: 'two' with: { ('Cache-Control' -> 'max-age=60') }.
	self assert: self read equals: 'two'.
	self assertAsked: 2.
	self assert: cache store entries size equals: 1
]

{ #category : 'tests' }
HTTPCacheTest >> testStaleIfError [

	| response |
	self store: 'one' with: { ('Cache-Control' -> 'max-age=60, stale-if-error=100') }.
	clock advance: 150.
	origin fail.
	response := self get.
	self assert: (self textOf: response) equals: 'one'.
	self assert: response event notes last rule name equals: #staleIfError.
	origin answer: 503 fields: #(  ) body: 'busy'.
	self assert: self read equals: 'one'.
	clock advance: 11.
	origin fail.
	self should: [ self get ] raise: ConnectionTimedOut
]

{ #category : 'tests' }
HTTPCacheTest >> testStaleOnlyWithTheDirective [
	"The age is equal to the lifetime: stale by 0 seconds is stale."

	| response |
	self store: 'one' with: { ('Cache-Control' -> 'max-age=60') }.
	clock advance: 60.
	origin answer: 200 fields: #(  ) body: 'two'.
	response := cache
		            execute: (HTTPCacheRequest method: 'GET' url: self url)
		            through: [ :request | origin send: request ]
		            inBackground: [ :request | self fail ].
	self assert: (self textOf: response) equals: 'two'
]

{ #category : 'tests' }
HTTPCacheTest >> testStaleWhileRevalidate [

	| done response |
	self store: 'one' with: { ('Cache-Control' -> 'max-age=60, stale-while-revalidate=100') }.
	clock advance: 100.
	done := Semaphore new.
	origin do: [ :request |
			HTTPCacheResponse
				status: 200
				fields: (HTTPCacheFields withAll: { ('Cache-Control' -> 'max-age=60') })
				body: ((HTTPCacheBytesBody on: 'two' asByteArray)
						 endAction: [ :isComplete | done signal ];
						 yourself) ].
	response := cache
		            execute: (HTTPCacheRequest method: 'GET' url: self url)
		            through: [ :request | self fail ]
		            inBackground: [ :request | origin send: request ].
	self assert: (self textOf: response) equals: 'one'.
	self assert: response rule: #staleWhileRevalidate.
	self deny: (done waitTimeoutSeconds: 5).
	self assert: self read equals: 'two'.
	self assertAsked: 2
]

{ #category : 'tests' }
HTTPCacheTest >> testStaleWhileRevalidateWithoutBackground [
	"Where nothing can be sent behind the answer, it is asked for before."

	self store: 'one' with: { ('Cache-Control' -> 'max-age=60, stale-while-revalidate=100') }.
	clock advance: 100.
	self store: 'two' with: { ('Cache-Control' -> 'max-age=60') }
]

{ #category : 'tests' }
HTTPCacheTest >> testStreamHTTP2FromStore [
	"A hit needs no HTTP/2 client."

	| response |
	self store: 'abcdef' with: {
			('Cache-Control' -> 'max-age=60').
			('Content-Type' -> 'text/plain') }.
	response := cache streamHTTP2: (ZnRequest get: self url) through: nil.
	self assert: response code equals: 200.
	self assert: response contentLength equals: 6.
	self assert: response contentType asString equals: 'text/plain'.
	self assert: (response entity stream next: 2) equals: 'ab' asByteArray.
	response entity close.
	self assert: self read equals: 'abcdef'
]

{ #category : 'tests' }
HTTPCacheTest >> testStreamHTTP2WithoutBody [

	| request response |
	self store: 'abc' with: {
			('Cache-Control' -> 'max-age=60').
			('ETag' -> '"one"') }.
	response := cache streamHTTP2: (ZnRequest head: self url) through: nil.
	self assert: response contentLength equals: 3.
	self deny: response hasEntity.
	request := ZnRequest get: self url.
	request headers at: 'If-None-Match' put: '"one"'.
	response := cache streamHTTP2: request through: nil.
	self assert: response code equals: 304.
	self deny: response hasEntity
]

{ #category : 'tests' }
HTTPCacheTest >> testSwitchOff [

	self store: 'one' with: { ('Cache-Control' -> 'max-age=60') }.
	cache switchOff.
	self store: 'two' with: { ('Cache-Control' -> 'max-age=60') }.
	cache switchOn.
	self assert: self read equals: 'one'
]

{ #category : 'tests' }
HTTPCacheTest >> testTooLargeIsNotKept [

	| response |
	cache store entryLimit: 100.
	origin answer: 200 fields: { ('Cache-Control' -> 'max-age=60') } body: (String new: 101 withAll: $a).
	response := self get.
	self assert: response contents size equals: 101.
	self assert: response verdict: #tooLarge.
	self assertEmpty: cache store entries
]

{ #category : 'tests' }
HTTPCacheTest >> testTwoProcessesSendOneRequest [

	| gate answers finished |
	gate := Semaphore new.
	finished := Semaphore new.
	answers := OrderedCollection new.
	origin do: [ :request |
			gate wait.
			HTTPCacheResponse
				status: 200
				fields: (HTTPCacheFields withAll: { ('Cache-Control' -> 'max-age=60') })
				body: (HTTPCacheBytesBody on: 'one' asByteArray) ].
	5 timesRepeat: [
			[
				answers add: self read.
				finished signal ] fork ].
	(Delay forMilliseconds: 50) wait.
	gate signal.
	5 timesRepeat: [ finished waitTimeoutSeconds: 5 ].
	self assert: answers asArray equals: #( 'one' 'one' 'one' 'one' 'one' ).
	self assertAsked: 1
]

{ #category : 'tests' }
HTTPCacheTest >> testUnsafeMethodInvalidates [

	self store: 'one' with: { ('Cache-Control' -> 'max-age=60') }.
	origin answer: 200 fields: #(  ) body: 'done'.
	(self ask: 'PUT' with: #(  )) contents.
	self store: 'two' with: { ('Cache-Control' -> 'max-age=60') }
]

{ #category : 'tests' }
HTTPCacheTest >> testUnsafeMethodInvalidatesLocationOfSameOriginOnly [

	| urls |
	urls := #( 'http://example.org/other' 'http://elsewhere.org/other' ).
	urls do: [ :each |
			origin answer: 200 fields: { ('Cache-Control' -> 'max-age=60') } body: 'one'.
			(self execute: (HTTPCacheRequest method: 'GET' url: each)) contents ].
	urls do: [ :each |
			origin answer: 201 fields: { ('Location' -> each) } body: nil.
			self ask: 'POST' with: #(  ) ].
	self assertEmpty: (cache store entriesFor: urls first).
	self assert: (cache store entriesFor: urls second) size equals: 1
]

{ #category : 'tests' }
HTTPCacheTest >> testVaryKeepsEachAnswer [

	origin
		answer: 200
		fields: {
				('Cache-Control' -> 'max-age=60').
				('Vary' -> 'Accept-Language') }
		body: 'hello'.
	origin
		answer: 200
		fields: {
				('Cache-Control' -> 'max-age=60').
				('Vary' -> 'Accept-Language') }
		body: 'bonjour'.
	2 timesRepeat: [
			self assert: (self readWith: { ('Accept-Language' -> 'en') }) equals: 'hello'.
			self assert: (self readWith: { ('Accept-Language' -> 'fr') }) equals: 'bonjour' ].
	self assertAsked: 2
]

{ #category : 'tests' }
HTTPCacheTest >> testVaryStarIsNotKept [

	| response |
	origin
		answer: 200
		fields: {
				('Cache-Control' -> 'max-age=60').
				('Vary' -> '*') }
		body: 'one'.
	response := self get.
	response contents.
	self assert: response verdict: #varyStar.
	self assertEmpty: cache store entries
]

{ #category : 'tests' }
HTTPCacheTest >> testWhatCannotBeGivenAgainLeavesFirst [

	cache sizeLimit: 80000.
	self store: (String new: 30000 withAll: $a) with: {
			('Cache-Control' -> 'max-age=60').
			('ETag' -> '"a"') }.
	clock advance: 10.
	origin answer: 200 fields: { ('Cache-Control' -> 'max-age=1') } body: (String new: 30000 withAll: $b).
	(self execute: (HTTPCacheRequest method: 'GET' url: self url , '2')) contents.
	clock advance: 10.
	origin answer: 200 fields: { ('Cache-Control' -> 'max-age=60') } body: (String new: 30000 withAll: $c).
	(self execute: (HTTPCacheRequest method: 'GET' url: self url , '3')) contents.
	self assertEmpty: (cache store entriesFor: self url , '2').
	self assert: (cache store entriesFor: self url) size equals: 1
]
