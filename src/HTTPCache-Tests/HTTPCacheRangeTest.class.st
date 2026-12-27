"
I test the class that I am named after.
"
Class {
	#name : 'HTTPCacheRangeTest',
	#superclass : 'TestCase',
	#category : 'HTTPCache-Tests-Parts',
	#package : 'HTTPCache-Tests',
	#tag : 'Parts'
}

{ #category : 'tests' }
HTTPCacheRangeTest >> testContentRange [

	self assert: (HTTPCacheRange fromContentRange: 'bytes 0-4/10') printString equals: 'bytes 0-4/10'.
	self assert: (HTTPCacheRange fromContentRange: 'BYTES 0-4/*') total isNil.
	#( '' 'bytes */10' 'items 0-4/10' 'bytes 4-0/10' 'bytes 0-10/10' 'bytes 0-4' 'bytes a-4/10' 'bytes -4/10' ) do: [ :each |
		self assert: (HTTPCacheRange fromContentRange: each) isNil ]
]

{ #category : 'tests' }
HTTPCacheRangeTest >> testRequested [

	{
		('bytes=0-4' -> 'bytes 0-4/10').
		('bytes=5-' -> 'bytes 5-9/10').
		('bytes=-3' -> 'bytes 7-9/10').
		('bytes=-30' -> 'bytes 0-9/10').
		('bytes=5-99' -> 'bytes 5-9/10') } do: [ :each |
		self assert: (HTTPCacheRange requestedBy: each key of: 10) printString equals: each value ].
	#( 'bytes=10-' 'bytes=-0' ) do: [ :each | self assert: (HTTPCacheRange requestedBy: each of: 10) isNil ]
]

{ #category : 'tests' }
HTTPCacheRangeTest >> testSingle [

	#( 'bytes=0-4' 'bytes=5-' 'bytes=-3' ) do: [ :each | self assert: (HTTPCacheRange isSingle: each) ].
	#( 'bytes=0-1,3-4' 'items=0-1' 'bytes=4-1' 'bytes=-' 'bytes=a-b' 'bytes' ) do: [ :each |
		self deny: (HTTPCacheRange isSingle: each) ]
]
