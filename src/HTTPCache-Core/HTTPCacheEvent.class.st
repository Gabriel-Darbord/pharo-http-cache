"
I am what a cache did with one request, and why, with the rules of the RFC.

	response event explanation.
	cache log last explanation

My cacheStatus is the same for programs: the field Cache-Status of RFC 9211.
"
Class {
	#name : 'HTTPCacheEvent',
	#superclass : 'Object',
	#instVars : [
		'cacheName',
		'time',
		'method',
		'url',
		'decision',
		'notes',
		'verdict',
		'status',
		'forwardStatus',
		'isCollapsed',
		'remainingLifetime',
		'failure'
	],
	#category : 'HTTPCache-Core-Engine',
	#package : 'HTTPCache-Core',
	#tag : 'Engine'
}

{ #category : 'initialization' }
HTTPCacheEvent >> cacheName: aString time: seconds request: aRequest [

	cacheName := aString.
	time := seconds.
	method := aRequest method.
	url := aRequest url
]

{ #category : 'converting' }
HTTPCacheEvent >> cacheStatus [
	"Answer the member that this cache adds to Cache-Status (RFC 9211)."

	^ String streamContents: [ :stream |
			  stream nextPutAll: cacheName.
			  decision writeCacheStatusOn: stream.
			  (self isHit not and: [ forwardStatus isNotNil and: [ forwardStatus ~= status ] ]) ifTrue: [
					  stream
						  nextPutAll: '; fwd-status=';
						  print: forwardStatus ].
			  remainingLifetime ifNotNil: [
					  stream
						  nextPutAll: '; ttl=';
						  print: remainingLifetime ].
			  (verdict isNotNil and: [ verdict isStorable ]) ifTrue: [ stream nextPutAll: '; stored' ].
			  isCollapsed ifNotNil: [
					  stream nextPutAll: (isCollapsed
							   ifTrue: [ '; collapsed' ]
							   ifFalse: [ '; collapsed=?0' ]) ].
			  stream
				  nextPutAll: '; detail=';
				  nextPutAll: (notes ifEmpty: [ decision reason ] ifNotEmpty: [ notes last ]) rule name ]
]

{ #category : 'accessing' }
HTTPCacheEvent >> decision [

	^ decision
]

{ #category : 'accessing' }
HTTPCacheEvent >> decision: aDecision [

	decision := aDecision
]

{ #category : 'converting' }
HTTPCacheEvent >> explanation [
	"Answer what was done and the sentences that ask for it."

	^ String streamContents: [ :stream |
			  stream
				  nextPutAll: method;
				  space;
				  nextPutAll: url;
				  nextPutAll: ' -> ';
				  nextPutAll: (status ifNil: [ 'no answer' ] ifNotNil: [ status printString ]);
				  cr.
			  self write: decision verb reason: decision reason on: stream.
			  forwardStatus ifNotNil: [
					  stream
						  nextPutAll: 'the server answered ';
						  print: forwardStatus;
						  cr ].
			  failure ifNotNil: [
					  stream
						  nextPutAll: 'it failed: ';
						  nextPutAll: failure;
						  cr ].
			  notes do: [ :each | self write: 'then' reason: each on: stream ].
			  verdict ifNotNil: [
					  self
						  write: (verdict isStorable
								   ifTrue: [ 'keep' ]
								   ifFalse: [ 'do not keep' ])
						  reason: verdict reason
						  on: stream ] ]
]

{ #category : 'accessing' }
HTTPCacheEvent >> failure [
	"Answer the text of the error that ended a request behind an answer, or nil."

	^ failure
]

{ #category : 'accessing' }
HTTPCacheEvent >> failure: aString [

	failure := aString
]

{ #category : 'accessing' }
HTTPCacheEvent >> forwardStatus [
	"Answer the status that the server gave, or nil when it was not asked or did not answer."

	^ forwardStatus
]

{ #category : 'accessing' }
HTTPCacheEvent >> forwardStatus: anInteger [

	forwardStatus := anInteger
]

{ #category : 'initialization' }
HTTPCacheEvent >> initialize [

	super initialize.
	notes := OrderedCollection new
]

{ #category : 'accessing' }
HTTPCacheEvent >> isCollapsed [
	"Answer true when the answer to another request did for this one, false when it was waited for in vain, nil when there was no other request."

	^ isCollapsed
]

{ #category : 'accessing' }
HTTPCacheEvent >> isCollapsed: aBoolean [

	isCollapsed := aBoolean
]

{ #category : 'testing' }
HTTPCacheEvent >> isHit [
	"Was the answer given without asking the server?"

	^ decision usesStore
]

{ #category : 'accessing' }
HTTPCacheEvent >> method [

	^ method
]

{ #category : 'accessing' }
HTTPCacheEvent >> note: aReason [

	notes add: aReason
]

{ #category : 'accessing' }
HTTPCacheEvent >> notes [
	"Answer the other reasons, in the order they came."

	^ notes
]

{ #category : 'printing' }
HTTPCacheEvent >> printOn: aStream [

	aStream
		nextPutAll: method;
		space;
		nextPutAll: url;
		nextPutAll: ': ';
		print: decision
]

{ #category : 'accessing' }
HTTPCacheEvent >> remainingLifetime [

	^ remainingLifetime
]

{ #category : 'accessing' }
HTTPCacheEvent >> remainingLifetime: seconds [

	remainingLifetime := seconds
]

{ #category : 'accessing' }
HTTPCacheEvent >> status [
	"Answer the status that the client got."

	^ status
]

{ #category : 'accessing' }
HTTPCacheEvent >> status: anInteger [

	status := anInteger
]

{ #category : 'accessing' }
HTTPCacheEvent >> time [

	^ time
]

{ #category : 'accessing' }
HTTPCacheEvent >> url [

	^ url
]

{ #category : 'accessing' }
HTTPCacheEvent >> verdict [
	"Answer if the answer of the server was kept and why, or nil when there was nothing to keep."

	^ verdict
]

{ #category : 'accessing' }
HTTPCacheEvent >> verdict: aVerdict [

	verdict := aVerdict
]

{ #category : 'private' }
HTTPCacheEvent >> write: aString reason: aReason on: aStream [

	aStream
		nextPutAll: aString;
		nextPutAll: ': ';
		nextPutAll: aReason description;
		cr;
		tab;
		nextPut: $";
		nextPutAll: aReason rule sentence;
		nextPut: $";
		cr
]
