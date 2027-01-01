"
I let the cache apply stale-if-error to a failed HTTP/2 request. I look up the optional client's errors only when the cache needs to send a request. Without a usable stored answer the original exception reaches the caller.
"
Class {
	#name : 'HTTPCacheHTTP2Network',
	#superclass : 'HTTPCacheNetwork',
	#category : 'HTTPCache-Core-Zinc',
	#package : 'HTTPCache-Core',
	#tag : 'Zinc'
}

{ #category : 'accessing' }
HTTPCacheHTTP2Network >> errors [

	^ super errors , (self class environment at: #H2TransportError) , (self class environment at: #H2StreamEnded)
]
