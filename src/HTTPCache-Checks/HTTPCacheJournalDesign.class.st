"
I am the second of the two designs that HTTPCacheDiskDesigns compares: an HTTPCacheJournal. See HTTPCacheFolderDesign for the first.

The file is compacted when it is larger than half of the limit, because the old file and the new one are on disk together for a while.
"
Class {
	#name : 'HTTPCacheJournalDesign',
	#superclass : 'Object',
	#instVars : [
		'folder',
		'limit',
		'journal'
	],
	#category : 'HTTPCache-Checks-Disk',
	#package : 'HTTPCache-Checks',
	#tag : 'Disk'
}

{ #category : 'operations' }
HTTPCacheJournalDesign >> add: anEntry content: bytes [

	anEntry content: (HTTPCacheBytesContent on: bytes).
	journal add: anEntry.
	self makeRoom
]

{ #category : 'accessing' }
HTTPCacheJournalDesign >> count [

	^ journal entryCount
]

{ #category : 'operations' }
HTTPCacheJournalDesign >> entryFor: aUrl [

	^ journal entryFor: aUrl
]

{ #category : 'accessing' }
HTTPCacheJournalDesign >> files [

	^ { (folder / 'journal') }
]

{ #category : 'initialization' }
HTTPCacheJournalDesign >> in: aFolder limit: bytes [

	folder := aFolder ensureCreateDirectory.
	limit := bytes.
	self start
]

{ #category : 'private' }
HTTPCacheJournalDesign >> makeRoom [

	journal size <= (limit // 2) ifTrue: [ ^ self ].
	journal
		removeOldestDownTo: limit * 9 // 20;
		compact
]

{ #category : 'accessing' }
HTTPCacheJournalDesign >> name [

	^ 'journal'
]

{ #category : 'operations' }
HTTPCacheJournalDesign >> renew: aUrl [
	"The content is written again: a record has the fields and the content."

	journal add: (journal entryFor: aUrl).
	self makeRoom
]

{ #category : 'operations' }
HTTPCacheJournalDesign >> start [
	"As an image does that did not use the folder before."

	journal := HTTPCacheJournal on: folder / 'journal'
]

{ #category : 'operations' }
HTTPCacheJournalDesign >> stop [

	journal close
]
