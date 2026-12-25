"
I am a folder on disk with the few operations that a store needs, by names relative to me such as 'ab/file'. What is not there is answered as nil or false and is no error: another image can remove any file at any time.

	folder := HTTPCacheFolder on: 'cache' asFileReference.
	folder write: 'hello' utf8Encoded to: 't/new'.
	folder rename: 't/new' to: 'ab/file'.
	folder namesIn: 'ab'

A rename replaces what has the new name, in one step: a reader sees the old file or the new one, whole.
"
Class {
	#name : 'HTTPCacheFolder',
	#superclass : 'Object',
	#instVars : [
		'path'
	],
	#category : 'HTTPCache-Core-Stores',
	#package : 'HTTPCache-Core',
	#tag : 'Stores'
}

{ #category : 'instance creation' }
HTTPCacheFolder class >> on: aFileReference [

	^ self new
		  on: aFileReference;
		  yourself
]

{ #category : 'operations' }
HTTPCacheFolder >> bytesOf: aName [
	"Answer the whole file, or nil when it is not there."

	^ (self openForRead: aName) ifNotNil: [ :stream | [ stream upToEnd ] ensure: [ stream close ] ]
]

{ #category : 'operations' }
HTTPCacheFolder >> delete: aName [
	"Answer whether it was me who removed it."

	^ (File primDeleteFile: (self fullNameOf: aName) utf8Encoded) isNotNil
]

{ #category : 'operations' }
HTTPCacheFolder >> ensureDirectory: aDirectoryName [

	File createDirectory: (self fullNameOf: aDirectoryName) utf8Encoded
]

{ #category : 'operations' }
HTTPCacheFolder >> ensurePrivate [
	"Make me, readable for the owner only where the system knows such rights. My parents are made with the usual rights. Another image can make them at the same time, so one that exists is no error; when I am still not there, the next line fails."

	path asFileReference path withParents do: [ :each | File createDirectory: each pathString utf8Encoded ].
	OSPlatform current isWindows ifFalse: [ File file: path posixPermissions: 8r700 ]
]

{ #category : 'private' }
HTTPCacheFolder >> fullNameOf: aName [

	^ path , '/' , aName
]

{ #category : 'operations' }
HTTPCacheFolder >> includes: aName [

	^ File exists: (self fullNameOf: aName)
]

{ #category : 'operations' }
HTTPCacheFolder >> isGone: aName [
	"Remove it, and answer whether it is not there any more. Windows does not remove a file that is open."

	^ (self delete: aName) or: [ (self includes: aName) not ]
]

{ #category : 'operations' }
HTTPCacheFolder >> namesIn: aDirectoryName [
	"Answer the names of the files in a directory of mine, none when it is not there. Pharo 13 has no common superclass for the two errors."

	^ [ FileSystem disk childNamesAt: (self fullNameOf: aDirectoryName) asFileReference path ]
		  on: FileException , DirectoryDoesNotExist
		  do: [ :error | error return: #(  ) ]
]

{ #category : 'initialization' }
HTTPCacheFolder >> on: aFileReference [

	path := aFileReference asFileReference asAbsolute pathString withoutSuffix: '/'
]

{ #category : 'operations' }
HTTPCacheFolder >> openForRead: aName [
	"Answer a binary stream, or nil when the file is not there."

	^ [ (File named: (self fullNameOf: aName)) openForRead ]
		  on: FileException
		  do: [ :error | error return: nil ]
]

{ #category : 'operations' }
HTTPCacheFolder >> openForWrite: aName [

	^ (File named: (self fullNameOf: aName)) openForWrite
]

{ #category : 'accessing' }
HTTPCacheFolder >> path [

	^ path
]

{ #category : 'printing' }
HTTPCacheFolder >> printOn: aStream [

	aStream nextPutAll: path
]

{ #category : 'operations' }
HTTPCacheFolder >> rename: aName to: aNewName [
	"Answer whether it was there and has its new name."

	^ (File rename: (self fullNameOf: aName) utf8Encoded to: (self fullNameOf: aNewName) utf8Encoded) isNotNil
]

{ #category : 'operations' }
HTTPCacheFolder >> write: aByteArray to: aName [

	| stream |
	stream := self openForWrite: aName.
	[ stream nextPutAll: aByteArray ] ensure: [ stream close ]
]
