"
I test what only a store on disk does: what is left by a killed image, two images in one folder, and the names of the files.
"
Class {
	#name : 'HTTPCacheDiskStoreTest',
	#superclass : 'HTTPCacheOnDiskTest',
	#category : 'HTTPCache-Tests-Stores',
	#package : 'HTTPCache-Tests',
	#tag : 'Stores'
}

{ #category : 'testing' }
HTTPCacheDiskStoreTest class >> shouldInheritSelectors [

	^ false
]

{ #category : 'running' }
HTTPCacheDiskStoreTest >> add: aSize for: aString [

	| writer |
	writer := self writerOn: self store url: aString.
	self write: (String new: aSize withAll: $a) to: writer.
	writer commit
]

{ #category : 'running' }
HTTPCacheDiskStoreTest >> anotherStore [
	"Answer a store as another image has it."

	^ (HTTPCacheDiskStore on: folder)
		  clock: clock;
		  sizeLimit: self store sizeLimit;
		  yourself
]

{ #category : 'running' }
HTTPCacheDiskStoreTest >> entryFor: aString [

	^ HTTPCacheEntry new
		  id: HTTPCacheEntry newId;
		  url: aString;
		  status: 200;
		  reason: 'OK';
		  requestTime: clock now;
		  responseTime: clock now;
		  selectors: #(  );
		  fields: HTTPCacheFields new;
		  yourself
]

{ #category : 'running' }
HTTPCacheDiskStoreTest >> filesIn: aDirectoryName [

	| directory |
	directory := folder / 'private-1' / aDirectoryName.
	^ directory exists
		  ifTrue: [ directory allFiles ]
		  ifFalse: [ #(  ) ]
]

{ #category : 'running' }
HTTPCacheDiskStoreTest >> filesWithSuffix: aString [

	^ folder allFiles select: [ :each | each basename endsWith: aString ]
]

{ #category : 'running' }
HTTPCacheDiskStoreTest >> store [

	^ cache store
]

{ #category : 'tests' }
HTTPCacheDiskStoreTest >> testBrokenHeadIsNoEntry [
	"Any byte that changes and any end that is missing is found."

	| entry bytes |
	entry := self entryFor: 'http://example.org/'.
	entry content: (HTTPCacheBytesContent on: 'hello' asByteArray).
	bytes := HTTPCacheDiskHead bytesFor: entry.
	1 to: bytes size do: [ :index |
			| broken |
			broken := bytes copy.
			broken at: index put: ((broken at: index) bitXor: 1).
			self assert: (HTTPCacheDiskHead entryFrom: broken in: nil) isNil.
			self assert: (HTTPCacheDiskHead entryFrom: (bytes first: index - 1) in: nil) isNil ]
]

{ #category : 'tests' }
HTTPCacheDiskStoreTest >> testContentWithoutHeadIsRemoved [

	self add: 100000 for: 'http://example.org/'.
	(self filesWithSuffix: '.e') first delete.
	self assertEmpty: self store entries.
	self assert: self store usedSize > 100000.
	clock advance: 400.
	self assert: self store usedSize equals: 0
]

{ #category : 'tests' }
HTTPCacheDiskStoreTest >> testEntryIsReadAsItWasWritten [

	| accented entry read |
	accented := (Character value: 233) asString.
	entry := self entryFor: 'http://example.org/' , accented.
	entry
		reason: '';
		unusableAfter: 5;
		range: (HTTPCacheRange first: 2 last: 6 total: 10);
		fields: (HTTPCacheFields withAll: {
						 ('X-A' -> (accented , ': 1')).
						 ('x-a' -> '').
						 ('Set-Cookie' -> 'a=b') });
		selectors: { (HTTPCacheSelector fieldName: 'accept' digest: 'abc') };
		content: (HTTPCacheBytesContent on: #[ 10 10 13 0 255 ]).
	read := HTTPCacheDiskHead entryFrom: (HTTPCacheDiskHead bytesFor: entry) in: nil.
	#( #url #id #status #reason #requestTime #responseTime #unusableAfter #range #fields ) do: [ :each |
		self assert: (read perform: each) equals: (entry perform: each) ].
	self assert: read selectors first digest equals: 'abc'.
	self assert: read content bytes equals: #[ 10 10 13 0 255 ]
]

{ #category : 'tests' }
HTTPCacheDiskStoreTest >> testInvalidationReachesAnotherImage [
	"One image asks, another one changes the page, and only then the old answer comes."

	| writer |
	writer := self writerOn: self store url: 'http://example.org/'.
	self write: 'old' to: writer.
	self anotherStore invalidate: 'http://example.org/'.
	writer commit.
	self assertEmpty: self store entries.
	self add: 5 for: 'http://example.org/'.
	self assert: self store entries size equals: 1
]

{ #category : 'tests' }
HTTPCacheDiskStoreTest >> testMarksAreRemovedInTheEnd [

	self store invalidate: 'http://example.org/'.
	self store invalidate: 'http://example.org/'.
	self assert: (self filesWithSuffix: '.x') size equals: 1.
	clock advance: 10000.
	self store usedSize.
	self assertEmpty: (self filesWithSuffix: '.x')
]

{ #category : 'tests' }
HTTPCacheDiskStoreTest >> testNames [

	| name |
	name := HTTPCacheHeadName
		        key: 'abcd'
		        id: 'x'
		        blocks: 3
		        time: 5
		        ticket: 7
		        unusableAfter: nil.
	self assert: name path equals: 'ab/abcd.x.3.5.7.-.e'.
	name := HTTPCacheDiskName from: name text.
	self assert: name isHead.
	self assert: name blocks equals: 3.
	self assert: name ticket equals: 7.
	self assert: name unusableAfter isNil.
	#( '' '.DS_Store' 'abcd.x.3.5.e' 'abcd.x.a.5.7.-.e' 'abcd.x.3.5.7.-.z' ) do: [ :each |
		self assert: (HTTPCacheDiskName from: each) isNil ]
]

{ #category : 'tests' }
HTTPCacheDiskStoreTest >> testNothingIsLeftInTheTemporaryDirectory [

	| writer |
	self add: 10 for: 'http://example.org/small'.
	self add: 600000 for: 'http://example.org/large'.
	writer := self writerOn: self store url: 'http://example.org/abandoned'.
	self write: (String new: 600000) to: writer.
	self denyEmpty: (self filesIn: 't').
	writer abandon.
	self assertEmpty: (self filesIn: 't').
	self assert: self store entries size equals: 2
]

{ #category : 'tests' }
HTTPCacheDiskStoreTest >> testSlowWriterIsNotTakenForKilled [

	| writer |
	writer := self writerOn: self store url: 'http://example.org/'.
	10 timesRepeat: [
			self write: (String new: 300000) to: writer.
			clock advance: 100.
			self anotherStore usedSize ].
	writer commit.
	self assert: self store entries size equals: 1
]

{ #category : 'tests' }
HTTPCacheDiskStoreTest >> testTagForBackups [

	self add: 1 for: 'http://example.org/'.
	self assert: ((folder / 'private-1' / 'CACHEDIR.TAG') contents beginsWith: 'Signature: 8a477f597d28d172789f06886806bc55')
]

{ #category : 'tests' }
HTTPCacheDiskStoreTest >> testTicketsGrow [

	| tickets |
	tickets := (1 to: 100) collect: [ :each |
			           each = 50 ifTrue: [ clock advance: -1000 ].
			           self store ticket ].
	self assert: tickets asSet size equals: 100.
	self assert: tickets isSorted
]

{ #category : 'tests' }
HTTPCacheDiskStoreTest >> testTooOldTicketIsNotKept [

	| writer |
	writer := self writerOn: self store url: 'http://example.org/'.
	clock advance: 4000.
	writer commit.
	self assertEmpty: self store entries
]

{ #category : 'tests' }
HTTPCacheDiskStoreTest >> testTwoStoresStayUnderOneLimit [
	"Two images write at the same time. What both have reserved counts for each."

	| other writers |
	self store sizeLimit: 2000000.
	other := self anotherStore.
	writers := (1 to: 20) collect: [ :index |
			           | writer |
			           writer := self
				                     writerOn: (index odd
						                      ifTrue: [ self store ]
						                      ifFalse: [ other ])
				                     url: 'http://example.org/' , index printString.
			           self write: (String new: 300000) to: writer.
			           writer ].
	self assert: self anotherStore usedSize <= 2000000.
	writers do: [ :each |
			each commit.
			self assert: self anotherStore usedSize <= 2000000 ].
	self assert: self store entries size > 2.
	self assert: (folder allFiles inject: 0 into: [ :sum :each | sum + each size ]) <= 2000000
]

{ #category : 'tests' }
HTTPCacheDiskStoreTest >> testUsedEntryStays [

	self store sizeLimit: 200000.
	1 to: 4 do: [ :each |
			self add: 40000 for: 'http://example.org/' , each printString.
			clock advance: 100 ].
	self store noteUseOf: (self store entriesFor: 'http://example.org/1') first.
	self add: 40000 for: 'http://example.org/5'.
	self denyEmpty: (self store entriesFor: 'http://example.org/1').
	self assertEmpty: (self store entriesFor: 'http://example.org/2')
]

{ #category : 'tests' }
HTTPCacheDiskStoreTest >> testValueWithALineEndIsNotWritten [
	"The fields never have one, but a program can give any reason."

	| writer |
	writer := self writerOn: self store url: 'http://example.org/'.
	writer entry reason: 'a' , String crlf , 'Y: b'.
	writer commit.
	self assertEmpty: self store entries.
	self assertEmpty: (self filesIn: 't')
]

{ #category : 'tests' }
HTTPCacheDiskStoreTest >> testVariantsHaveALimit [

	1 to: self store variantLimit + 10 do: [ :each |
			(self store writerFor: (self entryFor: 'http://example.org/') ticket: self store ticket superseding: [ :old | false ]) commit.
			clock advance: 1 ].
	self assert: self store entries size equals: self store variantLimit
]

{ #category : 'tests' }
HTTPCacheDiskStoreTest >> testWhatAKilledImageLeftIsRemoved [
	"One image writes and stops. Its files count until nobody can be writing them any more."

	| writer |
	writer := self writerOn: self anotherStore url: 'http://example.org/'.
	self write: (String new: 600000) to: writer.
	self assert: self store usedSize >= 600000.
	clock advance: 200.
	self assert: self store usedSize >= 600000.
	clock advance: 200.
	self assert: self store usedSize equals: 0.
	self assertEmpty: (self filesIn: 't').
	writer commit.
	self assertEmpty: self store entries.
	self assertEmpty: (self filesIn: 't')
]

{ #category : 'running' }
HTTPCacheDiskStoreTest >> write: aString to: aWriter [

	aWriter next: aString size putAll: aString asByteArray startingAt: 1
]

{ #category : 'running' }
HTTPCacheDiskStoreTest >> writerOn: aStore url: aString [

	^ aStore writerFor: (self entryFor: aString) ticket: aStore ticket superseding: [ :old | true ]
]
