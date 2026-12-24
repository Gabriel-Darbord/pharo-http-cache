"
I write one entry of a store. The bytes come in pieces. Nobody sees the entry before I commit, and nothing of it stays when I abandon.

My doneAction is run once, after one of the two.
"
Class {
	#name : 'HTTPCacheWriter',
	#superclass : 'Object',
	#instVars : [
		'store',
		'entry',
		'ticket',
		'supersedes',
		'count',
		'isOpen',
		'doneAction'
	],
	#category : 'HTTPCache-Core-Stores',
	#package : 'HTTPCache-Core',
	#tag : 'Stores'
}

{ #category : 'writing' }
HTTPCacheWriter >> abandon [

	isOpen ifFalse: [ ^ self ].
	isOpen := false.
	[ self try: [ self discard ] ] ensure: [ self done ]
]

{ #category : 'writing' }
HTTPCacheWriter >> commit [

	isOpen ifFalse: [ ^ self ].
	(entry isWholeWith: count) ifFalse: [ ^ self abandon ].
	[ self try: [ self publish ] ] ifCurtailed: [ self abandon ].
	isOpen := false.
	self done
]

{ #category : 'private' }
HTTPCacheWriter >> discard [

	self subclassResponsibility
]

{ #category : 'private' }
HTTPCacheWriter >> done [

	doneAction ifNotNil: [ :action |
			doneAction := nil.
			action value ]
]

{ #category : 'accessing' }
HTTPCacheWriter >> doneAction: aBlock [

	doneAction := aBlock
]

{ #category : 'accessing' }
HTTPCacheWriter >> entry [

	^ entry
]

{ #category : 'writing' }
HTTPCacheWriter >> next: size putAll: aByteArray startingAt: start [
	"What gets too large is abandoned on the way: the rest of its bytes is ignored."

	isOpen ifFalse: [ ^ self ].
	count := count + size.
	count > store entryLimit ifTrue: [ ^ self abandon ].
	self try: [ self write: size from: aByteArray startingAt: start ]
]

{ #category : 'private' }
HTTPCacheWriter >> publish [
	"Make the entry visible, whole. When I signal an error, discard follows."

	self subclassResponsibility
]

{ #category : 'initialization' }
HTTPCacheWriter >> store: aStore entry: anEntry ticket: aTicket superseding: aBlock [

	store := aStore.
	entry := anEntry.
	ticket := aTicket.
	supersedes := aBlock.
	count := 0.
	isOpen := true
]

{ #category : 'accessing' }
HTTPCacheWriter >> supersedes: anEntry [

	^ anEntry id ~= entry id and: [ supersedes value: anEntry ]
]

{ #category : 'accessing' }
HTTPCacheWriter >> ticket [

	^ ticket
]

{ #category : 'private' }
HTTPCacheWriter >> try: aBlock [
	"What goes wrong while writing, such as a full disk, is the affair of the store. Who reads has the answer from the server."

	aBlock
		on: Error
		do: [ :error |
				store lastFailure: error messageText.
				self abandon ]
]

{ #category : 'private' }
HTTPCacheWriter >> write: size from: aByteArray startingAt: start [

	self subclassResponsibility
]
