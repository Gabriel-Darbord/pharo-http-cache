"
I am a part of a content: its first and last byte, counted from 0, and the size of the whole, or nil when the server did not tell it.

	HTTPCacheRange fromContentRange: 'bytes 0-4/10'.
	HTTPCacheRange requestedBy: 'bytes=-3' of: 10 ""bytes 7-9/10""
"
Class {
	#name : 'HTTPCacheRange',
	#superclass : 'Object',
	#instVars : [
		'first',
		'last',
		'total'
	],
	#category : 'HTTPCache-Core-Rules',
	#package : 'HTTPCache-Core',
	#tag : 'Rules'
}

{ #category : 'instance creation' }
HTTPCacheRange class >> first: firstInteger last: lastInteger total: totalInteger [

	^ self new first: firstInteger last: lastInteger total: totalInteger
]

{ #category : 'parsing' }
HTTPCacheRange class >> fromContentRange: aString [
	"Answer the range of a 206, or nil when it is none that I can read."

	| parts bounds numbers |
	(aString asLowercase beginsWith: 'bytes ') ifFalse: [ ^ nil ].
	parts := (aString allButFirst: 6) trimBoth splitOn: $/.
	parts size = 2 ifFalse: [ ^ nil ].
	bounds := parts first splitOn: $-.
	bounds size = 2 ifFalse: [ ^ nil ].
	(bounds allSatisfy: [ :each | HTTPCacheDirectives isNumber: each ]) ifFalse: [ ^ nil ].
	(parts second = '*' or: [ HTTPCacheDirectives isNumber: parts second ]) ifFalse: [ ^ nil ].
	numbers := bounds collect: [ :each | each asInteger ].
	numbers first <= numbers second ifFalse: [ ^ nil ].
	(parts second ~= '*' and: [ parts second asInteger <= numbers second ]) ifTrue: [ ^ nil ].
	^ self first: numbers first last: numbers second total: (parts second = '*' ifFalse: [ parts second asInteger ])
]

{ #category : 'testing' }
HTTPCacheRange class >> isSingle: aString [
	"Is it one range of bytes, as the value of Range?"

	| bounds |
	(aString asLowercase beginsWith: 'bytes=') ifFalse: [ ^ false ].
	bounds := (aString allButFirst: 6) trimBoth splitOn: $-.
	bounds size = 2 ifFalse: [ ^ false ].
	(bounds allSatisfy: [ :each | each isEmpty or: [ HTTPCacheDirectives isNumber: each ] ]) ifFalse: [ ^ false ].
	bounds first isEmpty ifTrue: [ ^ bounds second isNotEmpty ].
	^ bounds second isEmpty or: [ bounds first asInteger <= bounds second asInteger ]
]

{ #category : 'parsing' }
HTTPCacheRange class >> requestedBy: aString of: totalInteger [
	"Answer the part of a content of this size that a Range asks for, or nil when it has no such part. The string is one range: see isSingle:."

	| bounds first last |
	bounds := (aString allButFirst: 6) trimBoth splitOn: $-.
	bounds first isEmpty
		ifTrue: [
				bounds second asInteger = 0 ifTrue: [ ^ nil ].
				first := totalInteger - bounds second asInteger max: 0.
				last := totalInteger - 1 ]
		ifFalse: [
				first := bounds first asInteger.
				last := bounds second isEmpty
					        ifTrue: [ totalInteger - 1 ]
					        ifFalse: [ bounds second asInteger min: totalInteger - 1 ] ].
	^ first <= last ifTrue: [ self first: first last: last total: totalInteger ]
]

{ #category : 'comparing' }
HTTPCacheRange >> = anObject [

	^ self class = anObject class and: [ self printString = anObject printString ]
]

{ #category : 'accessing' }
HTTPCacheRange >> first [

	^ first
]

{ #category : 'initialization' }
HTTPCacheRange >> first: firstInteger last: lastInteger total: totalInteger [

	first := firstInteger.
	last := lastInteger.
	total := totalInteger
]

{ #category : 'comparing' }
HTTPCacheRange >> hash [

	^ self printString hash
]

{ #category : 'testing' }
HTTPCacheRange >> includes: aRange [

	^ aRange first >= first and: [ aRange last <= last ]
]

{ #category : 'accessing' }
HTTPCacheRange >> last [

	^ last
]

{ #category : 'printing' }
HTTPCacheRange >> printOn: aStream [
	"As the value of Content-Range."

	aStream
		nextPutAll: 'bytes ';
		print: first;
		nextPut: $-;
		print: last;
		nextPut: $/;
		print: (total ifNil: [ #* ])
]

{ #category : 'accessing' }
HTTPCacheRange >> size [

	^ last - first + 1
]

{ #category : 'accessing' }
HTTPCacheRange >> total [

	^ total
]
