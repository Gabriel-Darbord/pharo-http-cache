"
I keep entries in a folder. Several images can use the same folder at the same time, and an image can be killed at any time: no broken entry is read, and the size stays under the limit.

	HTTPCacheDiskStore on: 'cache' asFileReference

I keep no index in memory. An address is found by listing one of 256 directories, so what another image writes is seen at once.

- Each file is written under another name and then renamed. A checksum tells a file that the disk lost a part of.
- Room is reserved before a byte is written, with an empty file whose name says how much. See HTTPCacheDiskAccount.
- What a killed image leaves is counted, and removed after five minutes.
- To invalidate an address leaves a mark for an hour, so that an answer that another image asked for before is not used.

The folder holds addresses, fields and contents of answers as they came. They can be secret. On Unix it is readable for its owner only. Of requests nothing is written but salted digests: see HTTPCacheSelector.

Inside of the folder I use the directory private-1 or shared-1: the number is the version of my format, and what a private cache keeps never comes out of a shared one. The images that share a folder must have the same sizeLimit.
"
Class {
	#name : 'HTTPCacheDiskStore',
	#superclass : 'HTTPCacheStore',
	#instVars : [
		'folder',
		'account',
		'mutex',
		'lastTicket',
		'root'
	],
	#category : 'HTTPCache-Core-Stores',
	#package : 'HTTPCache-Core',
	#tag : 'Stores'
}

