"
I read, write, renew and invalidate in a folder without an end, so that somebody can kill my image while I do. Several images can run me on the same folder.

	(HTTPCacheStress on: 'folder' asFileReference sizeLimit: 8 * 1024 * 1024 report: 'one.log' asFileReference) run: 3

There is no network. Each answer says in its fields how its content was made, so I can make it again and compare. What is wrong I write into the report as a line that begins with ""broken"", and once in a while a line that begins with ""counts"". checks/disk/kill.mjs starts me, kills me and reads the report.
"
Class {
	#name : 'HTTPCacheStress',
	#superclass : 'Object',
	#instVars : [
		'cache',
		'report',
		'random',
		'mutex',
		'counts',
		'invalidated',
		'clock'
	],
	#category : 'HTTPCache-Checks-Disk',
	#package : 'HTTPCache-Checks',
	#tag : 'Disk'
}

{ #category : 'instance creation' }
HTTPCacheStress class >> on: aFolder sizeLimit: bytes report: aFile [

	^ self new
		  on: aFolder sizeLimit: bytes report: aFile;
		  yourself
]

{ #category : 'making answers' }
HTTPCacheStress >> answer: aRequest [
	"One of three answers to a question whether something has changed is no."

	| fields seed size |
	fields := HTTPCacheFields new.
	fields add: 'Cache-Control' value: 'max-age=' , ((self next: 3) - 1 * 60) printString.
	((aRequest fields includes: 'If-None-Match') and: [ (self next: 3) = 1 ]) ifTrue: [
			self count: 'renewed'.
			^ HTTPCacheResponse status: 304 fields: fields body: nil ].
	seed := self next: 1000000.
	size := self next: ((self next: 4) = 1
			         ifTrue: [ 600000 ]
			         ifFalse: [ 20000 ]).
	fields
		add: 'ETag' value: ('"{1}"' format: { seed });
		add: 'X-Url' value: aRequest url;
		add: 'X-Seed' value: seed printString;
		add: 'X-Size' value: size printString;
		add: 'X-Made' value: clock microseconds printString.
	^ HTTPCacheResponse status: 200 fields: fields body: (HTTPCacheBytesBody on: (self contentOf: size seed: seed))
]

{ #category : 'running' }
HTTPCacheStress >> audit [
	"Read everything that is stored."

	self say: 'started'.
	cache store entries do: [ :entry |
			self check: [
					self
						check: entry content open upToEnd
						fields: entry fields
						at: entry url
						since: 0 ].
			self count: 'entries' ].
	self sayCounts
]

{ #category : 'checking' }
HTTPCacheStress >> check: aBlock [
	"A content that says that it is lost is counted: checks/disk/kill.mjs knows whether it damaged one. Another error is no wrong content, but nothing here should bring one either."

	[
		aBlock
			on: HTTPCacheLostContent
			do: [ :lost | self count: 'lost' ] ]
		on: Error
		do: [ :error |
				self say: ('broken error: {1} {2} in {3}' format: {
							 error class name.
							 error messageText.
							 error signalerContext }) ]
]

{ #category : 'checking' }
HTTPCacheStress >> check: bytes fields: someFields at: aUrl since: seconds [

	| seed size made |
	seed := (someFields at: 'X-Seed' ifAbsent: [ '0' ]) asInteger.
	size := (someFields at: 'X-Size' ifAbsent: [ '0' ]) asInteger.
	made := (someFields at: 'X-Made' ifAbsent: [ '0' ]) asInteger.
	(someFields at: 'X-Url' ifAbsent: [ '' ]) = aUrl ifFalse: [ self say: 'broken address: ' , aUrl ].
	bytes = (self contentOf: size seed: seed) ifFalse: [
			self say: ('broken content: {1} seed {2}, {3} bytes of {4}' format: {
						 aUrl.
						 seed.
						 bytes size.
						 size }) ].
	made < seconds ifTrue: [ self say: 'broken promise: from before it was invalidated, ' , aUrl ]
]

{ #category : 'making answers' }
HTTPCacheStress >> contentOf: size seed: seed [
	"Each part of 512 bytes begins with its place and with the seed, so that a part that is missing, or comes from another content, is seen."

	| bytes |
	bytes := ByteArray new: size withAll: seed \\ 256.
	1 to: size - 16 by: 512 do: [ :index |
			bytes
				unsignedLongAt: index put: seed bigEndian: true;
				unsignedLongAt: index + 4 put: index bigEndian: true ].
	^ bytes
]

{ #category : 'reporting' }
HTTPCacheStress >> count: aString [

	mutex critical: [ counts at: aString put: (counts at: aString ifAbsent: [ 0 ]) + 1 ]
]

{ #category : 'initialization' }
HTTPCacheStress >> initialize [

	super initialize.
	random := Random new.
	mutex := Mutex new.
	counts := OrderedDictionary new.
	invalidated := Dictionary new
]

{ #category : 'running' }
HTTPCacheStress >> invalidate: aUrl [
	"What was made before this moment is never given again. It is the moment before I ask: what another image asks for while I still wait for my answer can be new enough."

	| moment |
	moment := clock microseconds.
	(cache
		 execute: (HTTPCacheRequest method: 'POST' url: aUrl)
		 through: [ :request | HTTPCacheResponse status: 204 fields: HTTPCacheFields new body: nil ]) close.
	mutex critical: [ invalidated at: aUrl put: moment ].
	self count: 'invalidated'
]

{ #category : 'making answers' }
HTTPCacheStress >> next: anInteger [

	^ mutex critical: [ random nextInteger: anInteger ]
]

{ #category : 'initialization' }
HTTPCacheStress >> on: aFolder sizeLimit: bytes report: aFile [
	"The clock is fast, so that what killed images left is removed while the check runs."

	clock := HTTPCacheFastClock new.
	cache := HTTPCache onDisk: aFolder.
	cache
		sizeLimit: bytes;
		clock: clock.
	report := aFile
]

{ #category : 'running' }
HTTPCacheStress >> read: aUrl [

	| response since |
	since := mutex critical: [ invalidated at: aUrl ifAbsent: [ 0 ] ].
	response := cache execute: (HTTPCacheRequest method: 'GET' url: aUrl) through: [ :request | self answer: request ].
	self
		check: response contents
		fields: response fields
		at: aUrl
		since: since.
	self count: (response event decision usesStore
			 ifTrue: [ 'used' ]
			 ifFalse: [ 'fetched' ])
]

{ #category : 'running' }
HTTPCacheStress >> run: processes [
	"This process writes the report and does not come back."

	self say: 'started'.
	processes timesRepeat: [ [ [ self step ] repeat ] forkAt: Processor userBackgroundPriority named: 'stress of the HTTP cache' ].
	[
		200 milliSeconds wait.
		self sayCounts ] repeat
]

{ #category : 'reporting' }
HTTPCacheStress >> say: aString [

	mutex critical: [
			report writeStreamDo: [ :stream |
					stream
						setToEnd;
						nextPutAll: aString;
						lf ] ]
]

{ #category : 'reporting' }
HTTPCacheStress >> sayCounts [

	self say: (String streamContents: [ :stream |
				 stream nextPutAll: 'counts'.
				 counts keysAndValuesDo: [ :name :value |
						 stream
							 space;
							 nextPutAll: name;
							 nextPut: $=;
							 print: value ].
				 cache store lastFailure ifNotNil: [ :failure |
						 stream
							 nextPutAll: ' failure: ';
							 nextPutAll: failure ] ])
]

{ #category : 'running' }
HTTPCacheStress >> step [

	| choice url |
	choice := self next: 100.
	url := 'http://stress.example/' , (self next: 60) printString.
	self check: [
			choice = 1
				ifTrue: [ self invalidate: url ]
				ifFalse: [ self read: url ] ]
]
