"
I am a content in a file, with a checksum for each block of it. A part is read without reading what is before it, and is still checked.

My brokenAction is run when a block is not what was written: the store then removes the entry.
"
Class {
	#name : 'HTTPCacheFileContent',
	#superclass : 'HTTPCacheContent',
	#instVars : [
		'folder',
		'name',
		'size',
		'checksums',
		'brokenAction'
	],
	#category : 'HTTPCache-Core-Bodies',
	#package : 'HTTPCache-Core',
	#tag : 'Bodies'
}

{ #category : 'accessing' }
HTTPCacheFileContent class >> blockSize [
	"Answer how many bytes have one checksum."

	^ 262144
]

{ #category : 'accessing' }
HTTPCacheFileContent class >> checksumOf: aByteArray [
	"CRC-32: it finds what a disk lost, and is no protection against somebody who can write in the folder."

	^ (ZipWriteStream
		   updateCrc: 16rFFFFFFFF
		   from: 1
		   to: aByteArray size
		   in: aByteArray) bitXor: 16rFFFFFFFF
]

{ #category : 'instance creation' }
HTTPCacheFileContent class >> folder: aFolder name: aString size: bytes checksums: someIntegers [

	^ self new
		  folder: aFolder
		  name: aString
		  size: bytes
		  checksums: someIntegers;
		  yourself
]

{ #category : 'reading' }
HTTPCacheFileContent >> block: anInteger from: aStream [
	"Answer a block of my bytes, counted from 0, when it is what was written."

	| start block |
	start := anInteger * self class blockSize.
	aStream position: start.
	block := aStream next: (size - start min: self class blockSize).
	(self class checksumOf: block) = (checksums at: anInteger + 1) ifTrue: [ ^ block ].
	self broken.
	^ HTTPCacheIncomplete signal: 'The file is not what was written'
]

{ #category : 'reading' }
HTTPCacheFileContent >> broken [

	brokenAction ifNotNil: [ brokenAction value ]
]

{ #category : 'accessing' }
HTTPCacheFileContent >> brokenAction: aBlock [

	brokenAction := aBlock
]

{ #category : 'accessing' }
HTTPCacheFileContent >> checksums [

	^ checksums
]

{ #category : 'initialization' }
HTTPCacheFileContent >> folder: aFolder name: aString size: bytes checksums: someIntegers [

	folder := aFolder.
	name := aString.
	size := bytes.
	checksums := someIntegers
]

{ #category : 'testing' }
HTTPCacheFileContent >> isInline [

	^ false
]

{ #category : 'private' }
HTTPCacheFileContent >> lost: aString [

	self broken.
	^ HTTPCacheLostContent signal: aString
]

{ #category : 'accessing' }
HTTPCacheFileContent >> name [
	"Answer where my file is in the folder."

	^ name
]

{ #category : 'opening' }
HTTPCacheFileContent >> openFrom: firstIndex to: lastIndex [
	"The first block is read now. So a file that is gone or broken is an HTTPCacheLostContent before anything is given of it."

	| stream body |
	stream := (folder openForRead: name) ifNil: [ ^ self lost: 'The file is not there' ].
	body := HTTPCacheFileBody
		        on: self
		        stream: stream
		        from: firstIndex
		        to: lastIndex.
	^ [ body openFirstBlock ]
		  on: HTTPCacheIncomplete
		  do: [ :error |
				  body close.
				  self lost: error messageText ]
]

{ #category : 'accessing' }
HTTPCacheFileContent >> size [

	^ size
]
