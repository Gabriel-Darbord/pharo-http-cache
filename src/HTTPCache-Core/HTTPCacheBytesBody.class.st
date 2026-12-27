"
I am a body whose bytes are in memory.

	HTTPCacheBytesBody on: 'hello' asByteArray from: 1 to: 3 ""the bytes 1 to 3, counted from 0""
"
Class {
	#name : 'HTTPCacheBytesBody',
	#superclass : 'HTTPCacheBody',
	#instVars : [
		'bytes',
		'index',
		'last'
	],
	#category : 'HTTPCache-Core-Bodies',
	#package : 'HTTPCache-Core',
	#tag : 'Bodies'
}

{ #category : 'instance creation' }
HTTPCacheBytesBody class >> on: aByteArray [

	^ self on: aByteArray from: 0 to: aByteArray size - 1
]

{ #category : 'instance creation' }
HTTPCacheBytesBody class >> on: aByteArray from: firstIndex to: lastIndex [
	"The indexes count from 0, as those of a range of bytes do."

	^ self new on: aByteArray from: firstIndex to: lastIndex
]

{ #category : 'testing' }
HTTPCacheBytesBody >> isExhausted [

	^ index > last
]

{ #category : 'initialization' }
HTTPCacheBytesBody >> on: aByteArray from: firstIndex to: lastIndex [

	bytes := aByteArray.
	index := firstIndex.
	last := lastIndex
]

{ #category : 'reading' }
HTTPCacheBytesBody >> readSome: aByteArray startingAt: start count: count [

	| read |
	read := last - index + 1 min: count.
	aByteArray
		replaceFrom: start
		to: start + read - 1
		with: bytes
		startingAt: index + 1.
	index := index + read.
	^ read
]

{ #category : 'accessing' }
HTTPCacheBytesBody >> size [

	^ last - index + 1 + (limit - position)
]
