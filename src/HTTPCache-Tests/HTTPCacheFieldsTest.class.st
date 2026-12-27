"
I test the class that I am named after.
"
Class {
	#name : 'HTTPCacheFieldsTest',
	#superclass : 'TestCase',
	#category : 'HTTPCache-Tests-Parts',
	#package : 'HTTPCache-Tests',
	#tag : 'Parts'
}

{ #category : 'tests' }
HTTPCacheFieldsTest >> testLinesAndMembers [

	| fields |
	fields := HTTPCacheFields new.
	fields
		add: 'Vary' value: 'Accept';
		add: 'vary' value: 'Accept-Language, , X'.
	self assert: (fields linesAt: 'VARY') equals: #( 'Accept' 'Accept-Language, , X' ).
	self assert: (fields membersAt: 'Vary') asArray equals: #( 'Accept' 'Accept-Language' 'X' ).
	self assert: (fields at: 'Vary' ifAbsent: [ nil ]) equals: 'Accept, Accept-Language, , X'.
	self assert: (fields includesMember: 'x' at: 'Vary').
	self assert: (fields at: 'Age' ifAbsent: [ 'none' ]) equals: 'none'
]

{ #category : 'tests' }
HTTPCacheFieldsTest >> testSetAndRemove [

	| fields copy |
	fields := HTTPCacheFields withAll: {
			          ('A' -> '1').
			          ('a' -> '2').
			          ('B' -> '3') }.
	copy := fields copy.
	fields at: 'A' put: '4'.
	self assert: (fields linesAt: 'a') equals: #( '4' ).
	self assert: (copy linesAt: 'a') equals: #( '1' '2' ).
	fields remove: 'b'.
	self deny: (fields includes: 'B')
]

{ #category : 'tests' }
HTTPCacheFieldsTest >> testSplitListWithQuotes [

	self assert: (HTTPCacheFields splitList: 'a="x, \"y\", z" , b,') asArray equals: #( 'a="x, \"y\", z"' 'b' )
]

{ #category : 'tests' }
HTTPCacheFieldsTest >> testWithoutHopByHop [

	| kept |
	kept := (HTTPCacheFields withAll: {
			         ('Connection' -> 'close, X-Mine').
			         ('X-Mine' -> '1').
			         ('Transfer-Encoding' -> 'chunked').
			         ('X-Other' -> '2') }) withoutHopByHop.
	self assert: kept names asArray equals: #( 'x-other' )
]
