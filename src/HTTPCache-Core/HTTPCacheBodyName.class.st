"
I name the file with a content that is too large for the head: key.id.blocks.time.b
"
Class {
	#name : 'HTTPCacheBodyName',
	#superclass : 'HTTPCacheDiskName',
	#category : 'HTTPCache-Core-Stores',
	#package : 'HTTPCache-Core',
	#tag : 'Stores'
}

{ #category : 'instance creation' }
HTTPCacheBodyName class >> key: aKey id: anId blocks: anInteger time: seconds [

	^ self parts: {
			  aKey.
			  anId.
			  anInteger printString.
			  seconds printString }
]

{ #category : 'accessing' }
HTTPCacheBodyName class >> partCount [

	^ 4
]

{ #category : 'accessing' }
HTTPCacheBodyName class >> suffix [

	^ 'b'
]
