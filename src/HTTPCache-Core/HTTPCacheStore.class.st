"
I keep the entries of a cache. I know no rule of HTTP: I find, write, replace and remove, and I stay under my sizeLimit.

	store entriesFor: 'https://example.org/'.
	writer := store writerFor: anEntry ticket: ticket superseding: [ :old | true ].
	writer next: bytes size putAll: bytes startingAt: 1.
	writer commit

An entry is there from the moment its writer commits, and complete. When there is no room, first goes what can never be given again, then what was not used for the longest time. One content larger than my entryLimit is not kept: half of the sizeLimit when nothing else is said.

A ticket is taken before a request is sent. What was asked for before its address was invalidated is not written after it, because it can be the old content.
"
Class {
	#name : 'HTTPCacheStore',
	#superclass : 'Object',
	#instVars : [
		'sizeLimit',
		'entryLimit',
		'clock',
		'lastFailure'
	],
	#category : 'HTTPCache-Core-Stores',
	#package : 'HTTPCache-Core',
	#tag : 'Stores'
}

{ #category : 'accessing' }
HTTPCacheStore >> clock: aClock [

	clock := aClock
]

{ #category : 'accessing' }
HTTPCacheStore >> entries [

	^ Array streamContents: [ :stream | self entriesDo: [ :each | stream nextPut: each ] ]
]

{ #category : 'accessing' }
HTTPCacheStore >> entriesDo: aBlock [

	self subclassResponsibility
]

{ #category : 'accessing' }
HTTPCacheStore >> entriesFor: aUrl [
	"Answer the entries for an address, in no order."

	^ self subclassResponsibility
]

{ #category : 'accessing' }
HTTPCacheStore >> entryLimit [

	^ entryLimit ifNil: [ sizeLimit // 2 ]
]

{ #category : 'accessing' }
HTTPCacheStore >> entryLimit: bytes [

	entryLimit := bytes
]

{ #category : 'initialization' }
HTTPCacheStore >> initialize [

	super initialize.
	clock := HTTPCacheClock new
]

{ #category : 'removing' }
HTTPCacheStore >> invalidate: aUrl [
	"Remove the entries for an address, and those that are on their way."

	self invalidate: aUrl since: self ticket
]

{ #category : 'removing' }
HTTPCacheStore >> invalidate: aUrl since: aTicket [
	"Remove what is stored for an address. Answer the ticket for the answer that invalidates it, which can itself be stored: a new one. But when somebody else had invalidated the address since the ticket that I am given, answer that one: the answer is then outdated."

	^ self subclassResponsibility
]

{ #category : 'accessing' }
HTTPCacheStore >> isShared: aBoolean [
	"Say whether the cache in front of me is for many users. A store that can be used by several caches keeps the two kinds apart: what a private cache may keep must not come out of a shared one."

	
]

{ #category : 'accessing' }
HTTPCacheStore >> lastFailure [
	"Answer the text of the last thing that went wrong while I wrote, or nil. A cache that cannot write goes on without storing."

	^ lastFailure
]

{ #category : 'accessing' }
HTTPCacheStore >> lastFailure: aString [

	lastFailure := aString
]

{ #category : 'writing' }
HTTPCacheStore >> noteUseOf: anEntry [

	self subclassResponsibility
]

{ #category : 'accessing' }
HTTPCacheStore >> now [

	^ clock now
]

{ #category : 'removing' }
HTTPCacheStore >> remove: anEntry [

	self subclassResponsibility
]

{ #category : 'removing' }
HTTPCacheStore >> removeAll [

	self entries do: [ :each | self remove: each ]
]

{ #category : 'writing' }
HTTPCacheStore >> replace: anEntry by: aNewEntry [
	"The two have the same content."

	self subclassResponsibility
]

{ #category : 'accessing' }
HTTPCacheStore >> sizeLimit [

	^ sizeLimit
]

{ #category : 'accessing' }
HTTPCacheStore >> sizeLimit: bytes [

	sizeLimit := bytes
]

{ #category : 'writing' }
HTTPCacheStore >> ticket [
	"Answer when a request is sent, to compare with when its address was invalidated."

	^ self subclassResponsibility
]

{ #category : 'accessing' }
HTTPCacheStore >> usedSize [
	"Answer how many bytes I take now."

	^ self subclassResponsibility
]

{ #category : 'writing' }
HTTPCacheStore >> writerClass [

	^ self subclassResponsibility
]

{ #category : 'writing' }
HTTPCacheStore >> writerFor: anEntry ticket: aTicket superseding: aBlock [
	"Answer a writer for the content of a new entry. When it commits, the other entries for the same address for which the block answers true go."

	^ self writerClass new
		  store: self
		  entry: anEntry
		  ticket: aTicket
		  superseding: aBlock;
		  yourself
]
