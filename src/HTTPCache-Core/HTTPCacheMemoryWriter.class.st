"
I collect the bytes of an entry of an HTTPCacheMemoryStore.
"
Class {
	#name : 'HTTPCacheMemoryWriter',
	#superclass : 'HTTPCacheWriter',
	#instVars : [
		'bytes'
	],
	#category : 'HTTPCache-Core-Stores',
	#package : 'HTTPCache-Core',
	#tag : 'Stores'
}

{ #category : 'private' }
HTTPCacheMemoryWriter >> discard [

	bytes := nil
]

{ #category : 'private' }
HTTPCacheMemoryWriter >> publish [

	entry content: (HTTPCacheBytesContent on: bytes contents).
	bytes := nil.
	store add: self
]

{ #category : 'initialization' }
HTTPCacheMemoryWriter >> store: aStore entry: anEntry ticket: aTicket superseding: aBlock [

	super
		store: aStore
		entry: anEntry
		ticket: aTicket
		superseding: aBlock.
	bytes := WriteStream on: ByteArray new
]

{ #category : 'private' }
HTTPCacheMemoryWriter >> write: size from: aByteArray startingAt: start [

	bytes next: size putAll: aByteArray startingAt: start
]
