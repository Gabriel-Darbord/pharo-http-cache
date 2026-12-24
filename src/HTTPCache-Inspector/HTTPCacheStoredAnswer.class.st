"
I am one stored answer as a person sees it in the inspector: is it fresh or old, by how much, and by which rule.

	HTTPCacheStoredAnswer allIn: aCache

What I say is true for the moment when I am asked: an answer grows old while one looks at it.
"
Class {
	#name : 'HTTPCacheStoredAnswer',
	#superclass : 'Object',
	#instVars : [
		'entry',
		'cache'
	],
	#category : 'HTTPCache-Inspector',
	#package : 'HTTPCache-Inspector'
}

{ #category : 'instance creation' }
HTTPCacheStoredAnswer class >> allIn: aCache [
	"The fresh ones first, and in each half the ones that end first."

	^ (aCache store entries collect: [ :each | self on: each in: aCache ] as: Array) sorted: [ :a :b |
			  a isFresh = b isFresh
				  ifTrue: [ a secondsLeft <= b secondsLeft ]
				  ifFalse: [ a isFresh ] ]
]

{ #category : 'instance creation' }
HTTPCacheStoredAnswer class >> on: anEntry in: aCache [

	^ self new on: anEntry in: aCache
]

{ #category : 'accessing' }
HTTPCacheStoredAnswer >> entry [

	^ entry
]

{ #category : 'accessing' }
HTTPCacheStoredAnswer >> explanation [

	| lifetime |
	lifetime := cache policy lifetimeOf: entry.
	^ String streamContents: [ :stream |
			  stream
				  nextPutAll: self stateName;
				  nextPutAll: ': age ';
				  print: (entry ageAt: cache now);
				  nextPutAll: ', lifetime ';
				  print: lifetime seconds;
				  nextPutAll: ' seconds, by ';
				  nextPutAll: lifetime reason description;
				  cr;
				  nextPutAll: (entry hasValidator
						   ifTrue: [ 'The server can be asked if it has changed.' ]
						   ifFalse: [ 'The server gave nothing to ask with if it has changed.' ]);
				  cr.
			  entry selectors ifNotEmpty: [ :selectors |
					  stream
						  nextPutAll: 'For requests with the same ';
						  nextPutAll: (', ' join: (selectors collect: [ :each | each fieldName ]));
						  cr ].
			  stream
				  cr;
				  nextPutAll: 'HTTP ';
				  print: entry status;
				  space;
				  nextPutAll: (entry reason ifNil: [ '' ]);
				  cr;
				  print: entry fields ]
]

{ #category : 'inspector' }
HTTPCacheStoredAnswer >> inspectionExplanation: aBuilder [

	<inspectorPresentationOrder: 0 title: 'Answer'>
	^ aBuilder newText
		  text: self explanation;
		  beNotEditable;
		  yourself
]

{ #category : 'testing' }
HTTPCacheStoredAnswer >> isFresh [

	^ cache policy isFresh: entry at: cache now
]

{ #category : 'initialization' }
HTTPCacheStoredAnswer >> on: anEntry in: aCache [

	entry := anEntry.
	cache := aCache
]

{ #category : 'printing' }
HTTPCacheStoredAnswer >> printOn: aStream [

	aStream
		nextPutAll: self stateName;
		space;
		print: entry
]

{ #category : 'accessing' }
HTTPCacheStoredAnswer >> secondsLeft [
	"Below zero, since when it is old."

	^ cache policy remainingLifetimeOf: entry at: cache now
]

{ #category : 'accessing' }
HTTPCacheStoredAnswer >> stateName [

	^ self isFresh
		  ifTrue: [ 'fresh' ]
		  ifFalse: [ 'old' ]
]
