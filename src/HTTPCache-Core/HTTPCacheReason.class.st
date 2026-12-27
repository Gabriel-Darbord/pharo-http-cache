"
I am why a cache did something: a rule, and what it was applied to.

	(HTTPCacheReason rule: #fresh detail: 'age 3, lifetime 60') description
		""'fresh (RFC 9111 section 4.2): age 3, lifetime 60'""
"
Class {
	#name : 'HTTPCacheReason',
	#superclass : 'Object',
	#instVars : [
		'rule',
		'detail'
	],
	#category : 'HTTPCache-Core-Rules',
	#package : 'HTTPCache-Core',
	#tag : 'Rules'
}

{ #category : 'instance creation' }
HTTPCacheReason class >> rule: aSymbol [

	^ self rule: aSymbol detail: ''
]

{ #category : 'instance creation' }
HTTPCacheReason class >> rule: aSymbol detail: aString [

	^ self new rule: (HTTPCacheRule named: aSymbol) detail: aString
]

{ #category : 'accessing' }
HTTPCacheReason >> description [

	^ String streamContents: [ :stream |
			  stream
				  nextPutAll: rule name;
				  nextPutAll: ' (';
				  nextPutAll: rule source;
				  nextPut: $).
			  detail ifNotEmpty: [
					  stream
						  nextPutAll: ': ';
						  nextPutAll: detail ] ]
]

{ #category : 'accessing' }
HTTPCacheReason >> detail [

	^ detail
]

{ #category : 'testing' }
HTTPCacheReason >> isRule: aSymbol [

	^ rule name = aSymbol
]

{ #category : 'printing' }
HTTPCacheReason >> printOn: aStream [

	aStream nextPutAll: self description
]

{ #category : 'accessing' }
HTTPCacheReason >> rule [

	^ rule
]

{ #category : 'initialization' }
HTTPCacheReason >> rule: aRule detail: aString [

	rule := aRule.
	detail := aString
]
