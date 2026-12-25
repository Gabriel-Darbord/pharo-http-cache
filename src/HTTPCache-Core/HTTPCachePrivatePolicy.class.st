"
I am the rules for the cache of one user, such as the cache of a client. I keep what is marked private, and do not read s-maxage and proxy-revalidate, which speak to shared caches.

A program can speak to one server with several accounts. So I give an answer to a request with Authorization only to a request with the same Authorization, unless the answer says public. The RFC does not ask for that.
"
Class {
	#name : 'HTTPCachePrivatePolicy',
	#superclass : 'HTTPCachePolicy',
	#category : 'HTTPCache-Core-Rules',
	#package : 'HTTPCache-Core',
	#tag : 'Rules'
}

{ #category : 'testing' }
HTTPCachePrivatePolicy >> isShared [

	^ false
]

{ #category : 'storing' }
HTTPCachePrivatePolicy >> permissionFor: anEntry [

	^ (super permissionFor: anEntry) ifNil: [
		  (anEntry directives includes: 'private') ifTrue: [ HTTPCacheVerdict keep: #markedPrivate ] ]
]

{ #category : 'storing' }
HTTPCachePrivatePolicy >> selectingNamesOf: aResponse [
	"An answer belongs to the account that asked for it, unless it is public."

	| names |
	names := super selectingNamesOf: aResponse.
	(aResponse directives includes: 'public') ifFalse: [ names add: 'authorization' ].
	^ names
]
