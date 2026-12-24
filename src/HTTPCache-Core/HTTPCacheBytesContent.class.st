"
I am a content that is held in memory.

	(HTTPCacheBytesContent on: 'hello' asByteArray) open upToEnd
"
Class {
	#name : 'HTTPCacheBytesContent',
	#superclass : 'HTTPCacheContent',
	#instVars : [
		'bytes'
	],
	#category : 'HTTPCache-Core-Bodies',
	#package : 'HTTPCache-Core',
	#tag : 'Bodies'
}

{ #category : 'instance creation' }
HTTPCacheBytesContent class >> on: aByteArray [

	^ self new bytes: aByteArray
]

{ #category : 'accessing' }
HTTPCacheBytesContent >> bytes [

	^ bytes
]

{ #category : 'initialization' }
HTTPCacheBytesContent >> bytes: aByteArray [

	bytes := aByteArray
]

{ #category : 'testing' }
HTTPCacheBytesContent >> isInline [

	^ true
]

{ #category : 'opening' }
HTTPCacheBytesContent >> openFrom: firstIndex to: lastIndex [

	^ HTTPCacheBytesBody on: bytes from: firstIndex to: lastIndex
]

{ #category : 'accessing' }
HTTPCacheBytesContent >> size [

	^ bytes size
]
