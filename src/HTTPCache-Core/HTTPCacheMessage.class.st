"
I am what a request and an answer have in common: fields and a body.

The body is the content as it travels, without its transfer coding and with its content coding: a cache keeps bytes, it does not read them. It is an HTTPCacheBody, or nil when the message has none.
"
Class {
	#name : 'HTTPCacheMessage',
	#superclass : 'Object',
	#instVars : [
		'fields',
		'body'
	],
	#category : 'HTTPCache-Core-Messages',
	#package : 'HTTPCache-Core',
	#tag : 'Messages'
}

{ #category : 'accessing' }
HTTPCacheMessage >> body [

	^ body
]

{ #category : 'accessing' }
HTTPCacheMessage >> body: aBody [

	body := aBody
]

{ #category : 'accessing' }
HTTPCacheMessage >> close [
	"Give up the body, read or not."

	body ifNotNil: [ body close ]
]

{ #category : 'accessing' }
HTTPCacheMessage >> fields [

	^ fields
]

{ #category : 'accessing' }
HTTPCacheMessage >> fields: someFields [

	fields := someFields
]

{ #category : 'initialization' }
HTTPCacheMessage >> initialize [

	super initialize.
	fields := HTTPCacheFields new
]
