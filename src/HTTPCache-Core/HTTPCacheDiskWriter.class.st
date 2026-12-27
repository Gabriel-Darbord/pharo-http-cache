"
I write an entry of an HTTPCacheDiskStore. A small content goes in the head file with the fields. A larger one goes block by block in a file of its own, with a checksum for each block.

I have an HTTPCacheDiskReservation for the room that I take. My file is in the directory t until I commit; then the content is renamed first and the head last, so an entry that is seen is whole.
"
Class {
	#name : 'HTTPCacheDiskWriter',
	#superclass : 'HTTPCacheWriter',
	#instVars : [
		'bytes',
		'stream',
		'checksums',
		'fileName',
		'reservation'
	],
	#category : 'HTTPCache-Core-Stores',
	#package : 'HTTPCache-Core',
	#tag : 'Stores'
}

{ #category : 'private' }
HTTPCacheDiskWriter >> discard [
	"Remove what is not part of an entry."

	bytes := nil.
	stream ifNotNil: [ :open |
			stream := nil.
			open close ].
	fileName ifNotNil: [ :name |
			fileName := nil.
			store folder delete: name ].
	reservation release
]

{ #category : 'accessing' }
HTTPCacheDiskWriter >> inlineLimit [
	"Up to this size a content is in one file with its fields: one file to open, and nothing on disk before the commit."

	^ 65536
]

{ #category : 'private' }
HTTPCacheDiskWriter >> publish [

	(stream isNil and: [ bytes position <= self inlineLimit ])
		ifTrue: [ entry content: (HTTPCacheBytesContent on: bytes contents) ]
		ifFalse: [ self publishContent ].
	(store add: self) ifTrue: [ fileName := nil ].
	self discard
]

{ #category : 'private' }
HTTPCacheDiskWriter >> publishContent [

	| name |
	bytes position > 0 ifTrue: [ self writeBlock ].
	stream close.
	stream := nil.
	name := (store contentNameFor: entry size: count) path.
	store move: fileName to: name.
	fileName := name.
	entry content: (HTTPCacheFileContent
			 folder: store folder
			 name: name
			 size: count
			 checksums: checksums asArray)
]

{ #category : 'accessing' }
HTTPCacheDiskWriter >> reservation [

	^ reservation
]

{ #category : 'initialization' }
HTTPCacheDiskWriter >> store: aStore entry: anEntry ticket: aTicket superseding: aBlock [

	super
		store: aStore
		entry: anEntry
		ticket: aTicket
		superseding: aBlock.
	bytes := WriteStream on: ByteArray new.
	checksums := OrderedCollection new.
	reservation := HTTPCacheDiskReservation on: aStore
]

{ #category : 'private' }
HTTPCacheDiskWriter >> write: size from: aByteArray startingAt: start [

	| done part |
	done := 0.
	[ done < size ] whileTrue: [
			part := size - done min: HTTPCacheFileContent blockSize - bytes position.
			bytes next: part putAll: aByteArray startingAt: start + done.
			done := done + part.
			bytes position = HTTPCacheFileContent blockSize ifTrue: [ self writeBlock ] ].
	reservation keepAlive
]

{ #category : 'private' }
HTTPCacheDiskWriter >> writeBlock [
	"A file whose size is not known takes room in steps, a block before it is written."

	| block |
	block := bytes contents.
	bytes reset.
	reservation ensureBytes: checksums size * HTTPCacheFileContent blockSize + block size.
	stream ifNil: [
			fileName := reservation newNameFor: 'd'.
			stream := store folder openForWrite: fileName ].
	stream nextPutAll: block.
	checksums add: (HTTPCacheFileContent checksumOf: block)
]
