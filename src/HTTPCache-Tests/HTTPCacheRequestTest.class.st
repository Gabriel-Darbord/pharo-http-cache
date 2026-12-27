"
I test the class that I am named after.
"
Class {
	#name : 'HTTPCacheRequestTest',
	#superclass : 'TestCase',
	#category : 'HTTPCache-Tests-Parts',
	#package : 'HTTPCache-Tests',
	#tag : 'Parts'
}

{ #category : 'tests' }
HTTPCacheRequestTest >> testAccountInTheAddress [
	"As a ZnClient: with a user and a password only."

	{
		('al:x' -> 'Basic YWw6eA==').
		('a%3Al:x:y' -> 'Basic YTpsOng6eQ==').
		('al' -> nil).
		('al:' -> nil).
		(':x' -> nil).
		('' -> nil) } do: [ :each |
			| url request |
			url := 'http://{1}@example.org/' format: { each key }.
			request := HTTPCacheRequest method: 'GET' url: url.
			self assert: request url equals: 'http://example.org/'.
			self assert: (request fields at: 'Authorization' ifAbsent: [ nil ]) equals: each value.
			request := ZnClient new
				           url: url;
				           request.
			self assert: (request headers at: 'Authorization' ifAbsent: [ nil ]) equals: each value ]
]

{ #category : 'tests' }
HTTPCacheRequestTest >> testNormalize [

	{
		('HTTP://Example.ORG:80/A?b=C#d' -> 'http://example.org/A?b=C').
		('https://example.org:443' -> 'https://example.org/').
		('https://example.org:80/' -> 'https://example.org:80/').
		('http://example.org?q=1' -> 'http://example.org/?q=1') } do: [ :each |
		self assert: (HTTPCacheRequest normalize: each key) equals: each value ]
]

{ #category : 'tests' }
HTTPCacheRequestTest >> testPragmaSpeaksWithoutCacheControlOnly [

	| request |
	request := HTTPCacheRequest
		           method: 'GET'
		           url: 'http://example.org/'
		           fields: (HTTPCacheFields withAll: { ('Pragma' -> 'no-cache') }).
	self assert: request wantsValidation.
	request := HTTPCacheRequest method: 'GET' url: 'http://example.org/' fields: (HTTPCacheFields withAll: {
				            ('Pragma' -> 'no-cache').
				            ('Cache-Control' -> 'max-age=5') }).
	self deny: request wantsValidation
]

{ #category : 'tests' }
HTTPCacheRequestTest >> testResolve [

	| request |
	request := HTTPCacheRequest method: 'GET' url: 'http://example.org/a/b?c'.
	{
		('/x' -> 'http://example.org/x').
		('x' -> 'http://example.org/a/x').
		('../x' -> 'http://example.org/x').
		('//other.org/x' -> 'http://other.org/x').
		('HTTP://EXAMPLE.org/x' -> 'http://example.org/x') } do: [ :each | self assert: (request resolve: each key) equals: each value ]
]

{ #category : 'tests' }
HTTPCacheRequestTest >> testSameOrigin [

	| request |
	request := HTTPCacheRequest method: 'GET' url: 'http://example.org/a'.
	self assert: request origin equals: 'http://example.org'.
	self assert: request path equals: '/a'.
	self assert: (request isSameOrigin: 'http://example.org/b').
	#( 'https://example.org/b' 'http://example.org:81/b' 'http://example.org.evil/b' ) do: [ :each |
		self deny: (request isSameOrigin: each) ]
]
