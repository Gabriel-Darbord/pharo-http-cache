"
I read Cache-Control, as RFC 9111 section 5.2 says: names without regard to case, arguments as a token or as a quoted string, unknown directives ignored.

	directives := HTTPCacheDirectives fromLines: #('max-age=60, private=""Set-Cookie""').
	directives secondsAt: 'max-age' ifAbsent: [ nil ]. ""60""
	directives fieldNamesAt: 'private'. ""#('set-cookie')""

A directive that comes twice counts with its first value (section 4.2.1). A number that is not a number is 0 in an answer, so that the answer is stale, and is ignored in a request.
"
Class {
	#name : 'HTTPCacheDirectives',
	#superclass : 'Object',
	#instVars : [
		'arguments'
	],
	#category : 'HTTPCache-Core-Rules',
	#package : 'HTTPCache-Core',
	#tag : 'Rules'
}

{ #category : 'parsing' }
HTTPCacheDirectives class >> clamp: digits [
	"A number can be longer than any time. RFC 9111 section 1.2.2 lets a cache take 2^31 or the greatest number it can keep: this is more than 300 years."

	^ digits size > 30
		  ifTrue: [ 10000000000 ]
		  ifFalse: [ digits asInteger min: 10000000000 ]
]

{ #category : 'instance creation' }
HTTPCacheDirectives class >> fromLines: someStrings [

	| directives |
	directives := self new.
	someStrings do: [ :line | (HTTPCacheFields splitList: line) do: [ :each | directives readMember: each ] ].
	^ directives
]

{ #category : 'parsing' }
HTTPCacheDirectives class >> isNumber: aString [

	^ aString isNotEmpty and: [ aString allSatisfy: [ :each | each between: $0 and: $9 ] ]
]

{ #category : 'accessing' }
HTTPCacheDirectives >> fieldNamesAt: aName [
	"Answer the names of fields that no-cache or private speak of."

	^ (arguments at: aName ifAbsent: [ #(  ) ]) flatCollect: [ :each |
		  each ifNil: [ #(  ) ] ifNotNil: [ HTTPCacheFields splitList: each ] ]
]

{ #category : 'testing' }
HTTPCacheDirectives >> includes: aName [

	^ arguments includesKey: aName
]

{ #category : 'testing' }
HTTPCacheDirectives >> includesBare: aName [
	"Is the directive there without any argument?"

	^ (arguments at: aName ifAbsent: [ #(  ) ]) includes: nil
]

{ #category : 'testing' }
HTTPCacheDirectives >> includesUnqualified: aName [
	"Is the directive there without names of fields? Then it speaks of the whole answer."

	^ (arguments at: aName ifAbsent: [ #(  ) ]) anySatisfy: [ :each | each isNil or: [ each trimBoth isEmpty ] ]
]

{ #category : 'initialization' }
HTTPCacheDirectives >> initialize [

	super initialize.
	arguments := OrderedDictionary new
]

{ #category : 'testing' }
HTTPCacheDirectives >> isEmpty [

	^ arguments isEmpty
]

{ #category : 'initialization' }
HTTPCacheDirectives >> readMember: aString [
	"A name without an argument has the argument nil. White space beside the = is not allowed, nor a quote without its other one: the argument is then empty, which is no number and names no field, so that the directive is read in its strictest way."

	| index name argument |
	index := aString indexOf: $=.
	name := index = 0
		        ifTrue: [ aString ]
		        ifFalse: [ aString first: index - 1 ].
	index > 0 ifTrue: [
			argument := aString allButFirst: index.
			argument := (name trimRight ~= name or: [ argument trimLeft ~= argument ])
				            ifTrue: [ '' ]
				            ifFalse: [ self unquote: argument ] ].
	(arguments at: name trimRight asLowercase ifAbsentPut: [ OrderedCollection new ]) add: argument
]

{ #category : 'accessing' }
HTTPCacheDirectives >> secondsAt: aName ifAbsent: absentBlock [
	"Answer the number of the first directive with this name. What is not a number is 0: RFC 9111 section 4.2.1 encourages to take such an answer as stale."

	^ self secondsAt: aName ifAbsent: absentBlock ifInvalid: [ 0 ]
]

{ #category : 'accessing' }
HTTPCacheDirectives >> secondsAt: aName ifAbsent: absentBlock ifInvalid: invalidBlock [

	| argument |
	argument := (arguments at: aName ifAbsent: [ ^ absentBlock value ]) first.
	^ (argument isNil or: [ (self class isNumber: argument) not ])
		  ifTrue: [ invalidBlock value ]
		  ifFalse: [ self class clamp: argument ]
]

{ #category : 'private' }
HTTPCacheDirectives >> unquote: aString [

	| input |
	(aString includes: $") ifFalse: [ ^ aString ].
	(aString first = $" and: [ aString size > 1 and: [ (HTTPCacheFields endOfQuotedFrom: 1 in: aString) = aString size ] ]) ifFalse: [
		^ '' ].
	input := (aString copyFrom: 2 to: aString size - 1) readStream.
	^ String streamContents: [ :output |
			  [ input atEnd ] whileFalse: [
					  input peek = $\ ifTrue: [ input next ].
					  input atEnd ifFalse: [ output nextPut: input next ] ] ]
]
