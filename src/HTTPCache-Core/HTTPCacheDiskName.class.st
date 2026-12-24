"
I am the name of a file in a store on disk. A name says all that is needed to find an entry and to make room, so that no other file has to be read for that. It starts with the key, a digest of the address, and ends with a letter that says which of my subclasses it is.

	(HTTPCacheDiskName from: '0123.ab.1.1700000000000000.1700000000.-.e') blocks

Blocks are of 4096 bytes. A ticket is a time in microseconds, the other times are in seconds. A minus stands for no time.

The files of a key are in the directory that its first two characters name: see path. No file is renamed once it is there, because a listing can miss a file that is renamed at the same time.
"
Class {
	#name : 'HTTPCacheDiskName',
	#superclass : 'Object',
	#instVars : [
		'parts'
	],
	#category : 'HTTPCache-Core-Stores',
	#package : 'HTTPCache-Core',
	#tag : 'Stores'
}

{ #category : 'testing' }
HTTPCacheDiskName class >> accepts: someStrings [

	^ someStrings size = self partCount and: [
		  (someStrings allButFirst: self textCount) allSatisfy: [ :each | each = '-' or: [ HTTPCacheDirectives isNumber: each ] ] ]
]

{ #category : 'accessing' }
HTTPCacheDiskName class >> blocksFor: bytes [
	"Answer how many blocks of 4096 bytes a file of this size takes."

	^ bytes + 4095 // 4096
]

{ #category : 'instance creation' }
HTTPCacheDiskName class >> from: aString [
	"Answer nil for a file that is none of a store."

	| parts |
	parts := aString splitOn: $..
	^ self subclasses
		  detect: [ :each | each suffix = parts last and: [ each accepts: parts allButLast ] ]
		  ifFound: [ :kind | kind parts: parts allButLast ]
		  ifNone: [ nil ]
]

{ #category : 'accessing' }
HTTPCacheDiskName class >> partCount [

	^ self subclassResponsibility
]

{ #category : 'instance creation' }
HTTPCacheDiskName class >> parts: someStrings [

	^ self new
		  parts: someStrings;
		  yourself
]

{ #category : 'accessing' }
HTTPCacheDiskName class >> suffix [

	^ self subclassResponsibility
]

{ #category : 'accessing' }
HTTPCacheDiskName class >> textCount [
	"Answer how many parts are no numbers: the key and the id."

	^ 2
]

{ #category : 'accessing' }
HTTPCacheDiskName >> blocks [

	^ parts third asInteger
]

{ #category : 'accessing' }
HTTPCacheDiskName >> id [

	^ parts second
]

{ #category : 'testing' }
HTTPCacheDiskName >> isHead [

	^ false
]

{ #category : 'testing' }
HTTPCacheDiskName >> isMark [

	^ false
]

{ #category : 'testing' }
HTTPCacheDiskName >> isUse [

	^ false
]

{ #category : 'accessing' }
HTTPCacheDiskName >> key [

	^ parts first
]

{ #category : 'initialization' }
HTTPCacheDiskName >> parts: someStrings [

	parts := someStrings
]

{ #category : 'accessing' }
HTTPCacheDiskName >> path [
	"Answer where I am in the folder."

	^ '/' join: {
			  (self key first: 2).
			  self text }
]

{ #category : 'printing' }
HTTPCacheDiskName >> printOn: aStream [

	aStream nextPutAll: self text
]

{ #category : 'accessing' }
HTTPCacheDiskName >> text [

	^ '.' join: (parts copyWith: self class suffix)
]

{ #category : 'accessing' }
HTTPCacheDiskName >> time [

	^ parts fourth asInteger
]
