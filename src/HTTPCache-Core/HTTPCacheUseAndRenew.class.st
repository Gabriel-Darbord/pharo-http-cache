"
I decide to give the stored answer at once although it is stale, and to ask the server again behind it: stale-while-revalidate of RFC 5861.
"
Class {
	#name : 'HTTPCacheUseAndRenew',
	#superclass : 'HTTPCacheUse',
	#category : 'HTTPCache-Core-Rules',
	#package : 'HTTPCache-Core',
	#tag : 'Rules'
}

{ #category : 'converting' }
HTTPCacheUseAndRenew >> asRenewal [
	"Answer what is done behind the answer."

	^ HTTPCacheFetch renewing: entry forwardReason: 'stale' reason: reason
]

{ #category : 'visiting' }
HTTPCacheUseAndRenew >> executeOn: anExchange [

	^ anExchange useAndRenew: self
]

{ #category : 'testing' }
HTTPCacheUseAndRenew >> sendsBehind [

	^ true
]

{ #category : 'accessing' }
HTTPCacheUseAndRenew >> verb [

	^ 'use and renew'
]

{ #category : 'converting' }
HTTPCacheUseAndRenew >> withoutBackground [

	^ HTTPCacheFetch
		  renewing: entry
		  forwardReason: 'stale'
		  reason: (HTTPCacheReason rule: #stale detail: 'nothing can be sent in the background')
]
