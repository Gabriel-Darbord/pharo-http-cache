"
I am the rules of RFC 9111, without a network and without a store. I answer three questions:

	policy verdictOn: aResponse to: aRequest. ""can it be kept?""
	policy decide: aRequest among: someEntries at: now. ""use, ask again, fetch or refuse?""
	policy staleReasonFor: anEntry to: aRequest at: now ""can it be given although the server fails?""

My subclasses differ where the RFC makes a difference between a cache for one user and a cache for many.

What the RFC leaves to a cache:

- heuristicFraction: the part of the time since Last-Modified that an answer is fresh when its server did not say: 1/10.
- heuristicLimit: the most that such a guess can be, in seconds: one day.
- staleWhenUnreachable: for how many seconds a stale answer is given when the server cannot be reached and no field speaks of it: 0.
"
Class {
	#name : 'HTTPCachePolicy',
	#superclass : 'Object',
	#instVars : [
		'heuristicFraction',
		'heuristicLimit',
		'staleWhenUnreachable'
	],
	#category : 'HTTPCache-Core-Rules',
	#package : 'HTTPCache-Core',
	#tag : 'Rules'
}

{ #category : 'private - deciding' }
HTTPCachePolicy >> canServe: aRequest from: anEntry [
	"A complete answer serves any request. A part serves only a request for what is inside of it."

	anEntry isPartial ifFalse: [ ^ true ].
	^ aRequest rangeText isNotNil and: [ (anEntry allowsRangeOf: aRequest) and: [ (anEntry partFor: aRequest) isNotNil ] ]
]

{ #category : 'storing' }
HTTPCachePolicy >> canStoreAnswerTo: aRequest as: anEntry [
	"An answer to POST can be kept for GET when it says that it is the content of its own address, and for how long (RFC 9110 section 9.3.3)."

	| location |
	aRequest isGet ifTrue: [ ^ true ].
	aRequest isPost ifFalse: [ ^ false ].
	location := anEntry fields at: 'Content-Location' ifAbsent: [ ^ false ].
	^ anEntry status = 200 and: [ (aRequest resolve: location) = aRequest url and: [ (self lifetimeOf: anEntry) isExplicit ] ]
]

{ #category : 'deciding' }
HTTPCachePolicy >> decide: aRequest among: someEntries at: now [
	"Answer what to do with a GET or HEAD. The entries are those that are stored for its address."

	^ self permit: (self decisionFor: aRequest among: someEntries at: now) for: aRequest
]

{ #category : 'private - deciding' }
HTTPCachePolicy >> decide: aRequest with: anEntry at: now [

	(anEntry directives includesUnqualified: 'no-cache') ifTrue: [
			^ self
				  renew: anEntry
				  forwardReason: 'stale'
				  rule: #responseNoCache
				  detail: '' ].
	(anEntry cameAfter: now) ifTrue: [
			^ self
				  renew: anEntry
				  forwardReason: 'stale'
				  rule: #clockWentBack
				  detail: '' ].
	^ (self objectionOf: aRequest to: anEntry at: now) ifNil: [
			  (self isFresh: anEntry at: now)
				  ifTrue: [ HTTPCacheUse rule: #fresh detail: (self describe: anEntry at: now) entry: anEntry ]
				  ifFalse: [ self decide: aRequest withStale: anEntry at: now ] ]
]

{ #category : 'private - deciding' }
HTTPCachePolicy >> decide: aRequest withStale: anEntry at: now [
	"A client that says max-age does not wish a stale answer, unless it says max-stale too (RFC 9111 section 5.2.1.1)."

	| staleness |
	(self prohibitionOfStale: anEntry) ifNotNil: [ :reason |
			^ self
				  renew: anEntry
				  forwardReason: 'stale'
				  rule: reason rule name
				  detail: (self describe: anEntry at: now) ].
	staleness := (self remainingLifetimeOf: anEntry at: now) negated.
	staleness <= (self maxStaleOf: aRequest) ifTrue: [
		^ HTTPCacheUse rule: #maxStale detail: (self describe: anEntry at: now) entry: anEntry ].
	(staleness <= (self staleWhileRevalidateOf: anEntry) and: [ (aRequest directives includes: 'max-age') not ]) ifTrue: [
		^ HTTPCacheUseAndRenew rule: #staleWhileRevalidate detail: (self describe: anEntry at: now) entry: anEntry ].
	^ self
		  renew: anEntry
		  forwardReason: 'stale'
		  rule: #stale
		  detail: (self describe: anEntry at: now)
]

{ #category : 'deciding' }
HTTPCachePolicy >> decideWithout: aString for: aRequest [
	"Answer what to do when the content of the stored answer is gone or broken."

	^ self
		  permit: (HTTPCacheFetch forwardReason: 'miss' reason: (HTTPCacheReason rule: #contentLost detail: aString) entry: nil)
		  for: aRequest
]

{ #category : 'private - deciding' }
HTTPCachePolicy >> decisionFor: aRequest among: someEntries at: now [

	| matching usable |
	(aRequest directives includes: 'no-store') ifTrue: [ ^ self fetch: 'request' rule: #requestNoStore entry: nil ].
	aRequest isConditionalForOrigin ifTrue: [ ^ self fetch: 'request' rule: #conditionForOrigin entry: nil ].
	someEntries ifEmpty: [ ^ self fetch: 'uri-miss' rule: #nothingStored entry: nil ].
	matching := someEntries select: [ :each | each matches: aRequest ].
	matching ifEmpty: [ ^ self fetch: 'vary-miss' rule: #varyMismatch entry: nil ].
	usable := matching select: [ :each | self canServe: aRequest from: each ].
	usable ifEmpty: [ ^ self fetch: 'partial' rule: #partOnly entry: nil ].
	^ self decide: aRequest with: (self mostSuitableOf: usable) at: now
]

{ #category : 'printing' }
HTTPCachePolicy >> describe: anEntry at: now [

	^ 'age {1}, lifetime {2}' format: {
			  (anEntry ageAt: now).
			  (self lifetimeOf: anEntry) }
]

{ #category : 'private - deciding' }
HTTPCachePolicy >> doesErrorAllow: staleness in: someDirectives [

	^ staleness <= (someDirectives secondsAt: 'stale-if-error' ifAbsent: [ ^ false ] ifInvalid: [ ^ false ])
]

{ #category : 'private - deciding' }
HTTPCachePolicy >> fetch: aString rule: aSymbol entry: anEntry [

	^ HTTPCacheFetch forwardReason: aString reason: (HTTPCacheReason rule: aSymbol) entry: anEntry
]

{ #category : 'freshness' }
HTTPCachePolicy >> guessedLifetimeOf: anEntry [

	| modified interval |
	((self isHeuristicallyCacheable: anEntry status) or: [ anEntry directives includes: 'public' ]) ifFalse: [
		^ HTTPCacheLifetime guessed: 0 detail: 'status ' , anEntry status printString ].
	modified := anEntry lastModifiedSeconds ifNil: [ ^ HTTPCacheLifetime guessed: 0 detail: 'no Last-Modified' ].
	interval := anEntry dateSeconds - modified max: 0.
	^ HTTPCacheLifetime
		  guessed: ((interval * heuristicFraction) floor min: heuristicLimit)
		  detail: ('changed {1} seconds before it was sent' format: { interval })
]

{ #category : 'accessing' }
HTTPCachePolicy >> heuristicFraction [

	^ heuristicFraction
]

{ #category : 'accessing' }
HTTPCachePolicy >> heuristicFraction: aNumber [

	heuristicFraction := aNumber
]

{ #category : 'accessing' }
HTTPCachePolicy >> heuristicLimit [

	^ heuristicLimit
]

{ #category : 'accessing' }
HTTPCachePolicy >> heuristicLimit: seconds [

	heuristicLimit := seconds
]

{ #category : 'initialization' }
HTTPCachePolicy >> initialize [

	super initialize.
	heuristicFraction := 1 / 10.
	heuristicLimit := 86400.
	staleWhenUnreachable := 0
]

{ #category : 'freshness' }
HTTPCachePolicy >> isFresh: anEntry at: now [

	^ (anEntry cameAfter: now) not and: [ (self remainingLifetimeOf: anEntry at: now) > 0 ]
]

{ #category : 'storing' }
HTTPCachePolicy >> isHeuristicallyCacheable: anInteger [
	"RFC 9110 section 15.1."

	^ #( 200 203 204 206 300 301 308 404 405 410 414 501 ) includes: anInteger
]

{ #category : 'testing' }
HTTPCachePolicy >> isShared [

	^ self subclassResponsibility
]

{ #category : 'storing' }
HTTPCachePolicy >> isUseful: anEntry [
	"Could it ever be given to anybody?"

	anEntry hasValidator ifTrue: [ ^ true ].
	^ (self lifetimeOf: anEntry) seconds + (self staleAllowanceOf: anEntry) > (anEntry ageAt: anEntry responseTime)
]

{ #category : 'freshness' }
HTTPCachePolicy >> lifetimeOf: anEntry [
	"RFC 9111 section 4.2.1: the first that is there counts."

	| maxAge |
	maxAge := anEntry directives secondsAt: 'max-age' ifAbsent: [ nil ].
	maxAge ifNotNil: [ ^ HTTPCacheLifetime explicit: maxAge rule: #maxAge ].
	(anEntry fields includes: 'Expires') ifTrue: [ ^ HTTPCacheLifetime explicit: (self secondsUntilExpiryOf: anEntry) rule: #expires ].
	^ self guessedLifetimeOf: anEntry
]

{ #category : 'private - deciding' }
HTTPCachePolicy >> maxStaleOf: aRequest [
	"Without a number, any staleness will do. Without the directive, none: -1."

	(aRequest directives includesBare: 'max-stale') ifTrue: [ ^ SmallInteger maxVal ].
	^ aRequest directives secondsAt: 'max-stale' ifAbsent: [ -1 ] ifInvalid: [ -1 ]
]

{ #category : 'private - deciding' }
HTTPCachePolicy >> mostSuitableOf: someEntries [
	"The most recent one, but one with Vary goes before one without (RFC 9111 section 4 and 4.1)."

	| varying |
	varying := someEntries select: [ :each | each hasVary ].
	^ (varying ifEmpty: [ someEntries ]) inject: nil into: [ :best :each |
			  (best isNil or: [ each isMoreRecentThan: best ])
				  ifTrue: [ each ]
				  ifFalse: [ best ] ]
]

{ #category : 'private - deciding' }
HTTPCachePolicy >> objectionOf: aRequest to: anEntry at: now [
	"Answer the decision to ask again that the fields of the request ask for, or nil."

	| maxAge minFresh forwardReason |
	forwardReason := (self isFresh: anEntry at: now)
		                 ifTrue: [ 'request' ]
		                 ifFalse: [ 'stale' ].
	aRequest wantsValidation ifTrue: [
			^ self
				  renew: anEntry
				  forwardReason: forwardReason
				  rule: #requestNoCache
				  detail: '' ].
	maxAge := aRequest directives secondsAt: 'max-age' ifAbsent: [ nil ] ifInvalid: [ nil ].
	(maxAge isNotNil and: [ (anEntry ageAt: now) > maxAge ]) ifTrue: [
			^ self
				  renew: anEntry
				  forwardReason: forwardReason
				  rule: #requestMaxAge
				  detail: ('age {1}, max-age {2}' format: {
							   (anEntry ageAt: now).
							   maxAge }) ].
	minFresh := aRequest directives secondsAt: 'min-fresh' ifAbsent: [ nil ] ifInvalid: [ nil ].
	(minFresh isNotNil and: [ (self remainingLifetimeOf: anEntry at: now) < minFresh ]) ifTrue: [
			^ self
				  renew: anEntry
				  forwardReason: forwardReason
				  rule: #requestMinFresh
				  detail: ('fresh for {1}, min-fresh {2}' format: {
							   (self remainingLifetimeOf: anEntry at: now).
							   minFresh }) ].
	^ nil
]

{ #category : 'storing' }
HTTPCachePolicy >> permissionFor: anEntry [
	"Answer what allows to keep it (RFC 9111 section 3), or nil."

	| lifetime |
	lifetime := self lifetimeOf: anEntry.
	lifetime isExplicit ifTrue: [ ^ HTTPCacheVerdict keep: #explicitFreshness detail: lifetime printString ].
	(anEntry directives includes: 'public') ifTrue: [ ^ HTTPCacheVerdict keep: #markedPublic ].
	(self isHeuristicallyCacheable: anEntry status) ifTrue: [
		^ HTTPCacheVerdict keep: #heuristicallyCacheable detail: lifetime printString ].
	^ nil
]

{ #category : 'private - deciding' }
HTTPCachePolicy >> permit: aDecision for: aRequest [

	^ (aDecision usesStore not and: [ aRequest directives includes: 'only-if-cached' ])
		  ifTrue: [ HTTPCacheRefuse rule: #onlyIfCached detail: aDecision reason description entry: nil ]
		  ifFalse: [ aDecision ]
]

{ #category : 'freshness' }
HTTPCachePolicy >> prohibitionOfStale: anEntry [
	"Answer the reason why it is never given when it is stale, or nil (RFC 9111 section 4.2.4)."

	(anEntry directives includesUnqualified: 'no-cache') ifTrue: [ ^ HTTPCacheReason rule: #responseNoCache ].
	(anEntry directives includes: 'must-revalidate') ifTrue: [ ^ HTTPCacheReason rule: #mustRevalidate ].
	^ nil
]

{ #category : 'storing' }
HTTPCachePolicy >> refusalByDirectivesOf: anEntry to: aRequest [

	| directives |
	directives := anEntry directives.
	(directives includes: 'must-understand')
		ifTrue: [
				(self understandsStatus: anEntry status) ifFalse: [
					^ HTTPCacheVerdict refuse: #statusNotStored detail: 'must-understand, status ' , anEntry status printString ] ]
		ifFalse: [ (directives includes: 'no-store') ifTrue: [ ^ HTTPCacheVerdict refuse: #responseNoStore ] ].
	^ nil
]

{ #category : 'storing' }
HTTPCachePolicy >> refusalOf: anEntry to: aRequest [
	"Answer the first thing that forbids to keep it, or nil."

	(aRequest directives includes: 'no-store') ifTrue: [ ^ HTTPCacheVerdict refuse: #requestNoStore ].
	(self canStoreAnswerTo: aRequest as: anEntry) ifFalse: [ ^ HTTPCacheVerdict refuse: #methodNotStored detail: aRequest method ].
	(#( 304 412 416 ) includes: anEntry status) ifTrue: [
		^ HTTPCacheVerdict refuse: #statusForItsRequest detail: 'status ' , anEntry status printString ].
	(self refusalByDirectivesOf: anEntry to: aRequest) ifNotNil: [ :verdict | ^ verdict ].
	((anEntry fields membersAt: 'Vary') includes: '*') ifTrue: [ ^ HTTPCacheVerdict refuse: #varyStar ].
	(anEntry status = 206 and: [ anEntry isPartial not ]) ifTrue: [ ^ HTTPCacheVerdict refuse: #rangeNotUnderstood ].
	(self isUseful: anEntry) ifFalse: [ ^ HTTPCacheVerdict refuse: #notUseful ].
	^ nil
]

{ #category : 'freshness' }
HTTPCachePolicy >> remainingLifetimeOf: anEntry at: now [
	"Negative when it is stale: this is ttl of RFC 9211."

	^ (self lifetimeOf: anEntry) seconds - (anEntry ageAt: now)
]

{ #category : 'private - deciding' }
HTTPCachePolicy >> renew: anEntry forwardReason: aString rule: aSymbol detail: aDetail [

	^ HTTPCacheFetch renewing: anEntry forwardReason: aString reason: (HTTPCacheReason rule: aSymbol detail: aDetail)
]

{ #category : 'freshness' }
HTTPCachePolicy >> secondsUntilExpiryOf: anEntry [
	"A date that cannot be read, and several dates, are a time in the past (RFC 9111 section 5.3 and 4.2.1)."

	| lines expiry |
	lines := anEntry fields linesAt: 'Expires'.
	lines size = 1 ifFalse: [ ^ 0 ].
	expiry := (HTTPCacheDate parse: lines first now: anEntry responseTime) ifNil: [ ^ 0 ].
	^ expiry - anEntry dateSeconds max: 0
]

{ #category : 'storing' }
HTTPCachePolicy >> selectingNamesOf: aResponse [
	"Answer the names of the request fields that chose this answer."

	^ (aResponse fields membersAt: 'Vary') collect: [ :each | each asLowercase ] as: Set
]

{ #category : 'storing' }
HTTPCachePolicy >> staleAllowanceOf: anEntry [

	^ staleWhenUnreachable max:
		  ((self staleWhileRevalidateOf: anEntry) max: (anEntry directives secondsAt: 'stale-if-error' ifAbsent: [ 0 ]))
]

{ #category : 'deciding' }
HTTPCachePolicy >> staleReasonFor: anEntry to: aRequest at: now [
	"The server failed. Answer the reason why the stored answer can be given all the same, or nil. The limits of the request stay, unless it says stale-if-error itself: a client that asked for validation gets the failure."

	| staleness |
	(self prohibitionOfStale: anEntry) ifNotNil: [ ^ nil ].
	(anEntry cameAfter: now) ifTrue: [ ^ nil ].
	staleness := (self remainingLifetimeOf: anEntry at: now) negated.
	(self doesErrorAllow: staleness in: aRequest directives) ifTrue: [
		^ HTTPCacheReason rule: #staleIfError detail: (self describe: anEntry at: now) ].
	(self objectionOf: aRequest to: anEntry at: now) ifNotNil: [ ^ nil ].
	(self doesErrorAllow: staleness in: anEntry directives) ifTrue: [
		^ HTTPCacheReason rule: #staleIfError detail: (self describe: anEntry at: now) ].
	^ staleness < staleWhenUnreachable ifTrue: [
		  HTTPCacheReason rule: #staleWhenUnreachable detail: (self describe: anEntry at: now) ]
]

{ #category : 'accessing' }
HTTPCachePolicy >> staleWhenUnreachable [

	^ staleWhenUnreachable
]

{ #category : 'accessing' }
HTTPCachePolicy >> staleWhenUnreachable: seconds [

	staleWhenUnreachable := seconds
]

{ #category : 'freshness' }
HTTPCachePolicy >> staleWhileRevalidateOf: anEntry [
	"Without the directive, none: -1. An answer whose lifetime is just over is stale by 0."

	^ anEntry directives secondsAt: 'stale-while-revalidate' ifAbsent: [ -1 ]
]

{ #category : 'storing' }
HTTPCachePolicy >> storableFieldsOf: aResponse [
	"RFC 9111 section 3.1: without what speaks of the connection, and without the fields that no-cache or private name."

	| kept |
	kept := aResponse fields withoutHopByHop.
	kept removeAll: (self unstorableNamesIn: aResponse directives).
	^ kept
]

{ #category : 'initialization' }
HTTPCachePolicy >> takeSettingsOf: aPolicy [
	"What the program chose stays when the kind of cache changes."

	heuristicFraction := aPolicy heuristicFraction.
	heuristicLimit := aPolicy heuristicLimit.
	staleWhenUnreachable := aPolicy staleWhenUnreachable
]

{ #category : 'storing' }
HTTPCachePolicy >> understandsStatus: anInteger [

	^ (self isHeuristicallyCacheable: anInteger) or: [ #( 302 303 307 ) includes: anInteger ]
]

{ #category : 'storing' }
HTTPCachePolicy >> unstorableNamesIn: someDirectives [

	^ someDirectives fieldNamesAt: 'no-cache'
]

{ #category : 'storing' }
HTTPCachePolicy >> unusableAfter: anEntry [
	"Answer the time after which it can never be given, or nil when it can always be validated."

	anEntry hasValidator ifTrue: [ ^ nil ].
	^ anEntry responseTime - (anEntry ageAt: anEntry responseTime) + (self lifetimeOf: anEntry) seconds
	  + (self staleAllowanceOf: anEntry)
]

{ #category : 'storing' }
HTTPCachePolicy >> verdictOn: anEntry to: aRequest [
	"Can this answer to this request be kept? The entry is what would be kept."

	^ (self refusalOf: anEntry to: aRequest) ifNil: [
			  (self permissionFor: anEntry) ifNil: [
				  HTTPCacheVerdict refuse: #statusNotCacheable detail: 'status ' , anEntry status printString ] ]
]
