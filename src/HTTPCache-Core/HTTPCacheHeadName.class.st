"
I name the file with the fields of an entry: key.id.blocks.time.ticket.unusableAfter.e
"
Class {
	#name : 'HTTPCacheHeadName',
	#superclass : 'HTTPCacheDiskName',
	#category : 'HTTPCache-Core-Stores',
	#package : 'HTTPCache-Core',
	#tag : 'Stores'
}

{ #category : 'instance creation' }
HTTPCacheHeadName class >> key: aKey id: anId blocks: anInteger time: seconds ticket: microseconds unusableAfter: secondsOrNil [

	^ self parts: {
			  aKey.
			  anId.
			  anInteger printString.
			  seconds printString.
			  microseconds printString.
			  (secondsOrNil ifNil: [ '-' ] ifNotNil: [ secondsOrNil printString ]) }
]

{ #category : 'accessing' }
HTTPCacheHeadName class >> partCount [

	^ 6
]

{ #category : 'accessing' }
HTTPCacheHeadName class >> suffix [

	^ 'e'
]

{ #category : 'testing' }
HTTPCacheHeadName >> isHead [

	^ true
]

{ #category : 'accessing' }
HTTPCacheHeadName >> ticket [

	^ parts fifth asInteger
]

{ #category : 'accessing' }
HTTPCacheHeadName >> unusableAfter [

	^ parts last asInteger
]
