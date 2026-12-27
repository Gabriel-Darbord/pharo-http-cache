"
I decide to give the stored answer without asking the server.
"
Class {
	#name : 'HTTPCacheUse',
	#superclass : 'HTTPCacheDecision',
	#category : 'HTTPCache-Core-Rules',
	#package : 'HTTPCache-Core',
	#tag : 'Rules'
}

{ #category : 'visiting' }
HTTPCacheUse >> executeOn: anExchange [

	^ anExchange use: self
]

{ #category : 'testing' }
HTTPCacheUse >> usesStore [

	^ true
]

{ #category : 'accessing' }
HTTPCacheUse >> verb [

	^ 'use'
]
