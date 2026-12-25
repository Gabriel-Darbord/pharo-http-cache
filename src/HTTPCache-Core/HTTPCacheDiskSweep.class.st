"
I go once through the whole folder of an HTTPCacheDiskStore. I count it, remove what killed images left, and when it is over the limit I remove entries until a tenth is free: first those that can never be given again, then those that were not used for the longest time.

	(HTTPCacheDiskSweep on: aStore) run

I answer how many blocks are taken. I read names only, no file.

I look at the directory t before the others: a file that a writer moves out of it at the same time is counted twice, but never missed.
"
Class {
	#name : 'HTTPCacheDiskSweep',
	#superclass : 'Object',
	#instVars : [
		'total',
		'records',
		'store'
	],
	#category : 'HTTPCache-Core-Stores',
	#package : 'HTTPCache-Core',
	#tag : 'Stores'
}

{ #category : 'instance creation' }
HTTPCacheDiskSweep class >> on: aStore [

	^ self new
		  on: aStore;
		  yourself
]

{ #category : 'private' }
HTTPCacheDiskSweep >> blocksOf: someNames [

	^ someNames inject: 0 into: [ :sum :each | sum + each blocks ]
]

{ #category : 'private' }
HTTPCacheDiskSweep >> gracePeriod [
	"Answer for how many seconds a file can wait for the ones that belong to it."

	^ 300
]

{ #category : 'private' }
HTTPCacheDiskSweep >> isLeft: seconds [
	"Is this time so long ago that the image that wrote the file was stopped? A time to come is one from before the clock was set back."

	^ (store now - seconds) abs > self gracePeriod
]

{ #category : 'private' }
HTTPCacheDiskSweep >> makeRoom [

	total <= store blockLimit ifTrue: [ ^ self ].
	(records sorted: [ :names | self rankOf: names ] ascending) do: [ :each |
			total <= (store blockLimit * 9 // 10) ifTrue: [ ^ self ].
			self remove: each ]
]

{ #category : 'private' }
HTTPCacheDiskSweep >> numberIn: someStrings fromLast: anInteger [

	| index |
	index := someStrings size - anInteger.
	^ index < 1
		  ifTrue: [ 0 ]
		  ifFalse: [ (someStrings at: index) asInteger ifNil: [ 0 ] ]
]

{ #category : 'initialization' }
HTTPCacheDiskSweep >> on: aStore [

	store := aStore.
	total := 0.
	records := OrderedCollection new
]

{ #category : 'private' }
HTTPCacheDiskSweep >> rankOf: someNames [
	"What can never be given again goes first, then what was not used for the longest time. A ticket tells more than the seconds of a time."

	| head |
	head := someNames detect: [ :each | each isHead ].
	(head unusableAfter isNotNil and: [ head unusableAfter < store now ]) ifTrue: [ ^ -1 ].
	^ someNames inject: head ticket into: [ :latest :each | latest max: each time * 1000000 ]
]

{ #category : 'private' }
HTTPCacheDiskSweep >> remove: someNames [
	"The heads go first: what has no head is no entry."

	(someNames sorted: [ :a :b | a isHead or: [ b isHead not ] ])
		select: [ :each | store folder isGone: each path ]
		thenDo: [ :each | total := total - each blocks ]
]

{ #category : 'running' }
HTTPCacheDiskSweep >> run [

	self sweepTemporary.
	store directoriesDo: [ :each | self sweepDirectory: each ].
	self makeRoom.
	^ total
]

{ #category : 'private' }
HTTPCacheDiskSweep >> sweepDirectory: aDirectoryName [

	| names |
	names := (store folder namesIn: aDirectoryName)
		         collect: [ :each | HTTPCacheDiskName from: each ]
		         thenReject: [ :each | each isNil ].
	(names groupedBy: [ :each | each key ]) valuesDo: [ :each | self sweepKey: each ]
]

{ #category : 'private' }
HTTPCacheDiskSweep >> sweepEntry: someNames invalidated: aTicket [
	"The names have the same id. While an entry is renewed it has two heads for a moment. Files without a head are of an entry that is written or removed right now, or of a killed image."

	| heads replaced |
	total := total + (self blocksOf: someNames).
	heads := (someNames select: [ :each | each isHead ]) sorted: [ :a :b | a time <= b time ].
	heads ifEmpty: [
			(someNames allSatisfy: [ :each | self isLeft: each time ]) ifTrue: [ self remove: someNames ].
			^ self ].
	heads first ticket <= aTicket ifTrue: [ ^ self remove: someNames ].
	replaced := heads allButLast select: [ :each | self isLeft: each time ].
	self remove: replaced.
	records add: (someNames copyWithoutAll: replaced)
]

{ #category : 'private' }
HTTPCacheDiskSweep >> sweepKey: someNames [
	"What was asked for before its address was invalidated goes, and then the mark too, when nothing can come from before it any more."

	| marks invalidated |
	marks := someNames select: [ :each | each isMark ].
	invalidated := marks inject: 0 into: [ :latest :each | latest max: each ticket ].
	((someNames reject: [ :each | each isMark ]) groupedBy: [ :each | each id ]) valuesDo: [ :names |
		self sweepEntry: names invalidated: invalidated ].
	marks
		select: [ :each | each ticket < invalidated or: [ (store now - each time) abs > (store ticketLifetime * 2) ] ]
		thenDo: [ :each | store folder delete: each path ]
]

{ #category : 'private' }
HTTPCacheDiskSweep >> sweepTemporary [
	"The names of one writer start with its token and end with a time and a letter. Those of a reservation have the blocks before the time."

	| writers |
	writers := ((store folder namesIn: 't') collect: [ :each | each splitOn: $. ]) groupedBy: [ :parts | parts first ].
	writers valuesDo: [ :names |
			| newest |
			newest := names inject: 0 into: [ :latest :parts | latest max: (self numberIn: parts fromLast: 1) ].
			names do: [ :parts |
					(self isLeft: newest)
						ifTrue: [ store folder delete: 't/' , ('.' join: parts) ]
						ifFalse: [ parts last = 'r' ifTrue: [ total := total + (self numberIn: parts fromLast: 2) ] ] ] ]
]
