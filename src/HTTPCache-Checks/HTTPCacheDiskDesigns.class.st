"
I compare two designs for the disk, by time and by what is left when something of the disk is lost: one or two files for each entry (HTTPCacheFolderDesign, the store of the cache), and one journal for each image (HTTPCacheJournalDesign).

	HTTPCacheDiskDesigns report

docs/disk.md says what follows from it.
"
Class {
	#name : 'HTTPCacheDiskDesigns',
	#superclass : 'Object',
	#instVars : [
		'folder',
		'design',
		'contents',
		'random',
		'stream'
	],
	#category : 'HTTPCache-Checks-Disk',
	#package : 'HTTPCache-Checks',
	#tag : 'Disk'
}

{ #category : 'running' }
HTTPCacheDiskDesigns class >> report [
	"Answer a text with the times and the losses."

	^ self new report
]

{ #category : 'private' }
HTTPCacheDiskDesigns >> add: aUrl [

	design
		add: (HTTPCacheEntry new
				 id: HTTPCacheEntry newId;
				 url: aUrl;
				 status: 200;
				 reason: 'OK';
				 requestTime: 1000000000;
				 responseTime: 1000000000;
				 selectors: #(  );
				 fields: (HTTPCacheFields withAll: {
								  ('Cache-Control' -> 'max-age=60').
								  ('ETag' -> '"abc"') });
				 yourself)
		content: (contents atRandom: random)
]

{ #category : 'private' }
HTTPCacheDiskDesigns >> compare: count of: bytes [

	| texts |
	contents := (1 to: 4) collect: [ :each | (1 to: bytes) collect: [ :index | (random nextInteger: 256) - 1 ] as: ByteArray ].
	texts := {
		         HTTPCacheFolderDesign.
		         HTTPCacheJournalDesign } collect: [ :each | self measure: each new count: count of: bytes ].
	stream
		print: count;
		nextPutAll: ' entries of ';
		print: bytes // 1024;
		nextPutAll: ' KB';
		lf.
	texts do: [ :each | stream nextPutAll: each ]
]

{ #category : 'private' }
HTTPCacheDiskDesigns >> damage: aPath resolve: aCopy [
	"A file system that loses power can leave a block of zeros."

	| bytes index file |
	bytes := (aCopy resolve: aPath) binaryReadStreamDo: [ :input | input upToEnd ].
	index := (random nextInteger: bytes size) - 1 // 4096 * 4096 + 1.
	bytes atAll: (index to: (index + 4095 min: bytes size)) put: 0.
	file := folder resolve: aPath.
	file ensureDelete.
	file binaryWriteStreamDo: [ :output | output nextPutAll: bytes ]
]

{ #category : 'private' }
HTTPCacheDiskDesigns >> damageOn: out of: count [
	"Lose one block of what is on disk, many times at another place, and count each time what cannot be read any more. A copy brings back what was there."

	| losses names copy |
	names := design files collect: [ :each | each relativeTo: folder ].
	copy := FileReference newTempFilePrefix: 'http-cache-' suffix: ''.
	folder copyAllTo: copy.
	losses := [
		          (1 to: 10) collect: [ :try |
				          | name |
				          name := names atRandom: random.
				          self damage: name resolve: copy.
				          (self lostOf: count) in: [ :lost |
						          (folder resolve: name) ensureDelete.
						          self restore: names from: copy.
						          lost ] ] ] ensure: [ copy ensureDeleteAll ].
	out
		nextPutAll: 'one block lost: ';
		nextPutAll: (losses average printShowingDecimalPlaces: 1);
		nextPutAll: ' entries lost, ';
		print: losses max;
		nextPutAll: ' at most, '
]

{ #category : 'initialization' }
HTTPCacheDiskDesigns >> initialize [

	super initialize.
	random := Random seed: 1
]

{ #category : 'private' }
HTTPCacheDiskDesigns >> isReadable: aUrl [
	"A wrong content is an error here, and not only a loss."

	^ [
		  (design entryFor: aUrl) ifNil: [ false ] ifNotNil: [
				  self read: aUrl.
				  true ] ]
		  on: HTTPCacheLostContent
		  do: [ false ]
]

{ #category : 'private' }
HTTPCacheDiskDesigns >> lostOf: count [

	design start.
	^ [ (1 to: count) count: [ :each | (self isReadable: (self urlOf: each)) not ] ] ensure: [ design stop ]
]

{ #category : 'private' }
HTTPCacheDiskDesigns >> measure: aDesign count: count of: bytes [
	"The limit holds all entries at first. Then as many are added again under a third of it."

	design := aDesign.
	folder := FileReference newTempFilePrefix: 'http-cache-' suffix: ''.
	^ [ self measure: count limit: bytes + 4096 * count * 3 ] ensure: [ folder ensureDeleteAll ]
]

{ #category : 'private' }
HTTPCacheDiskDesigns >> measure: count limit: limit [

	^ String streamContents: [ :out |
			  out nextPutAll: (design name padRightTo: 10).
			  self measureUseOf: count limit: limit on: out.
			  self damageOn: out of: count.
			  self measureFull: count limit: limit // 3 on: out ]
]

{ #category : 'private' }
HTTPCacheDiskDesigns >> measureFull: count limit: limit on: out [

	design in: folder limit: limit.
	self
		time: 'write when full'
		of: count
		on: out
		do: [ count + 1 to: count * 2 do: [ :each | self add: (self urlOf: each) ] ].
	out
		print: design count;
		nextPutAll: ' entries stay';
		lf.
	design stop
]

{ #category : 'private' }
HTTPCacheDiskDesigns >> measureUseOf: count limit: limit on: out [

	| urls |
	urls := (1 to: count) collect: [ :each | self urlOf: each ].
	design in: folder limit: limit.
	self
		time: 'write'
		of: count
		on: out
		do: [ urls do: [ :each | self add: each ] ].
	self
		time: 'read'
		of: count
		on: out
		do: [ urls do: [ :each | self read: each ] ].
	self
		time: 'renew'
		of: count
		on: out
		do: [ urls do: [ :each | design renew: each ] ].
	design stop.
	self
		time: 'start'
		of: 1
		on: out
		do: [
				design start.
				self read: urls first ].
	design stop
]

{ #category : 'private' }
HTTPCacheDiskDesigns >> read: aUrl [

	(contents includes: (design entryFor: aUrl) content open upToEnd) ifFalse: [ self error: 'This is not what was written' ]
]

{ #category : 'running' }
HTTPCacheDiskDesigns >> report [

	^ String streamContents: [ :aStream |
			  stream := aStream.
			  self
				  compare: 1000 of: 4 * 1024;
				  compare: 30 of: 1024 * 1024 ]
]

{ #category : 'private' }
HTTPCacheDiskDesigns >> restore: names from: aCopy [

	names do: [ :each |
			| file |
			file := folder resolve: each.
			file exists ifFalse: [ (aCopy resolve: each) copyTo: file ] ]
]

{ #category : 'private' }
HTTPCacheDiskDesigns >> time: aString of: count on: out do: aBlock [
	"Each time is for one entry. The garbage of the step before is not counted."

	| clock start |
	Smalltalk garbageCollect.
	clock := HTTPCacheClock new.
	start := clock microseconds.
	aBlock value.
	out
		nextPutAll: aString;
		space;
		nextPutAll: (clock microseconds - start / 1000 / count printShowingDecimalPlaces: 2);
		nextPutAll: ' ms, '
]

{ #category : 'private' }
HTTPCacheDiskDesigns >> urlOf: anInteger [

	^ 'http://example.org/' , anInteger printString
]
