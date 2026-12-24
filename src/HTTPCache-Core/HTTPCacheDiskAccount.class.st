"
I count what the images that share a folder write, without listing the whole folder each time.

Each image has an empty file in the directory s, whose name says how much it has written since it started: id.blocks.time. I know the total of my last full count, and what each image had written by then. What they wrote since is the most that can have been added: see mostBlocks.

Who writes first makes its file, then calls add:, and then reads mostBlocks. So of two images that write at the same time, at least one sees both.

What is removed is seen at the next full count only.
"
Class {
	#name : 'HTTPCacheDiskAccount',
	#superclass : 'Object',
	#instVars : [
		'folder',
		'total',
		'known',
		'since',
		'id',
		'added',
		'name',
		'vmSession',
		'oldName',
		'clock'
	],
	#category : 'HTTPCache-Core-Stores',
	#package : 'HTTPCache-Core',
	#tag : 'Stores'
}

{ #category : 'instance creation' }
HTTPCacheDiskAccount class >> on: aFolder clock: aClock [

	^ self new
		  on: aFolder clock: aClock;
		  yourself
]

{ #category : 'counting' }
HTTPCacheDiskAccount >> add: blocks [
	"Tell the other images that I write this much more. The file before the last one stays, so that a listing made at the same time finds one of them."

	self beginSession.
	added := added + blocks.
	oldName ifNotNil: [ folder delete: oldName ].
	oldName := name.
	name := '.' join: {
			        ('s/' , id).
			        added printString.
			        clock now printString }.
	name = oldName ifTrue: [ oldName := nil ].
	folder write: #[  ] to: name
]

{ #category : 'private' }
HTTPCacheDiskAccount >> beginSession [
	"A copy of this image that runs elsewhere has the same id until it starts: so there is one id for each start."

	vmSession == Smalltalk session ifTrue: [ ^ self ].
	vmSession := Smalltalk session.
	id := HTTPCacheEntry newId.
	added := 0.
	name := nil.
	oldName := nil.
	total := nil
]

{ #category : 'counting' }
HTTPCacheDiskAccount >> countDuring: aBlock [
	"The block lists the whole folder and answers how many blocks are taken. What is written while it does counts as written since."

	self beginSession.
	self forgetStopped.
	known := self sessions.
	since := clock now.
	^ total := aBlock value
]

{ #category : 'private' }
HTTPCacheDiskAccount >> forgetStopped [
	"Remove the files of images that did not write for a day. Another image counts again long before that: see mostBlocks."

	(folder namesIn: 's') do: [ :each |
		((each splitOn: $.) last asInteger ifNil: [ 0 ]) < (clock now - 86400) ifTrue: [ folder delete: 's/' , each ] ]
]

{ #category : 'counting' }
HTTPCacheDiskAccount >> mostBlocks [
	"Answer the most that the folder can hold, or nil when it has to be counted again."

	| sessions |
	self beginSession.
	(total isNil or: [ (clock now - since) abs > 600 ]) ifTrue: [ ^ nil ].
	sessions := self sessions.
	(known keys allSatisfy: [ :each | sessions includesKey: each ]) ifFalse: [ ^ nil ].
	^ sessions keys inject: total into: [ :sum :each | sum + (sessions at: each) - (known at: each ifAbsent: [ 0 ]) ]
]

{ #category : 'initialization' }
HTTPCacheDiskAccount >> on: aFolder clock: aClock [

	folder := aFolder.
	clock := aClock
]

{ #category : 'private' }
HTTPCacheDiskAccount >> sessions [
	"Answer how many blocks each image wrote since it started. Of the files of one image the larger number counts."

	| sessions |
	sessions := Dictionary new.
	(folder namesIn: 's') do: [ :each |
			| parts |
			parts := each splitOn: $..
			parts size = 3 ifTrue: [
				sessions at: parts first put: (parts second asInteger max: (sessions at: parts first ifAbsent: [ 0 ])) ] ].
	^ sessions
]
