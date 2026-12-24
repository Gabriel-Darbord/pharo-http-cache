"
I am an answer: what came from the network, or what a cache gives.

	HTTPCacheResponse status: 200 fields: (HTTPCacheFields new add: 'Cache-Control' value: 'max-age=60'; yourself) body: (HTTPCacheBytesBody on: 'hello' asByteArray)

When a cache gave me, my event tells why: see HTTPCacheEvent.
"
Class {
	#name : 'HTTPCacheResponse',
	#superclass : 'HTTPCacheMessage',
	#instVars : [
		'status',
		'reason',
		'event'
	],
	#category : 'HTTPCache-Core-Messages',
	#package : 'HTTPCache-Core',
	#tag : 'Messages'
}

{ #category : 'instance creation' }
HTTPCacheResponse class >> status: anInteger fields: someFields body: aBody [

	^ self new
		  status: anInteger;
		  fields: someFields;
		  body: aBody;
		  yourself
]

{ #category : 'accessing' }
HTTPCacheResponse >> contents [
	"Read my whole body, and answer its bytes."

	^ body ifNil: [ #[  ] ] ifNotNil: [ body upToEnd ]
]

{ #category : 'accessing' }
HTTPCacheResponse >> directives [

	^ HTTPCacheDirectives fromLines: (fields linesAt: 'Cache-Control')
]

{ #category : 'accessing' }
HTTPCacheResponse >> event [
	"Answer why a cache gave me, or nil when none did."

	^ event
]

{ #category : 'accessing' }
HTTPCacheResponse >> event: anEvent [

	event := anEvent
]

{ #category : 'testing' }
HTTPCacheResponse >> isError [
	"The statuses that count as a failure of the server (RFC 5861 section 4)."

	^ #( 500 502 503 504 ) includes: status
]

{ #category : 'testing' }
HTTPCacheResponse >> isInterim [

	^ status < 200
]

{ #category : 'testing' }
HTTPCacheResponse >> isNonError [

	^ status between: 200 and: 399
]

{ #category : 'testing' }
HTTPCacheResponse >> isNotModified [

	^ status = 304
]

{ #category : 'testing' }
HTTPCacheResponse >> isPartial [

	^ status = 206
]

{ #category : 'testing' }
HTTPCacheResponse >> neverHasBody [

	^ self isInterim or: [ status = 204 or: [ status = 304 ] ]
]

{ #category : 'printing' }
HTTPCacheResponse >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: status;
		nextPut: $)
]

{ #category : 'accessing' }
HTTPCacheResponse >> reason [

	^ reason ifNil: [ reason := ZnConstants httpStatusCodes at: status ifAbsent: [ '' ] ]
]

{ #category : 'accessing' }
HTTPCacheResponse >> reason: aString [

	reason := aString
]

{ #category : 'accessing' }
HTTPCacheResponse >> status [

	^ status
]

{ #category : 'accessing' }
HTTPCacheResponse >> status: anInteger [

	status := anInteger
]
