"
I hold room on disk for one writer, before it writes. I am one or more empty files in the directory t: token.number.blocks.time.r. Other images count them as if the blocks were written.

	reservation := HTTPCacheDiskReservation on: aStore.
	reservation ensureBytes: 300000.
	reservation release

I take room in steps, for a content whose size is not known. While the writer lives I give a sign each minute: files without a recent sign were left by a killed image, and are removed by the next HTTPCacheDiskSweep.
"
Class {
	#name : 'HTTPCacheDiskReservation',
	#superclass : 'Object',
	#instVars : [
		'store',
		'token',
		'names',
		'blocks',
		'lastSign'
	],
	#category : 'HTTPCache-Core-Stores',
	#package : 'HTTPCache-Core',
	#tag : 'Stores'
}

{ #category : 'instance creation' }
HTTPCacheDiskReservation class >> on: aStore [

	^ self new
		  on: aStore;
		  yourself
]

{ #category : 'private' }
HTTPCacheDiskReservation >> addBlocks: anInteger [

	| name |
	store prepare.
	name := self signWithBlocks: anInteger.
	(store hasRoomAfterAdding: anInteger) ifFalse: [
			store folder delete: name.
			names remove: name.
			HTTPCacheStoreFailure signal: 'There is no room' ].
	blocks := blocks + anInteger
]

{ #category : 'private' }
HTTPCacheDiskReservation >> addBlocks: anInteger orAtLeast: aSmallerInteger [

	[ self addBlocks: anInteger ]
		on: HTTPCacheStoreFailure
		do: [ self addBlocks: aSmallerInteger ]
]

{ #category : 'reserving' }
HTTPCacheDiskReservation >> addBytes: bytes [
	"Take room for one more file."

	self addBlocks: (HTTPCacheDiskName blocksFor: bytes)
]

{ #category : 'reserving' }
HTTPCacheDiskReservation >> ensureBytes: bytes [
	"Take room so that a file of this size fits. Signal an HTTPCacheStoreFailure when there is none."

	| missing |
	missing := (HTTPCacheDiskName blocksFor: bytes) - blocks.
	missing > 0 ifTrue: [ self addBlocks: (missing max: self step) orAtLeast: missing ]
]

{ #category : 'reserving' }
HTTPCacheDiskReservation >> keepAlive [

	(names isNotEmpty and: [ store now - lastSign > 60 ]) ifTrue: [ self signWithBlocks: 0 ]
]

{ #category : 'accessing' }
HTTPCacheDiskReservation >> newNameFor: aLetter [
	"Answer the name of a file that belongs to me until it is renamed."

	^ 't/' , ('.' join: {
			   token.
			   store now printString.
			   aLetter })
]

{ #category : 'initialization' }
HTTPCacheDiskReservation >> on: aStore [

	store := aStore.
	token := HTTPCacheEntry newId.
	names := OrderedCollection new.
	blocks := 0.
	lastSign := store now
]

{ #category : 'reserving' }
HTTPCacheDiskReservation >> release [

	names do: [ :each | store folder delete: each ].
	names removeAll.
	blocks := 0
]

{ #category : 'private' }
HTTPCacheDiskReservation >> signWithBlocks: anInteger [

	| name |
	name := 't/' , ('.' join: {
			         token.
			         names size printString.
			         anInteger printString.
			         store now printString.
			         'r' }).
	store folder write: #[  ] to: name.
	names add: name.
	lastSign := store now.
	^ name
]

{ #category : 'private' }
HTTPCacheDiskReservation >> step [
	"Answer how many blocks are taken at once: a sixteenth of the limit, but not less than 64 KB nor more than 16 MB."

	^ (store blockLimit // 16 max: 16) min: 4096
]
