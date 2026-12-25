"
I give a test a cache with a clock that it sets and a server without a network.

	origin answer: 200 fields: { 'Cache-Control' -> 'max-age=60' } body: 'one'.
	self assert: self get contentsText equals: 'one'

A subclass can take another store: see newStore.
"
Class {
	#name : 'HTTPCacheTestCase',
	#superclass : 'TestCase',
	#instVars : [
		'clock',
		'origin',
		'cache'
	],
	#category : 'HTTPCache-Tests-Support',
	#package : 'HTTPCache-Tests',
	#tag : 'Support'
}

{ #category : 'testing' }
HTTPCacheTestCase class >> isAbstract [

	^ self == HTTPCacheTestCase
]

{ #category : 'asking' }
HTTPCacheTestCase >> ask: aMethod with: someAssociations [

	^ self execute: (HTTPCacheRequest method: aMethod url: self url fields: (HTTPCacheFields withAll: someAssociations))
]

{ #category : 'asserting' }
HTTPCacheTestCase >> assert: aResponse rule: aSymbol [
	"This rule of the RFC decided."

	self assert: aResponse event decision reason rule name equals: aSymbol
]

{ #category : 'asserting' }
HTTPCacheTestCase >> assert: aResponse verdict: aSymbol [

	self assert: aResponse event verdict reason rule name equals: aSymbol
]

{ #category : 'asserting' }
HTTPCacheTestCase >> assertAsked: anInteger [

	self assert: origin requestCount equals: anInteger
]

{ #category : 'asserting' }
HTTPCacheTestCase >> date: seconds [
	"Answer the text of a time as it is told to a server, counted from now."

	^ HTTPCacheDate print: clock now + seconds
]

{ #category : 'asking' }
HTTPCacheTestCase >> execute: aRequest [

	^ cache execute: aRequest through: [ :request | origin send: request ]
]

{ #category : 'asking' }
HTTPCacheTestCase >> get [

	^ self getWith: #(  )
]

{ #category : 'asking' }
HTTPCacheTestCase >> getWith: someAssociations [

	^ self ask: 'GET' with: someAssociations
]

{ #category : 'running' }
HTTPCacheTestCase >> newStore [

	^ HTTPCacheMemoryStore new
]

{ #category : 'asking' }
HTTPCacheTestCase >> read [
	"Ask with GET, and answer the text of the content."

	^ self readWith: #(  )
]

{ #category : 'asking' }
HTTPCacheTestCase >> readWith: someAssociations [

	^ self textOf: (self getWith: someAssociations)
]

{ #category : 'running' }
HTTPCacheTestCase >> setUp [

	super setUp.
	clock := HTTPCacheManualClock new.
	origin := HTTPCacheFakeOrigin new.
	cache := HTTPCache on: self newStore.
	cache clock: clock
]

{ #category : 'asking' }
HTTPCacheTestCase >> store: aString with: someAssociations [
	"Let the cache fetch and keep this content."

	origin answer: 200 fields: someAssociations body: aString.
	self assert: self read equals: aString
]

{ #category : 'asking' }
HTTPCacheTestCase >> textOf: aResponse [

	^ aResponse contents asString
]

{ #category : 'running' }
HTTPCacheTestCase >> url [

	^ 'http://example.org/page'
]
