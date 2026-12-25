"
I name an empty file that says when an address was invalidated: key.ticket.x
"
Class {
	#name : 'HTTPCacheMarkName',
	#superclass : 'HTTPCacheDiskName',
	#category : 'HTTPCache-Core-Stores',
	#package : 'HTTPCache-Core',
	#tag : 'Stores'
}

{ #category : 'instance creation' }
HTTPCacheMarkName class >> key: aKey ticket: microseconds [

	^ self parts: {
			  aKey.
			  microseconds printString }
]

{ #category : 'accessing' }
HTTPCacheMarkName class >> partCount [

	^ 2
]

{ #category : 'accessing' }
HTTPCacheMarkName class >> suffix [

	^ 'x'
]

{ #category : 'accessing' }
HTTPCacheMarkName class >> textCount [

	^ 1
]

{ #category : 'accessing' }
HTTPCacheMarkName >> blocks [

	^ 0
]

{ #category : 'accessing' }
HTTPCacheMarkName >> id [
	"I speak of all the entries of my key."

	^ nil
]

{ #category : 'testing' }
HTTPCacheMarkName >> isMark [

	^ true
]

{ #category : 'accessing' }
HTTPCacheMarkName >> ticket [

	^ parts second asInteger
]

{ #category : 'accessing' }
HTTPCacheMarkName >> time [

	^ self ticket // 1000000
]
