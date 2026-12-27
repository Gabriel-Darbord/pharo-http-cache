"
I test the class that I am named after.
"
Class {
	#name : 'HTTPCacheRuleTest',
	#superclass : 'TestCase',
	#category : 'HTTPCache-Tests-Parts',
	#package : 'HTTPCache-Tests',
	#tag : 'Parts'
}

{ #category : 'tests' }
HTTPCacheRuleTest >> testEveryRuleIsKnown [
	"Each symbol that the rules and the engine name is in the catalog, so an explanation never fails."

	| named |
	named := HTTPCachePolicy withAllSubclasses , { HTTPCacheExchange } flatCollectAsSet: [ :class |
			         class methods flatCollect: [ :method |
					         method ast sendNodes
						         select: [ :send | send selector keywords anySatisfy: [ :each | #( 'rule:' 'refuse:' 'keep:' ) includes: each ] ]
						         thenCollect: [ :send |
							         send arguments
								         detect: [ :each | each isLiteralNode and: [ each value isSymbol ] ]
								         ifFound: [ :each | each value ]
								         ifNone: [ nil ] ] ] ].
	named remove: nil ifAbsent: [ ].
	self assert: named size > 25.
	named do: [ :each | self denyEmpty: (HTTPCacheRule named: each) sentence ]
]

{ #category : 'tests' }
HTTPCacheRuleTest >> testSourceAndSentence [

	| rule |
	rule := HTTPCacheRule named: #mustRevalidate.
	self assert: rule source equals: 'RFC 9111 section 5.2.2.2'.
	self assert: (rule sentence includesSubstring: 'MUST NOT reuse')
]
