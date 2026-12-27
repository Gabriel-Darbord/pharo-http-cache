"
I test the class that I am named after.
"
Class {
	#name : 'HTTPCacheSelectorTest',
	#superclass : 'TestCase',
	#category : 'HTTPCache-Tests-Parts',
	#package : 'HTTPCache-Tests',
	#tag : 'Parts'
}

{ #category : 'asking' }
HTTPCacheSelectorTest >> request: someLines [

	^ HTTPCacheRequest
		  method: 'GET'
		  url: 'http://example.org/'
		  fields: (HTTPCacheFields withAll: (someLines collect: [ :each | 'Accept-Language' -> each ]))
]

{ #category : 'tests' }
HTTPCacheSelectorTest >> testAbsentMatchesAbsentOnly [

	| selector |
	selector := HTTPCacheSelector fieldName: 'accept-language' request: (self request: #(  )) salt: 'x'.
	self assert: (selector matches: (self request: #(  )) salt: 'x').
	self deny: (selector matches: (self request: #( '' )) salt: 'x')
]

{ #category : 'tests' }
HTTPCacheSelectorTest >> testDigestIsSalted [

	| digests |
	digests := #( 'x' 'y' ) collect: [ :each |
		           (HTTPCacheSelector fieldName: 'accept-language' request: (self request: #( 'en' )) salt: each) digest ].
	self deny: digests first equals: digests second.
	self deny: (digests first includesSubstring: 'en ')
]

{ #category : 'tests' }
HTTPCacheSelectorTest >> testMatches [

	| selector |
	selector := HTTPCacheSelector fieldName: 'accept-language' request: (self request: #( 'en, fr;q=0.5' )) salt: 'x'.
	{
		#( 'en, fr;q=0.5' ).
		#( 'EN,fr;q=0.5' ).
		#( 'en' 'fr;q=0.5' ) } do: [ :each | self assert: (selector matches: (self request: each) salt: 'x') ].
	{
		#( 'fr;q=0.5, en' ).
		#( 'en' ).
		#(  ) } do: [ :each | self deny: (selector matches: (self request: each) salt: 'x') ]
]