{ #category : 'instance creation' }
HTTPCacheDiskStore class >> on: aFileReference [
	"The folder is made at the first writing."

	^ self new
		  on: aFileReference;
		  yourself
]

{ #category : 'writing' }
HTTPCacheDiskStore >> add: aWriter [
	"The writer commits. Answer whether the entry is stored now."

	(self isOutdated: aWriter ticket among: (self namesFor: aWriter entry url)) ifTrue: [ ^ false ].
	self writeHeadOf: aWriter entry ticket: aWriter ticket reservation: aWriter reservation.
	self removeOthersOf: aWriter.
	^ true
]

{ #category : 'private - folder' }
HTTPCacheDiskStore >> beFor: aString [
	"The name of my directory has the version of my format."

	folder := HTTPCacheFolder on: root / (aString , '-1').
	account := HTTPCacheDiskAccount on: folder clock: clock
]

{ #category : 'accessing' }
HTTPCacheDiskStore >> blockLimit [
	"One block is for the file that says that I am a cache. What directories take is not counted."

	^ sizeLimit // 4096 - 1
]

{ #category : 'accessing' }
HTTPCacheDiskStore >> clock: aClock [

	super clock: aClock.
	account := HTTPCacheDiskAccount on: folder clock: aClock
]

{ #category : 'private - writing' }
HTTPCacheDiskStore >> contentNameFor: anEntry size: bytes [

	^ HTTPCacheBodyName
		  key: (self keyFor: anEntry url)
		  id: anEntry id
		  blocks: (HTTPCacheDiskName blocksFor: bytes)
		  time: self now
]

{ #category : 'private - room' }
HTTPCacheDiskStore >> countBlocks [
	"Clean up, make room when I am over the limit, and answer what is taken."

	^ account countDuring: [ (HTTPCacheDiskSweep on: self) run ]
]

{ #category : 'private - folder' }
HTTPCacheDiskStore >> delete: someNames [
	"The heads go first: what has no head is no entry. Answer how many heads there were."

	| heads |
	heads := someNames select: [ :each | each isHead ].
	heads := heads select: [ :each | folder delete: each path ].
	someNames reject: [ :each | each isHead ] thenDo: [ :each | folder delete: each path ].
	^ heads size
]

{ #category : 'private - writing' }
HTTPCacheDiskStore >> deleteFrom: someNames before: aTicket [
	"Delete the marks and entries of an address that are older. A content without a head can belong to an answer that was asked for later: if not, it is removed when its time comes."

	| old ids |
	old := someNames select: [ :each | (each isMark or: [ each isHead ]) and: [ each ticket < aTicket ] ].
	old select: [ :each | each isMark ] thenDo: [ :each | folder delete: each path ].
	ids := old select: [ :each | each isHead ] thenCollect: [ :each | each id ].
	self delete: (someNames select: [ :each | ids includes: each id ])
]

{ #category : 'private - folder' }
HTTPCacheDiskStore >> directoriesDo: aBlock [
	"Give the names of the directories with entries."

	(folder namesIn: '') select: [ :each | each size = 2 ] thenDo: aBlock
]

{ #category : 'accessing' }
HTTPCacheDiskStore >> entriesDo: aBlock [

	self directoriesDo: [ :directory |
			| names |
			names := (folder namesIn: directory) collect: [ :each | HTTPCacheDiskName from: each ] thenReject: [ :each | each isNil ].
			(names groupedBy: [ :each | each key ]) valuesDo: [ :group |
				(self headsIn: group) do: [ :each | (self entryNamed: each among: group) ifNotNil: [ :entry | aBlock value: entry ] ] ] ]
]

{ #category : 'accessing' }
HTTPCacheDiskStore >> entriesFor: aUrl [
	"When a file goes while I read, the entry was perhaps renewed, so I look again."

	3 timesRepeat: [
			| names entries |
			names := self namesFor: aUrl.
			entries := (self headsIn: names) collect: [ :each | self entryNamed: each among: names ].
			(entries includes: nil) ifFalse: [ ^ entries select: [ :each | each url = aUrl ] ] ].
	^ #(  )
]

{ #category : 'private - reading' }
HTTPCacheDiskStore >> entryNamed: aHeadName among: someNames [
	"Answer nil when the file is gone. One that is not what was written goes too."

	| entry |
	entry := HTTPCacheDiskHead entryFrom: ((folder bytesOf: aHeadName path) ifNil: [ ^ nil ]) in: folder.
	entry ifNil: [
			folder delete: aHeadName path.
			^ nil ].
	entry
		location: aHeadName;
		lastUsed: ((someNames select: [ :each | each id = entry id ]) inject: 0 into: [ :latest :each | latest max: each time ]).
	entry content isInline ifFalse: [ entry content brokenAction: [ self remove: entry ] ].
	^ entry
]

{ #category : 'accessing' }
HTTPCacheDiskStore >> folder [

	^ folder
]

{ #category : 'private - room' }
HTTPCacheDiskStore >> hasRoomAfterAdding: blocks [
	"The file that holds the room is there already. Count the whole folder only when what is known is not enough to say yes."

	^ mutex critical: [
			  account add: blocks.
			  (account mostBlocks ifNil: [ self countBlocks ]) <= self blockLimit or: [ self countBlocks <= self blockLimit ] ]
]

{ #category : 'private - reading' }
HTTPCacheDiskStore >> headsIn: someNames [
	"Not those from before the address was invalidated: such a file can be on its way out, or come from an image that did not know yet."

	| invalidated |
	invalidated := self lastMarkIn: someNames.
	^ someNames select: [ :each | each isHead and: [ each ticket > invalidated ] ]
]

{ #category : 'initialization' }
HTTPCacheDiskStore >> initialize [

	super initialize.
	sizeLimit := 256 * 1024 * 1024.
	mutex := Mutex new.
	lastTicket := 0
]

{ #category : 'removing' }
HTTPCacheDiskStore >> invalidate: aUrl since: aTicket [
	"The mark goes first. So what another image writes after I listed the files is known to be outdated."

	| mark next names |
	mark := HTTPCacheMarkName key: (self keyFor: aUrl) ticket: self ticket.
	next := self ticket.
	self try: [
			self prepare.
			folder
				ensureDirectory: (mark path first: 2);
				write: #[  ] to: mark path ].
	names := (self namesFor: aUrl) reject: [ :each | each path = mark path ].
	self deleteFrom: names before: mark ticket.
	^ (self isOutdated: aTicket among: names)
		  ifTrue: [ aTicket ]
		  ifFalse: [ next ]
]

{ #category : 'private - writing' }
HTTPCacheDiskStore >> isOutdated: aTicket among: someNames [
	"Was the address invalidated after the request was sent, or can I not know it any more? A mark that comes later than this question does the same to the readers: see headsIn:."

	^ clock microseconds - aTicket > (self ticketLifetime * 1000000) or: [ (self lastMarkIn: someNames) >= aTicket ]
]

{ #category : 'accessing' }
HTTPCacheDiskStore >> isShared: aBoolean [

	self beFor: (aBoolean
			 ifTrue: [ 'shared' ]
			 ifFalse: [ 'private' ])
]

{ #category : 'private - folder' }
HTTPCacheDiskStore >> keyFor: aUrl [

	^ (SHA256 new hashMessage: aUrl utf8Encoded) hex first: 40
]

{ #category : 'private - reading' }
HTTPCacheDiskStore >> lastMarkIn: someNames [

	^ someNames inject: 0 into: [ :latest :each |
			  each isMark
				  ifTrue: [ latest max: each ticket ]
				  ifFalse: [ latest ] ]
]

{ #category : 'private - folder' }
HTTPCacheDiskStore >> move: aName to: aNewName [

	folder ensureDirectory: (aNewName first: 2).
	(folder rename: aName to: aNewName) ifFalse: [ HTTPCacheStoreFailure signal: 'The file that I wrote is gone' ]
]

{ #category : 'private - folder' }
HTTPCacheDiskStore >> namesFor: aUrl [
	"Answer the names of the files for an address, but not those that are none of mine."

	^ (self namesForKey: (self keyFor: aUrl)) reject: [ :each | each isNil ]
]

{ #category : 'private - folder' }
HTTPCacheDiskStore >> namesForKey: aKey [

	^ (folder namesIn: (aKey first: 2))
		  select: [ :each | each beginsWith: aKey ]
		  thenCollect: [ :each | HTTPCacheDiskName from: each ]
]

{ #category : 'writing' }
HTTPCacheDiskStore >> noteUseOf: anEntry [
	"Once a minute is enough to know what was not used for the longest time."

	(anEntry location isNil or: [ (self now - anEntry lastUsed) abs < 60 ]) ifTrue: [ ^ self ].
	self try: [
			| name |
			name := HTTPCacheUseName key: anEntry location key id: anEntry id time: self now.
			folder write: #[  ] to: name path.
			(self namesForKey: name key)
				select: [ :each | each isNotNil and: [ each isUse and: [ each id = name id and: [ each text ~= name text ] ] ] ]
				thenDo: [ :each | folder delete: each path ] ].
	anEntry lastUsed: self now
]

{ #category : 'initialization' }
HTTPCacheDiskStore >> on: aFileReference [

	root := aFileReference asFileReference.
	self beFor: 'private'
]

{ #category : 'private - folder' }
HTTPCacheDiskStore >> prepare [
	"Make my directories, also when somebody removed the folder while I was in use. The tag tells programs for backup to leave me out."

	(folder includes: 't') ifTrue: [ ^ self ].
	folder
		ensurePrivate;
		write: ('Signature: 8a477f597d28d172789f06886806bc55' , String lf) utf8Encoded to: 'CACHEDIR.TAG';
		ensureDirectory: 's';
		ensureDirectory: 't'
]

{ #category : 'printing' }
HTTPCacheDiskStore >> printOn: aStream [

	aStream print: folder
]

{ #category : 'removing' }
HTTPCacheDiskStore >> remove: anEntry [
	"Remove all files with its id, also when the entry was renewed. Answer whether it was there."

	^ (self delete: ((self namesFor: anEntry url) select: [ :each | each id = anEntry id ])) > 0
]

{ #category : 'removing' }
HTTPCacheDiskStore >> removeAll [
	"The marks stay."

	self directoriesDo: [ :directory |
			(folder namesIn: directory) do: [ :each |
				(HTTPCacheDiskName from: each) ifNotNil: [ :name | name isMark ifFalse: [ folder delete: name path ] ] ] ]
]

{ #category : 'private - writing' }
HTTPCacheDiskStore >> removeOthersOf: aWriter [
	"An address whose answers vary without end keeps the newest only."

	| others |
	others := (self entriesFor: aWriter entry url) reject: [ :each | each id = aWriter entry id ].
	others select: [ :each | aWriter supersedes: each ] thenDo: [ :each | self remove: each ].
	others size >= self variantLimit ifFalse: [ ^ self ].
	((others sorted: [ :a :b | a lastUsed >= b lastUsed ]) allButFirst: self variantLimit - 1) do: [ :each | self remove: each ]
]

{ #category : 'writing' }
HTTPCacheDiskStore >> replace: anEntry by: aNewEntry [
	"Both have the same id and the same content. Nothing is done when the entry has gone in the meantime."

	| reservation |
	reservation := HTTPCacheDiskReservation on: self.
	mutex critical: [
			| old |
			old := (self headsIn: (self namesFor: anEntry url)) select: [ :each | each id = anEntry id ].
			old ifNotEmpty: [
					self try: [
							self writeHeadOf: aNewEntry ticket: old first ticket reservation: reservation.
							old select: [ :each | each text ~= aNewEntry location text ] thenDo: [ :each | folder delete: each path ] ] ] ].
	reservation release
]

{ #category : 'writing' }
HTTPCacheDiskStore >> ticket [

	^ mutex critical: [ lastTicket := clock microseconds max: lastTicket + 1 ]
]

{ #category : 'accessing' }
HTTPCacheDiskStore >> ticketLifetime [
	"Answer for how many seconds a request can be on its way. What takes longer is not stored, because I forget then what was invalidated."

	^ 3600
]

{ #category : 'private - writing' }
HTTPCacheDiskStore >> try: aBlock [
	"A folder that cannot be written does not disturb who reads an answer."

	aBlock
		on: Error
		do: [ :error | self lastFailure: error messageText ]
]

{ #category : 'accessing' }
HTTPCacheDiskStore >> usedSize [
	"I count the whole folder, and clean up on the way."

	^ mutex critical: [ self countBlocks * 4096 ]
]

{ #category : 'accessing' }
HTTPCacheDiskStore >> variantLimit [
	"Answer how many entries one address can have."

	^ 50
]

{ #category : 'private - writing' }
HTTPCacheDiskStore >> writeHeadOf: anEntry ticket: aTicket reservation: aReservation [

	| bytes temporaryName name |
	bytes := HTTPCacheDiskHead bytesFor: anEntry.
	aReservation addBytes: bytes size.
	temporaryName := aReservation newNameFor: 'h'.
	name := HTTPCacheHeadName
		        key: (self keyFor: anEntry url)
		        id: anEntry id
		        blocks: (HTTPCacheDiskName blocksFor: bytes size)
		        time: self now
		        ticket: aTicket
		        unusableAfter: anEntry unusableAfter.
	[
		folder write: bytes to: temporaryName.
		self move: temporaryName to: name path ] ifCurtailed: [ folder delete: temporaryName ].
	anEntry
		location: name;
		lastUsed: self now
]

{ #category : 'writing' }
HTTPCacheDiskStore >> writerClass [

	^ HTTPCacheDiskWriter
]
