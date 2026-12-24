"
I turn an entry into the bytes of its head file and back. The file is text that can be read: a line with the version and a checksum of all that follows, what the cache knows of the entry, an empty line, the fields of the answer, an empty line, and the content when it is small.

	HTTPCacheDiskHead bytesFor: anEntry.
	HTTPCacheDiskHead entryFrom: bytes in: aFolder

What is not whole, or is of another version, is read as nil.
"
Class {
	#name : 'HTTPCacheDiskHead',
	#superclass : 'Object',
	#instVars : [
		'entry',
		'folder'
	],
	#category : 'HTTPCache-Core-Stores',
	#package : 'HTTPCache-Core',
	#tag : 'Stores'
}

{ #category : 'writing' }
HTTPCacheDiskHead class >> bytesFor: anEntry [

	^ self new bytesFor: anEntry
]

{ #category : 'reading' }
HTTPCacheDiskHead class >> entryFrom: aByteArray in: aFolder [
	"Answer nil when these are not the bytes that were written."

	^ self new readEntryFrom: aByteArray in: aFolder
]

{ #category : 'accessing' }
HTTPCacheDiskHead class >> versionLine [

	^ 'HTTPCache 1 '
]

{ #category : 'writing' }
HTTPCacheDiskHead >> bytesFor: anEntry [

	| text content |
	entry := anEntry.
	text := (String streamContents: [ :stream |
			         self writeKnownOn: stream.
			         stream lf.
			         entry fields namesAndValuesDo: [ :name :value | self write: name value: value on: stream ].
			         stream lf ]) utf8Encoded.
	content := entry content isInline
		           ifTrue: [ text , entry content bytes ]
		           ifFalse: [ text ].
	^ (String streamContents: [ :stream |
			   stream nextPutAll: self class versionLine.
			   (HTTPCacheFileContent checksumOf: content)
				   printOn: stream
				   base: 16
				   length: 8
				   padded: true.
			   stream lf ]) utf8Encoded , content
]

{ #category : 'reading' }
HTTPCacheDiskHead >> checksumIn: aByteArray [
	"The line is not known to be good yet."

	| line version |
	version := self class versionLine.
	aByteArray size = (version size + 8) ifFalse: [ ^ nil ].
	line := aByteArray asString.
	(line beginsWith: version) ifFalse: [ ^ nil ].
	^ Integer readFrom: (line allButFirst: version size) base: 16
]

{ #category : 'reading' }
HTTPCacheDiskHead >> readEntryFrom: aByteArray in: aFolder [

	| input checksum rest |
	folder := aFolder.
	input := aByteArray readStream.
	checksum := self checksumIn: (input upTo: 10).
	rest := input upToEnd.
	checksum = (HTTPCacheFileContent checksumOf: rest) ifFalse: [ ^ nil ].
	entry := HTTPCacheEntry new.
	self readKnownFrom: (input := rest readStream).
	entry fields: (self readFieldsFrom: input).
	entry content ifNil: [ entry content: (HTTPCacheBytesContent on: input upToEnd) ].
	^ entry
]

{ #category : 'reading' }
HTTPCacheDiskHead >> readFieldsFrom: aBinaryStream [

	| fields |
	fields := HTTPCacheFields new.
	self readLinesFrom: aBinaryStream do: [ :name :value | fields add: name value: value ].
	^ fields
]

{ #category : 'reading' }
HTTPCacheDiskHead >> readKnownFrom: aBinaryStream [

	| known selectors checksums |
	known := Dictionary new.
	selectors := OrderedCollection new.
	checksums := OrderedCollection new.
	self readLinesFrom: aBinaryStream do: [ :name :value |
			name
				caseOf: {
						([ 'select' ] -> [ selectors add: (HTTPCacheSelector fieldName: (value copyUpTo: $ ) digest: (value copyAfter: $ )) ]).
						([ 'block' ] -> [ checksums add: value asInteger ]) }
				otherwise: [ known at: name put: value ] ].
	entry
		url: (known at: 'url');
		id: (known at: 'id');
		status: (known at: 'status') asInteger;
		reason: (known at: 'reason');
		requestTime: (known at: 'requestTime') asInteger;
		responseTime: (known at: 'responseTime') asInteger;
		unusableAfter: (known at: 'unusableAfter' ifPresent: [ :value | value asInteger ] ifAbsent: [ nil ]);
		range: (known at: 'range' ifPresent: [ :value | HTTPCacheRange fromContentRange: value ] ifAbsent: [ nil ]);
		selectors: selectors asArray.
	known at: 'file' ifPresent: [ :name |
			entry content: (HTTPCacheFileContent
					 folder: folder
					 name: name
					 size: (known at: 'size') asInteger
					 checksums: checksums asArray) ]
]

{ #category : 'reading' }
HTTPCacheDiskHead >> readLinesFrom: aBinaryStream do: aBlock [
	"Give the name and the value of each line, up to the empty one."

	| line colon |
	[ (line := (aBinaryStream upTo: 10) utf8Decoded) isEmpty ] whileFalse: [
			colon := line indexOf: $:.
			aBlock value: (line first: colon - 1) value: (line allButFirst: colon + 1) ]
]

{ #category : 'writing' }
HTTPCacheDiskHead >> write: aName value: aString on: aStream [

	(aString includesAny: String crlf) ifTrue: [ ^ self error: 'A value of one line was expected' ].
	aStream
		nextPutAll: aName;
		nextPutAll: ': ';
		nextPutAll: aString;
		lf
]

{ #category : 'writing' }
HTTPCacheDiskHead >> writeFileOn: aStream [

	self
		write: 'file' value: entry content name on: aStream;
		write: 'size' value: entry content size printString on: aStream.
	entry content checksums do: [ :each | self write: 'block' value: each printString on: aStream ]
]

{ #category : 'writing' }
HTTPCacheDiskHead >> writeKnownOn: aStream [

	self
		write: 'url' value: entry url on: aStream;
		write: 'id' value: entry id on: aStream;
		write: 'status' value: entry status printString on: aStream;
		write: 'reason' value: (entry reason ifNil: [ '' ]) on: aStream;
		write: 'requestTime' value: entry requestTime printString on: aStream;
		write: 'responseTime' value: entry responseTime printString on: aStream.
	entry unusableAfter ifNotNil: [ :seconds | self write: 'unusableAfter' value: seconds printString on: aStream ].
	entry range ifNotNil: [ :range | self write: 'range' value: range printString on: aStream ].
	entry selectors do: [ :each | self write: 'select' value: (each fieldName , ' ') , each digest on: aStream ].
	entry content isInline ifFalse: [ self writeFileOn: aStream ]
]
