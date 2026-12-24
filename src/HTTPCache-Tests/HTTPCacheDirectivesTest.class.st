"
I test the class that I am named after.
"
Class {
	#name : 'HTTPCacheDirectivesTest',
	#superclass : 'TestCase',
	#category : 'HTTPCache-Tests-Parts',
	#package : 'HTTPCache-Tests',
	#tag : 'Parts'
}

{ #category : 'asking' }
HTTPCacheDirectivesTest >> seconds: aString [

	^ (HTTPCacheDirectives fromLines: { aString }) secondsAt: 'max-age' ifAbsent: [ nil ]
]

{ #category : 'tests' }
HTTPCacheDirectivesTest >> testBrokenQuotesHideNothing [

	| directives |
	directives := HTTPCacheDirectives fromLines: #( 'x=", no-store, max-age=60' ).
	self assert: (directives includes: 'no-store').
	directives := HTTPCacheDirectives fromLines: #( 'x=", no-cache="x-secret", private="x-secret"' ).
	self assert: (directives fieldNamesAt: 'no-cache') asArray equals: #( 'x-secret' ).
	self assert: (directives fieldNamesAt: 'private') asArray equals: #( 'x-secret' ).
	directives := HTTPCacheDirectives fromLines: #( 'private="x-secret' ).
	self assert: (directives includesUnqualified: 'private')
]

{ #category : 'tests' }
HTTPCacheDirectivesTest >> testFieldNames [

	| directives |
	directives := HTTPCacheDirectives fromLines: #( 'private="X-A, X-B"' 'no-cache' ).
	self assert: (directives fieldNamesAt: 'private') asArray equals: #( 'X-A' 'X-B' ).
	self deny: (directives includesUnqualified: 'private').
	self assert: (directives includesUnqualified: 'no-cache').
	self assertEmpty: (directives fieldNamesAt: 'no-cache')
]

{ #category : 'tests' }
HTTPCacheDirectivesTest >> testSeconds [

	{
		('max-age=60' -> 60).
		('MAX-AGE="60"' -> 60).
		('max-age=60, max-age=1' -> 60).
		('max-age=-1' -> 0).
		('max-age=60s' -> 0).
		('max-age' -> 0).
		('max-age=' -> 0).
		('max-age=1.5' -> 0).
		('max-age=99999999999999999999999999999999999' -> 10000000000).
		('x="max-age=60"' -> nil).
		('no-store' -> nil) } do: [ :each | self assert: (self seconds: each key) equals: each value ]
]

{ #category : 'tests' }
HTTPCacheDirectivesTest >> testUnknownDirectives [

	self assert: (self seconds: 'foo=bar, ,, =3, max-age=7') equals: 7
]

{ #category : 'tests' }
HTTPCacheDirectivesTest >> testWhiteSpaceBesideEquals [
	"It is an error, and a number that cannot be read makes the answer stale."

	#( 'max-age =60' 'max-age= 60' 'max-age = 60' ) do: [ :each | self assert: (self seconds: each) equals: 0 ]
]
