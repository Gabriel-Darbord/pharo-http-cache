"
I am a server without a network. I give the answers that I was told, one for each request, and remember the requests.

	origin := HTTPCacheFakeOrigin new.
	origin answer: 200 fields: { 'Cache-Control' -> 'max-age=60' } body: 'one'.
	origin fail.
	cache execute: aRequest through: [ :request | origin send: request ].
	origin requests last fields at: 'If-None-Match' ifAbsent: [ nil ]

When there is no answer left, the request is an error of the test.
"
Class {
	#name : 'HTTPCacheFakeOrigin',
	#superclass : 'Object',
	#instVars : [
		'answers',
		'requests'
	],
	#category : 'HTTPCache-Tests-Support',
	#package : 'HTTPCache-Tests',
	#tag : 'Support'
}

{ #category : 'telling' }
HTTPCacheFakeOrigin >> answer: aStatus fields: someAssociations body: aStringOrNil [

	self do: [ :request |
			HTTPCacheResponse
				status: aStatus
				fields: (HTTPCacheFields withAll: someAssociations)
				body: ((aStringOrNil isNil or: [ request isHead ]) ifFalse: [ HTTPCacheBytesBody on: aStringOrNil asByteArray ]) ]
]

{ #category : 'telling' }
HTTPCacheFakeOrigin >> do: aBlock [
	"The block makes the answer to one request."

	answers add: aBlock
]

{ #category : 'telling' }
HTTPCacheFakeOrigin >> fail [

	self do: [ :request | ConnectionTimedOut signal: 'The server is down' ]
]

{ #category : 'initialization' }
HTTPCacheFakeOrigin >> initialize [

	super initialize.
	answers := OrderedCollection new.
	requests := OrderedCollection new
]

{ #category : 'accessing' }
HTTPCacheFakeOrigin >> requestCount [

	^ requests size
]

{ #category : 'accessing' }
HTTPCacheFakeOrigin >> requests [

	^ requests
]

{ #category : 'answering' }
HTTPCacheFakeOrigin >> send: aRequest [

	requests add: aRequest.
	answers ifEmpty: [ ^ self error: 'No request was expected' ].
	^ answers removeFirst value: aRequest
]
