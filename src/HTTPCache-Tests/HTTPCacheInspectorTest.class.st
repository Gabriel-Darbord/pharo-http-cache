"
I test what the inspector shows of a cache.
"
Class {
	#name : 'HTTPCacheInspectorTest',
	#superclass : 'HTTPCacheTestCase',
	#category : 'HTTPCache-Tests-Engine',
	#package : 'HTTPCache-Tests',
	#tag : 'Engine'
}

{ #category : 'running' }
HTTPCacheInspectorTest >> page: aTitle of: anObject [
	"The inspector finds it by its pragma."

	| context |
	context := (StInspectionCollector on: anObject) collectInspectionContexts detect: [ :each | each title = aTitle ].
	^ context basicNewInspectionPresenter: context newPresenterBuilder
]

{ #category : 'running' }
HTTPCacheInspectorTest >> rowsOf: aTable [

	^ aTable items collect: [ :item | aTable columns collect: [ :column | column readObject: item ] as: Array ] as: Array
]

{ #category : 'tests' }
HTTPCacheInspectorTest >> testAnswersGiven [

	| table |
	self store: 'one' with: { ('Cache-Control' -> 'max-age=60') }.
	self read.
	table := self page: 'Answers given' of: cache.
	self assert: (self rowsOf: table) equals: {
			{
				'use'.
				#fresh.
				'GET'.
				200.
				self url }.
			{
				'fetch'.
				#nothingStored.
				'GET'.
				200.
				self url } }.
	self assert: (self page: 'Why' of: table items first) text asString equals: cache log last explanation
]

{ #category : 'tests' }
HTTPCacheInspectorTest >> testStored [

	| table |
	self store: 'old' with: { ('Cache-Control' -> 'max-age=60') }.
	clock advance: 100.
	origin answer: 200 fields: { ('Cache-Control' -> 'max-age=70') } body: 'fresh'.
	(self execute: (HTTPCacheRequest method: 'GET' url: 'http://example.org/new')) contents.
	table := self page: 'Stored' of: cache.
	self assert: (self rowsOf: table) equals: {
			{ 'fresh'. 70. 200. 5. 'http://example.org/new' }.
			{
				'old'.
				-40.
				200.
				3.
				self url } }
]

{ #category : 'tests' }
HTTPCacheInspectorTest >> testStoredAnswer [

	| answer |
	self store: 'old' with: {
			('Cache-Control' -> 'max-age=60').
			('Vary' -> 'Accept').
			('ETag' -> '"one"') }.
	clock advance: 100.
	answer := (HTTPCacheStoredAnswer allIn: cache) first.
	#( 'old: age 100, lifetime 60 seconds, by maxAge' 'The server can be asked' 'with the same accept' 'HTTP 200' 'ETag: "one"' )
		do: [ :each | self assert: (answer explanation includesSubstring: each) description: each ].
	self assert: (self page: 'Answer' of: answer) text asString equals: answer explanation
]
