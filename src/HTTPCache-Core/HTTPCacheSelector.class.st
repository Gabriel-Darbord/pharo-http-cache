"
I am one field of a request that chose an answer, as Vary names it (RFC 9111 section 4.1). I keep the digest of its value and not the value, because it can be a secret.

	selector := HTTPCacheSelector fieldName: 'accept' request: aRequest salt: 'x'.
	selector matches: anotherRequest salt: 'x'
"
Class {
	#name : 'HTTPCacheSelector',
	#superclass : 'Object',
	#instVars : [
		'fieldName',
		'digest'
	],
	#category : 'HTTPCache-Core-Rules',
	#package : 'HTTPCache-Core',
	#tag : 'Rules'
}

{ #category : 'private' }
HTTPCacheSelector class >> digestOf: aName in: aRequest salt: aString [
	"An absent field is a value of its own: it matches only an absent field."

	| lines |
	lines := aRequest fields linesAt: aName.
	lines ifEmpty: [ ^ '-' ].
	^ (SHA256 hashMessage: ('{1}:{2}:{3}' format: {
				    aString.
				    aName.
				    (self normalize: lines of: aName) }) utf8Encoded) hex first: 32
]

{ #category : 'instance creation' }
HTTPCacheSelector class >> fieldName: aName digest: aString [

	^ self new fieldName: aName digest: aString
]

{ #category : 'instance creation' }
HTTPCacheSelector class >> fieldName: aName request: aRequest salt: aString [

	^ self fieldName: aName digest: (self digestOf: aName in: aRequest salt: aString)
]

{ #category : 'private' }
HTTPCacheSelector class >> normalize: lines of: aName [
	"RFC 9111 section 4.1 allows what cannot change the meaning: lines are joined, white space around the members of a list goes. For the fields whose members have no case, case goes too. Their order stays: a server can read a meaning in it."

	| text |
	text := ',' join: (lines flatCollect: [ :each | HTTPCacheFields splitList: each ]).
	^ (#( 'accept-language' 'accept-encoding' 'accept-charset' ) includes: aName asLowercase)
		  ifTrue: [ text asLowercase copyWithout: Character space ]
		  ifFalse: [ text ]
]

{ #category : 'accessing' }
HTTPCacheSelector >> digest [

	^ digest
]

{ #category : 'accessing' }
HTTPCacheSelector >> fieldName [

	^ fieldName
]

{ #category : 'initialization' }
HTTPCacheSelector >> fieldName: aString digest: aDigest [

	fieldName := aString.
	digest := aDigest
]

{ #category : 'testing' }
HTTPCacheSelector >> matches: aRequest salt: aString [

	^ digest = (self class digestOf: fieldName in: aRequest salt: aString)
]
