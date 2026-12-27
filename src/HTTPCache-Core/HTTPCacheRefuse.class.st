"
I decide to answer 504, because the request says only-if-cached and nothing that is stored can be used.
"
Class {
	#name : 'HTTPCacheRefuse',
	#superclass : 'HTTPCacheDecision',
	#category : 'HTTPCache-Core-Rules',
	#package : 'HTTPCache-Core',
	#tag : 'Rules'
}

{ #category : 'visiting' }
HTTPCacheRefuse >> executeOn: anExchange [

	^ anExchange refuse: self
]

{ #category : 'accessing' }
HTTPCacheRefuse >> verb [

	^ 'refuse'
]

{ #category : 'converting' }
HTTPCacheRefuse >> writeCacheStatusOn: aStream [
	"Neither a hit nor sent on."

	
]
