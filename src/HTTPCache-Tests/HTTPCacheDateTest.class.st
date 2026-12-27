"
I test the class that I am named after.
"
Class {
	#name : 'HTTPCacheDateTest',
	#superclass : 'TestCase',
	#category : 'HTTPCache-Tests-Parts',
	#package : 'HTTPCache-Tests',
	#tag : 'Parts'
}

{ #category : 'tests' }
HTTPCacheDateTest >> testNoDates [

	#( '' '0' '-1' 'Sun, 06 Nov 1994 08:49:37' 'Sun, 06 Nov 1994 08:49:37 UTC' 'Sun, 6 Nov 1994 08:49:37 GMT'
	   'Sun, 31 Feb 1994 08:49:37 GMT' 'Sun, 06 Nov 1994 24:00:00 GMT' 'Sun, 06 Nov 1994 08:49 GMT' 'Sun, 06-Nov-1994 08:49:37 GMT' )
		do: [ :each | self assert: (HTTPCacheDate parse: each now: 1700000000) isNil ]
]

{ #category : 'tests' }
HTTPCacheDateTest >> testPrint [

	self assert: (HTTPCacheDate print: 784111777) equals: 'Sun, 06 Nov 1994 08:49:37 GMT'
]

{ #category : 'tests' }
HTTPCacheDateTest >> testThreeFormats [

	#( 'Sun, 06 Nov 1994 08:49:37 GMT' 'Sunday, 06-Nov-94 08:49:37 GMT' 'Sun Nov  6 08:49:37 1994' ) do: [ :each |
		self assert: (HTTPCacheDate parse: each now: 1700000000) equals: 784111777 ]
]

{ #category : 'tests' }
HTTPCacheDateTest >> testYearOfTwoDigits [
	"A date more than 50 years ahead is one in the past (RFC 9110 section 5.6.7)."

	self
		assert: (HTTPCacheDate print: (HTTPCacheDate parse: 'Sunday, 06-Nov-70 08:49:37 GMT' now: 1700000000))
		equals: 'Thu, 06 Nov 2070 08:49:37 GMT'.
	self
		assert: (HTTPCacheDate print: (HTTPCacheDate parse: 'Sunday, 06-Nov-80 08:49:37 GMT' now: 1700000000))
		equals: 'Thu, 06 Nov 1980 08:49:37 GMT'
]
