"
I am the other design for the disk, to compare with HTTPCacheDiskStore, and no part of the cache. One image writes all its entries one after the other into one file, and holds in memory where each address is.

	journal := HTTPCacheJournal on: 'journal' asFileReference.
	journal add: anEntry.
	journal entryFor: anEntry url.
	journal compact

A record is a mark, the size of the entry, the size of the address, a checksum of these and of the address, the address, and the entry as HTTPCacheDiskHead writes it. An entry of size 0 says that the address was removed. When I am opened I go through the file from record to record. What is replaced or removed takes room until I am compacted.
"
Class {
	#name : 'HTTPCacheJournal',
	#superclass : 'Object',
	#instVars : [
		'file',
		'stream',
		'places',
		'end',
		'live'
	],
	#category : 'HTTPCache-Checks-Disk',
	#package : 'HTTPCache-Checks',
	#tag : 'Disk'
}

{ #category : 'instance creation' }
HTTPCacheJournal class >> on: aFileReference [

	^ self new
		  on: aFileReference;
		  yourself
]

{ #category : 'writing' }
HTTPCacheJournal >> add: anEntry [

	self write: anEntry url bytes: (HTTPCacheDiskHead bytesFor: anEntry)
]

{ #category : 'closing' }
HTTPCacheJournal >> close [

	stream close
]

{ #category : 'writing' }
HTTPCacheJournal >> compact [
	"Write what is live into a new file, which then takes the place of the old one. Both are on disk in the meantime."

	| other name |
	name := file pathString , '.new'.
	name asFileReference ensureDelete.
	other := self class on: name asFileReference.
	(places associations sorted: [ :a :b | a value key <= b value key ]) do: [ :each |
			stream position: each value key.
			other write: each key bytes: (stream next: each value value) ].
	other close.
	self close.
	File rename: name utf8Encoded to: file pathString utf8Encoded.
	self open
]

{ #category : 'accessing' }
HTTPCacheJournal >> entryCount [

	^ places size
]

{ #category : 'accessing' }
HTTPCacheJournal >> entryFor: aUrl [
	"Answer nil when there is none, or when it is not what was written."

	| place |
	place := places at: aUrl ifAbsent: [ ^ nil ].
	stream position: place key.
	^ HTTPCacheDiskHead entryFrom: (stream next: place value) in: nil
]

{ #category : 'private' }
HTTPCacheJournal >> headerFor: aUrl size: bytes [

	| address header |
	address := aUrl utf8Encoded.
	header := ByteArray new: 16.
	header
		replaceFrom: 1 to: 4 with: self mark;
		unsignedLongAt: 5 put: bytes bigEndian: true;
		unsignedLongAt: 9 put: address size bigEndian: true;
		unsignedLongAt: 13 put: (HTTPCacheFileContent checksumOf: (header first: 12) , address) bigEndian: true.
	^ header , address
]

{ #category : 'accessing' }
HTTPCacheJournal >> liveSize [
	"Answer how many bytes belong to entries that can still be read."

	^ live
]

{ #category : 'private' }
HTTPCacheJournal >> mark [

	^ #[ 72 67 74 49 ]
]

{ #category : 'private' }
HTTPCacheJournal >> note: aUrl at: position size: bytes [

	places at: aUrl ifPresent: [ :old | live := live - old value ].
	bytes = 0
		ifTrue: [ places removeKey: aUrl ifAbsent: [ ] ]
		ifFalse: [ places at: aUrl put: position -> bytes ].
	live := live + bytes.
	end := position + bytes
]

{ #category : 'initialization' }
HTTPCacheJournal >> on: aFileReference [

	file := aFileReference asFileReference.
	self open
]

{ #category : 'private' }
HTTPCacheJournal >> open [
	"Find the records. The file ends where a record is not whole: what a killed image wrote last is cut."

	stream := (File named: file pathString) openForWrite.
	places := Dictionary new.
	live := 0.
	end := 0.
	[ self readRecord ] whileTrue.
	stream truncate: end
]

{ #category : 'private' }
HTTPCacheJournal >> readRecord [
	"Note the record at my end and go behind it. Answer whether there was one."

	| header size address |
	stream position: end.
	header := stream next: 16.
	(header size = 16 and: [ (header first: 4) = self mark ]) ifFalse: [ ^ false ].
	size := header unsignedLongAt: 5 bigEndian: true.
	address := stream next: (header unsignedLongAt: 9 bigEndian: true).
	(HTTPCacheFileContent checksumOf: (header first: 12) , address) = (header unsignedLongAt: 13 bigEndian: true) ifFalse: [ ^ false ].
	end + 16 + address size + size > stream size ifTrue: [ ^ false ].
	self note: address utf8Decoded at: end + 16 + address size size: size.
	^ true
]

{ #category : 'writing' }
HTTPCacheJournal >> remove: aUrl [

	self write: aUrl bytes: #[  ]
]

{ #category : 'writing' }
HTTPCacheJournal >> removeOldestDownTo: bytes [
	"The place in the file tells what was written first."

	(places associations sorted: [ :a :b | a value key <= b value key ]) do: [ :each |
			live <= bytes ifTrue: [ ^ self ].
			places removeKey: each key.
			live := live - each value value ]
]

{ #category : 'accessing' }
HTTPCacheJournal >> size [
	"Answer how many bytes I take on disk."

	^ end
]

{ #category : 'private' }
HTTPCacheJournal >> write: aUrl bytes: bytes [

	| header |
	header := self headerFor: aUrl size: bytes size.
	stream
		position: end;
		nextPutAll: header;
		nextPutAll: bytes;
		flush.
	self note: aUrl at: end + header size size: bytes size
]
