"
I am the first of the two designs that HTTPCacheDiskDesigns compares: the store of the cache, with one or two files for each entry. See HTTPCacheJournalDesign for the second.
"
Class {
	#name : 'HTTPCacheFolderDesign',
	#superclass : 'Object',
	#instVars : [
		'folder',
		'limit',
		'store'
	],
	#category : 'HTTPCache-Checks-Disk',
	#package : 'HTTPCache-Checks',
	#tag : 'Disk'
}

{ #category : 'operations' }
HTTPCacheFolderDesign >> add: anEntry content: bytes [

	(store writerFor: anEntry ticket: store ticket superseding: [ :old | true ])
		next: bytes size putAll: bytes startingAt: 1;
		commit
]

{ #category : 'accessing' }
HTTPCacheFolderDesign >> count [

	^ store entries size
]

{ #category : 'operations' }
HTTPCacheFolderDesign >> entryFor: aUrl [

	^ (store entriesFor: aUrl) ifNotEmpty: [ :entries | entries first ] ifEmpty: [ nil ]
]

{ #category : 'accessing' }
HTTPCacheFolderDesign >> files [

	^ folder allFiles select: [ :each | each size > 0 and: [ each basename ~= 'CACHEDIR.TAG' ] ]
]

{ #category : 'initialization' }
HTTPCacheFolderDesign >> in: aFolder limit: bytes [

	folder := aFolder.
	limit := bytes.
	self start
]

{ #category : 'accessing' }
HTTPCacheFolderDesign >> name [

	^ 'files'
]

{ #category : 'operations' }
HTTPCacheFolderDesign >> renew: aUrl [

	| entry |
	entry := self entryFor: aUrl.
	store replace: entry by: entry copy
]

{ #category : 'operations' }
HTTPCacheFolderDesign >> start [
	"As an image does that did not use the folder before."

	store := HTTPCacheDiskStore on: folder.
	store sizeLimit: limit
]

{ #category : 'operations' }
HTTPCacheFolderDesign >> stop [
	"Nothing is open."

	
]
