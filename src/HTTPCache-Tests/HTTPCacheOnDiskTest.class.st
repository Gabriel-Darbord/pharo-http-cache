"
I run the tests of a cache in memory again, with a store on disk.
"
Class {
	#name : 'HTTPCacheOnDiskTest',
	#superclass : 'HTTPCacheTest',
	#instVars : [
		'folder'
	],
	#category : 'HTTPCache-Tests-Engine',
	#package : 'HTTPCache-Tests',
	#tag : 'Engine'
}

{ #category : 'testing' }
HTTPCacheOnDiskTest class >> shouldInheritSelectors [

	^ true
]

{ #category : 'running' }
HTTPCacheOnDiskTest >> newStore [

	folder := FileReference newTempFilePrefix: 'http-cache-' suffix: ''.
	^ HTTPCacheDiskStore on: folder
]

{ #category : 'running' }
HTTPCacheOnDiskTest >> tearDown [

	folder ifNotNil: [ folder ensureDeleteAll ].
	super tearDown
]

{ #category : 'tests' }
HTTPCacheOnDiskTest >> testAnotherCacheSeesTheSame [

	| other |
	self store: 'one' with: { ('Cache-Control' -> 'max-age=60') }.
	other := HTTPCache onDisk: folder.
	other clock: clock.
	cache := other.
	self assert: self read equals: 'one'.
	self assertAsked: 1
]

{ #category : 'tests' }
HTTPCacheOnDiskTest >> testBrokenContentIsAskedForAgain [
	"The file of a large content has other bytes than those that were written."

	| text file |
	text := String new: 300000 withAll: $a.
	self store: text with: { ('Cache-Control' -> 'max-age=60') }.
	file := folder allFiles detect: [ :each | each basename endsWith: '.b' ].
	file binaryWriteStreamDo: [ :stream | stream nextPutAll: (ByteArray new: 300000) ].
	origin answer: 200 fields: { ('Cache-Control' -> 'max-age=60') } body: text.
	self assert: self read equals: text.
	self assertAsked: 2.
	self assert: cache log last decision reason rule name equals: #contentLost.
	self assert: self read equals: text.
	self assertAsked: 2
]

{ #category : 'tests' }
HTTPCacheOnDiskTest >> testFolderIsPrivate [

	OSPlatform current isWindows ifTrue: [ ^ self skip: 'Windows has no such rights' ].
	self store: 'one' with: { ('Cache-Control' -> 'max-age=60') }.
	self assert: (folder / 'private-1') permissions printString equals: 'rwx------'
]

{ #category : 'tests' }
HTTPCacheOnDiskTest >> testNothingOfTheRequestIsWritten [

	origin
		answer: 200
		fields: {
				('Cache-Control' -> 'max-age=60').
				('Vary' -> 'Cookie, X-Secret') }
		body: 'one'.
	self readWith: {
			('Authorization' -> 'Bearer hushhush1').
			('Cookie' -> 'session=hushhush2').
			('X-Secret' -> 'hushhush3') }.
	self assert: cache store entries size equals: 1.
	folder allFiles do: [ :each |
		self deny: (each binaryReadStreamDo: [ :stream | stream upToEnd asString includesSubstring: 'hushhush' ]) ]
]

{ #category : 'tests' }
HTTPCacheOnDiskTest >> testRemovedFolder [
	"Somebody cleans the disk while the cache is in use."

	self store: 'one' with: { ('Cache-Control' -> 'max-age=60') }.
	folder ensureDeleteAll.
	self store: 'two' with: { ('Cache-Control' -> 'max-age=60') }.
	self assert: self read equals: 'two'.
	self assertAsked: 2
]

{ #category : 'tests' }
HTTPCacheOnDiskTest >> testUnwritableFolder [
	"The place of the folder is taken by a file: nothing can be stored, and every answer comes from the server."

	folder binaryWriteStreamDo: [ :stream | stream nextPutAll: #[ 1 ] ].
	2 timesRepeat: [ self store: 'one' with: { ('Cache-Control' -> 'max-age=60') } ].
	self assertAsked: 2.
	self assert: cache store lastFailure isNotNil
]
