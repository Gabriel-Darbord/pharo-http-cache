"
I test what a shared cache does differently: an answer for one user never goes to another.
"
Class {
	#name : 'HTTPCacheSharedTest',
	#superclass : 'HTTPCacheTestCase',
	#category : 'HTTPCache-Tests-Engine',
	#package : 'HTTPCache-Tests',
	#tag : 'Engine'
}

{ #category : 'asserting' }
HTTPCacheSharedTest >> assertRefused: aSymbol answer: someAssociations to: requestAssociations [

	| response |
	origin answer: 200 fields: someAssociations body: 'secret'.
	response := self getWith: requestAssociations.
	response contents.
	self assert: response verdict: aSymbol.
	self assertEmpty: cache store entries
]

{ #category : 'running' }
HTTPCacheSharedTest >> setUp [

	super setUp.
	cache beShared
]

{ #category : 'tests' }
HTTPCacheSharedTest >> testAuthorizationIsKeptWhenTheServerAllowsIt [

	#( 'public, max-age=60' 's-maxage=60' 'must-revalidate, max-age=60' ) do: [ :each |
			cache removeAll.
			origin answer: 200 fields: { ('Cache-Control' -> each) } body: 'one'.
			self readWith: { ('Authorization' -> 'Bearer Ann') }.
			self assert: self read equals: 'one' ].
	self assertAsked: 3
]

{ #category : 'tests' }
HTTPCacheSharedTest >> testAuthorizationIsNotKept [

	self
		assertRefused: #authorizationInShared
		answer: { ('Cache-Control' -> 'max-age=60') }
		to: { ('Authorization' -> 'Bearer Ann') }
]

{ #category : 'tests' }
HTTPCacheSharedTest >> testCookieWithoutLifetimeIsNotKept [

	self
		assertRefused: #cookieInShared
		answer: {
				('Set-Cookie' -> 'id=1').
				('Last-Modified' -> (self date: -1000)) }
		to: #(  )
]

{ #category : 'tests' }
HTTPCacheSharedTest >> testFolderIsNotSharedWithAPrivateCache [
	"Both caches are given one folder."

	| folder private |
	folder := FileReference newTempFilePrefix: 'http-cache-' suffix: ''.
	[
		private := HTTPCache onDisk: folder.
		private
			clock: clock;
			yourself.
		origin answer: 200 fields: { ('Cache-Control' -> 'private, max-age=60') } body: 'secret'.
		(private execute: (HTTPCacheRequest method: 'GET' url: self url) through: [ :request | origin send: request ]) contents.
		self assert: private store entries size equals: 1.
		cache := HTTPCache onDisk: folder.
		cache
			clock: clock;
			beShared.
		self assertEmpty: cache store entries ] ensure: [ folder ensureDeleteAll ]
]

{ #category : 'tests' }
HTTPCacheSharedTest >> testPrivateFieldIsNotKept [

	self store: 'one' with: {
			('Cache-Control' -> 'max-age=60, private="X-User"').
			('X-User' -> 'Ann') }.
	self deny: (self get fields includes: 'X-User')
]

{ #category : 'tests' }
HTTPCacheSharedTest >> testPrivateIsNotKept [

	self assertRefused: #privateInShared answer: { ('Cache-Control' -> 'private, max-age=60') } to: #(  )
]

{ #category : 'tests' }
HTTPCacheSharedTest >> testProxyRevalidate [

	self store: 'one' with: {
			('Cache-Control' -> 'max-age=60, proxy-revalidate').
			('ETag' -> '"a"') }.
	clock advance: 100.
	origin answer: 304 fields: #(  ) body: nil.
	self assert: (self getWith: { ('Cache-Control' -> 'max-stale') }) rule: #proxyRevalidate
]

{ #category : 'tests' }
HTTPCacheSharedTest >> testSettingsStayWhenItBecomesShared [

	| other |
	other := HTTPCache inMemory.
	other staleWhenUnreachable: 1 hour.
	other policy heuristicFraction: 1 / 2.
	other policy heuristicLimit: 60.
	other beShared.
	self assert: other policy isShared.
	self assert: other policy staleWhenUnreachable equals: 3600.
	self assert: other policy heuristicFraction equals: 1 / 2.
	self assert: other policy heuristicLimit equals: 60
]

{ #category : 'tests' }
HTTPCacheSharedTest >> testSharedMaxAge [

	self store: 'one' with: { ('Cache-Control' -> 'max-age=1, s-maxage=60') }.
	clock advance: 59.
	self assert: self read equals: 'one'
]
