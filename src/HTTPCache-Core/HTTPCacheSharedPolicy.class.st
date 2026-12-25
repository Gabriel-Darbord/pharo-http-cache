"
I am the rules for a cache that many users share, such as a proxy. An answer for one user is never kept: not when it is marked private, and not when its request had Authorization, unless its server allows it (RFC 9111 section 3.5).

I also do not keep an answer with Set-Cookie whose server did not say how long it is fresh. The RFC does not ask for that, but such a cookie is mostly for one user.
"
Class {
	#name : 'HTTPCacheSharedPolicy',
	#superclass : 'HTTPCachePolicy',
	#category : 'HTTPCache-Core-Rules',
	#package : 'HTTPCache-Core',
	#tag : 'Rules'
}

{ #category : 'storing' }
HTTPCacheSharedPolicy >> allowsAuthorization: someDirectives [
	"RFC 9111 section 3.5."

	^ #( 'public' 's-maxage' 'must-revalidate' ) anySatisfy: [ :each | someDirectives includes: each ]
]

{ #category : 'testing' }
HTTPCacheSharedPolicy >> isShared [

	^ true
]

{ #category : 'freshness' }
HTTPCacheSharedPolicy >> lifetimeOf: anEntry [

	^ (anEntry directives secondsAt: 's-maxage' ifAbsent: [ nil ])
		  ifNil: [ super lifetimeOf: anEntry ]
		  ifNotNil: [ :seconds | HTTPCacheLifetime explicit: seconds rule: #sharedMaxAge ]
]

{ #category : 'freshness' }
HTTPCacheSharedPolicy >> prohibitionOfStale: anEntry [

	^ (super prohibitionOfStale: anEntry) ifNil: [
			  (anEntry directives includes: 'proxy-revalidate')
				  ifTrue: [ HTTPCacheReason rule: #proxyRevalidate ]
				  ifFalse: [ (anEntry directives includes: 's-maxage') ifTrue: [ HTTPCacheReason rule: #sharedMaxAgeRevalidate ] ] ]
]

{ #category : 'storing' }
HTTPCacheSharedPolicy >> refusalByDirectivesOf: anEntry to: aRequest [

	(super refusalByDirectivesOf: anEntry to: aRequest) ifNotNil: [ :verdict | ^ verdict ].
	(anEntry directives includesUnqualified: 'private') ifTrue: [ ^ HTTPCacheVerdict refuse: #privateInShared ].
	((aRequest fields includes: 'Authorization') and: [ (self allowsAuthorization: anEntry directives) not ]) ifTrue: [
		^ HTTPCacheVerdict refuse: #authorizationInShared ].
	((anEntry fields includes: 'Set-Cookie') and: [ (self lifetimeOf: anEntry) isExplicit not ]) ifTrue: [
		^ HTTPCacheVerdict refuse: #cookieInShared ].
	^ nil
]

{ #category : 'storing' }
HTTPCacheSharedPolicy >> unstorableNamesIn: someDirectives [

	^ (super unstorableNamesIn: someDirectives) , (someDirectives fieldNamesAt: 'private')
]
