"
I keep entries in the memory of the image, for one image and until it stops.

	HTTPCacheMemoryStore new sizeLimit: 32 * 1024 * 1024; yourself

A content is held whole. For large ones, take the store on disk.
"
Class {
	#name : 'HTTPCacheMemoryStore',
	#superclass : 'HTTPCacheStore',
	#instVars : [
		'entries',
		'usedSize',
		'sequence',
		'invalidations',
		'oldestTicket',
		'mutex'
	],
	#category : 'HTTPCache-Core-Stores',
	#package : 'HTTPCache-Core',
	#tag : 'Stores'
}

{ #category : 'writing' }
HTTPCacheMemoryStore >> add: aWriter [
	"The writer commits."

	mutex critical: [
			(self isOutdated: aWriter ticket for: aWriter entry url) ifFalse: [
					(self entriesFor: aWriter entry url) select: [ :each | aWriter supersedes: each ] thenDo: [ :each | self remove: each ].
					self insert: aWriter entry.
					self makeRoom ] ]
]

{ #category : 'accessing' }
HTTPCacheMemoryStore >> entriesDo: aBlock [

	(mutex critical: [ entries values flatCollect: [ :each | each asArray ] ]) do: aBlock
]

{ #category : 'accessing' }
HTTPCacheMemoryStore >> entriesFor: aUrl [

	^ mutex critical: [ (entries at: aUrl ifAbsent: [ #(  ) ]) asArray ]
]

{ #category : 'private' }
HTTPCacheMemoryStore >> evictionRankOf: anEntry [
	"What can never be given again goes first, then what was not used for the longest time."

	^ (anEntry isUnusableAt: self now)
		  ifTrue: [ -1 ]
		  ifFalse: [ anEntry lastUsed ]
]

{ #category : 'initialization' }
HTTPCacheMemoryStore >> initialize [

	super initialize.
	sizeLimit := 32 * 1024 * 1024.
	entries := Dictionary new.
	usedSize := 0.
	sequence := 0.
	invalidations := OrderedDictionary new.
	oldestTicket := 0.
	mutex := Mutex new
]

{ #category : 'private' }
HTTPCacheMemoryStore >> insert: anEntry [

	anEntry lastUsed: self nextSequence.
	(entries at: anEntry url ifAbsentPut: [ OrderedCollection new ]) add: anEntry.
	usedSize := usedSize + anEntry size
]

{ #category : 'removing' }
HTTPCacheMemoryStore >> invalidate: aUrl since: aTicket [
	"Only the last invalidations are remembered. A ticket older than those is not good any more."

	^ mutex critical: [
			  | isOutdated |
			  isOutdated := self isOutdated: aTicket for: aUrl.
			  (self entriesFor: aUrl) do: [ :each | self remove: each ].
			  invalidations removeKey: aUrl ifAbsent: [ ].
			  invalidations at: aUrl put: self nextSequence.
			  invalidations size > 1000 ifTrue: [ oldestTicket := invalidations removeKey: invalidations keys first ].
			  isOutdated
				  ifTrue: [ aTicket ]
				  ifFalse: [ self ticket ] ]
]

{ #category : 'private' }
HTTPCacheMemoryStore >> isOutdated: aTicket for: aUrl [
	"Was the address invalidated after the request was sent?"

	^ aTicket < oldestTicket or: [ (invalidations at: aUrl ifAbsent: [ 0 ]) > aTicket ]
]

{ #category : 'private' }
HTTPCacheMemoryStore >> makeRoom [

	| leaving |
	usedSize <= sizeLimit ifTrue: [ ^ self ].
	leaving := self entries sorted: [ :a :b | (self evictionRankOf: a) <= (self evictionRankOf: b) ].
	leaving do: [ :each |
			usedSize <= sizeLimit ifTrue: [ ^ self ].
			self remove: each ]
]

{ #category : 'private' }
HTTPCacheMemoryStore >> nextSequence [

	^ sequence := sequence + 1
]

{ #category : 'writing' }
HTTPCacheMemoryStore >> noteUseOf: anEntry [

	mutex critical: [ anEntry lastUsed: self nextSequence ]
]

{ #category : 'removing' }
HTTPCacheMemoryStore >> remove: anEntry [
	"Answer whether it was there."

	^ mutex critical: [
			  | same |
			  same := entries at: anEntry url ifAbsent: [ #(  ) ].
			  (same includes: anEntry)
				  ifFalse: [ false ]
				  ifTrue: [
						  same remove: anEntry.
						  same ifEmpty: [ entries removeKey: anEntry url ].
						  usedSize := usedSize - anEntry size.
						  true ] ]
]

{ #category : 'writing' }
HTTPCacheMemoryStore >> replace: anEntry by: aNewEntry [
	"Nothing is done when the entry has gone in the meantime."

	mutex critical: [
			(self remove: anEntry) ifTrue: [
					self insert: aNewEntry.
					self makeRoom ] ]
]

{ #category : 'writing' }
HTTPCacheMemoryStore >> ticket [

	^ mutex critical: [ self nextSequence ]
]

{ #category : 'accessing' }
HTTPCacheMemoryStore >> usedSize [

	^ usedSize
]

{ #category : 'writing' }
HTTPCacheMemoryStore >> writerClass [

	^ HTTPCacheMemoryWriter
]
