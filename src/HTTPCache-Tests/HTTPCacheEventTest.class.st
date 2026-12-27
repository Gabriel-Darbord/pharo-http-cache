"
I test the class that I am named after.
"
Class {
	#name : 'HTTPCacheEventTest',
	#superclass : 'HTTPCacheTestCase',
	#category : 'HTTPCache-Tests-Engine',
	#package : 'HTTPCache-Tests',
	#tag : 'Engine'
}

{ #category : 'tests' }
HTTPCacheEventTest >> testCacheStatus [
	"The words of RFC 9211."

	| response |
	origin
		answer: 200
		fields: {
				('Cache-Control' -> 'max-age=60').
				('ETag' -> '"a"').
				('Cache-Status' -> 'Origin; hit') }
		body: 'one'.
	response := self get.
	response contents.
	self
		assert: (response fields membersAt: 'Cache-Status') asArray
		equals: #( 'Origin; hit' 'Pharo; fwd=uri-miss; stored; detail=nothingStored' ).
	clock advance: 10.
	self assert: self get event cacheStatus equals: 'Pharo; hit; ttl=50; detail=fresh'.
	clock advance: 60.
	origin answer: 304 fields: #(  ) body: nil.
	self assert: self get event cacheStatus equals: 'Pharo; fwd=stale; fwd-status=304; ttl=60; stored; detail=validated'
]

{ #category : 'tests' }
HTTPCacheEventTest >> testExplain [

	self assert: ((cache explain: self url) beginsWith: 'fetch').
	self store: 'one' with: { ('Cache-Control' -> 'max-age=60') }.
	self assert: ((cache explain: self url) beginsWith: 'use').
	self assertAsked: 1
]

{ #category : 'tests' }
HTTPCacheEventTest >> testExplanationHasTheRule [

	| text |
	self store: 'one' with: { ('Cache-Control' -> 'max-age=60') }.
	text := self get event explanation.
	self assert: (text includesSubstring: 'RFC 9111 section 4.2').
	self assert: (text includesSubstring: 'age 0, lifetime 60').
	text := cache log first explanation.
	self assert: (text includesSubstring: 'the server answered 200').
	self assert: (text includesSubstring: 'keep: ')
]

{ #category : 'tests' }
HTTPCacheEventTest >> testLogHasALimit [

	cache logLimit: 3.
	self store: 'one' with: { ('Cache-Control' -> 'max-age=60') }.
	5 timesRepeat: [ self read ].
	self assert: cache log size equals: 3.
	cache log do: [ :each | self assert: each isHit ]
]
