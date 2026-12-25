"
I am the header section of a message: names and values, in the order they came. Names are compared without regard to case, and a name can come more than once.

	fields := HTTPCacheFields new.
	fields add: 'Vary' value: 'Accept'; add: 'vary' value: 'Accept-Language'.
	fields linesAt: 'Vary'. ""#('Accept' 'Accept-Language')""
	fields at: 'Vary' ifAbsent: [ '' ]. ""'Accept, Accept-Language'""
	fields membersAt: 'Vary' ""#('Accept' 'Accept-Language')""
"
Class {
	#name : 'HTTPCacheFields',
	#superclass : 'Object',
	#instVars : [
		'lines'
	],
	#category : 'HTTPCache-Core-Messages',
	#package : 'HTTPCache-Core',
	#tag : 'Messages'
}

{ #category : 'parsing' }
HTTPCacheFields class >> endOfQuotedFrom: start in: aString [
	"Answer where the quoted string that begins at start ends. When no quote ends it, or when something else than the end of the member comes behind it, answer start."

	| index next |
	index := start + 1.
	[ index <= aString size and: [ (aString at: index) ~= $" ] ] whileTrue: [
			index := index + ((aString at: index) = $\
				          ifTrue: [ 2 ]
				          ifFalse: [ 1 ]) ].
	index > aString size ifTrue: [ ^ start ].
	next := index + 1.
	[ next <= aString size and: [ (aString at: next) isSeparator ] ] whileTrue: [ next := next + 1 ].
	^ (next > aString size or: [ (aString at: next) = $, ])
		  ifTrue: [ index ]
		  ifFalse: [ start ]
]

{ #category : 'constants' }
HTTPCacheFields class >> hopByHopNames [

	^ #( 'Connection' 'Keep-Alive' 'Proxy-Connection' 'Proxy-Authenticate' 'Proxy-Authentication-Info' 'Proxy-Authorization'
	     'TE' 'Trailer' 'Transfer-Encoding' 'Upgrade' )
]

{ #category : 'parsing' }
HTTPCacheFields class >> splitList: aString [
	"Answer the members of a list, where a comma inside of a quoted string does not separate. A quote that does not close a member properly is a character like others: it must not hide a no-store or a private that comes after it."

	| members start index |
	members := OrderedCollection new.
	start := index := 1.
	[ index <= aString size ] whileTrue: [
			| each |
			each := aString at: index.
			each = $" ifTrue: [ index := self endOfQuotedFrom: index in: aString ].
			each = $, ifTrue: [
					members add: (aString copyFrom: start to: index - 1).
					start := index + 1 ].
			index := index + 1 ].
	members add: (aString copyFrom: start to: aString size).
	^ members collect: [ :each | each trimBoth ] thenReject: [ :each | each isEmpty ]
]

{ #category : 'instance creation' }
HTTPCacheFields class >> withAll: someAssociations [

	| fields |
	fields := self new.
	someAssociations do: [ :each | fields add: each key value: each value ].
	^ fields
]

{ #category : 'comparing' }
HTTPCacheFields >> = anObject [

	^ self class = anObject class and: [ self printString = anObject printString ]
]

{ #category : 'adding' }
HTTPCacheFields >> add: aName value: aValue [
	"RFC 9110 section 5.5: a CR, LF or null in a value is dangerous, because another program can read it as the end of the line. Each becomes a space."

	lines add: aName -> ((aValue anySatisfy: [ :each | self isForbidden: each ])
			 ifTrue: [
					 aValue collect: [ :each |
							 (self isForbidden: each)
								 ifTrue: [ Character space ]
								 ifFalse: [ each ] ] ]
			 ifFalse: [ aValue ])
]

{ #category : 'accessing' }
HTTPCacheFields >> at: aName ifAbsent: aBlock [
	"Answer the value of a field. Several lines are one list, as RFC 9110 section 5.3 says."

	| values |
	values := self linesAt: aName.
	values ifEmpty: [ ^ aBlock value ].
	^ values size = 1
		  ifTrue: [ values first ]
		  ifFalse: [ ', ' join: values ]
]

{ #category : 'accessing' }
HTTPCacheFields >> at: aName put: aValue [
	"Set the only line of a field, in the place of all its lines."

	self remove: aName.
	self add: aName value: aValue
]

{ #category : 'comparing' }
HTTPCacheFields >> hash [

	^ self printString hash
]

{ #category : 'testing' }
HTTPCacheFields >> includes: aName [

	^ lines anySatisfy: [ :each | each key sameAs: aName ]
]

{ #category : 'testing' }
HTTPCacheFields >> includesMember: aToken at: aName [

	^ (self membersAt: aName) anySatisfy: [ :each | each sameAs: aToken ]
]

{ #category : 'initialization' }
HTTPCacheFields >> initialize [

	super initialize.
	lines := OrderedCollection new
]

{ #category : 'private' }
HTTPCacheFields >> isForbidden: aCharacter [

	^ #( 0 10 13 ) includes: aCharacter asInteger
]

{ #category : 'accessing' }
HTTPCacheFields >> linesAt: aName [
	"Answer the value of each line of a field, in the order they came."

	^ lines asArray select: [ :each | each key sameAs: aName ] thenCollect: [ :each | each value ]
]

{ #category : 'accessing' }
HTTPCacheFields >> membersAt: aName [
	"Answer the members of a field that is a list, without the empty ones."

	^ (self linesAt: aName) flatCollect: [ :each | self class splitList: each ]
]

{ #category : 'accessing' }
HTTPCacheFields >> names [

	^ lines collect: [ :each | each key asLowercase ] as: Set
]

{ #category : 'enumerating' }
HTTPCacheFields >> namesAndValuesDo: aBlock [

	lines do: [ :each | aBlock value: each key value: each value ]
]

{ #category : 'copying' }
HTTPCacheFields >> postCopy [

	super postCopy.
	lines := lines copy
]

{ #category : 'printing' }
HTTPCacheFields >> printOn: aStream [

	self namesAndValuesDo: [ :name :value |
			aStream
				nextPutAll: name;
				nextPutAll: ': ';
				nextPutAll: value;
				cr ]
]

{ #category : 'removing' }
HTTPCacheFields >> remove: aName [

	lines removeAllSuchThat: [ :each | each key sameAs: aName ]
]

{ #category : 'removing' }
HTTPCacheFields >> removeAll: someNames [

	someNames do: [ :each | self remove: each ]
]

{ #category : 'accessing' }
HTTPCacheFields >> size [
	"Answer how many characters I need on the wire."

	^ lines inject: 0 into: [ :sum :each | sum + each key size + each value size + 4 ]
]

{ #category : 'accessing' }
HTTPCacheFields >> spellingOf: aName [
	"Answer the name as it came."

	^ (lines detect: [ :each | each key sameAs: aName ]) key
]

{ #category : 'copying' }
HTTPCacheFields >> withoutHopByHop [
	"Answer a copy without the fields that speak of one connection only (RFC 9110 section 7.6.1), nor those of a proxy (RFC 9111 section 3.1)."

	| kept |
	kept := self copy.
	kept
		removeAll: (self membersAt: 'Connection');
		removeAll: self class hopByHopNames.
	^ kept
]
