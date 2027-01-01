"
I am the way to the server: a block that is given an HTTPCacheRequest and answers an HTTPCacheResponse.

	HTTPCacheNetwork foreground: aBlock background: anotherBlock

The background block sends what is asked behind an answer (stale-while-revalidate), from another process and at the same time. Without it, such a request is sent before the answer.
"
Class {
	#name : 'HTTPCacheNetwork',
	#superclass : 'Object',
	#instVars : [
		'foreground',
		'background'
	],
	#category : 'HTTPCache-Core-Engine',
	#package : 'HTTPCache-Core',
	#tag : 'Engine'
}

{ #category : 'instance creation' }
HTTPCacheNetwork class >> foreground: aBlock background: anotherBlock [

	^ self new foreground: aBlock background: anotherBlock
]

{ #category : 'converting' }
HTTPCacheNetwork >> asBackground [

	^ self class foreground: background background: nil
]

{ #category : 'testing' }
HTTPCacheNetwork >> canSendInBackground [

	^ background isNotNil
]

{ #category : 'accessing' }
HTTPCacheNetwork >> errors [
	"Failures for which the cache may use a stale answer."

	^ NetworkError , ZnParseError
]

{ #category : 'initialization' }
HTTPCacheNetwork >> foreground: aBlock background: anotherBlock [

	foreground := aBlock.
	background := anotherBlock
]

{ #category : 'sending' }
HTTPCacheNetwork >> send: aRequest [

	^ foreground value: aRequest
]
