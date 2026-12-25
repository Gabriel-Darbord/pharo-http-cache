"
I name an empty file that says when an entry was used: key.id.0.time.u
"
Class {
	#name : 'HTTPCacheUseName',
	#superclass : 'HTTPCacheDiskName',
	#category : 'HTTPCache-Core-Stores',
	#package : 'HTTPCache-Core',
	#tag : 'Stores'
}

{ #category : 'instance creation' }
HTTPCacheUseName class >> key: aKey id: anId time: seconds [

	^ self parts: {
			  aKey.
			  anId.
			  '0'.
			  seconds printString }
]

{ #category : 'accessing' }
HTTPCacheUseName class >> partCount [

	^ 4
]

{ #category : 'accessing' }
HTTPCacheUseName class >> suffix [

	^ 'u'
]

{ #category : 'testing' }
HTTPCacheUseName >> isUse [

	^ true
]
