"
I am the server of a conversation, without a network. At each step I know what I would answer in full and with 304, and give one of them to the request that reaches me. I do the same as checks/conversations/server.mjs, which serves the other cache.

	server := HTTPCacheConversationServer new.
	server step: aDictionary.
	server answer: anHTTPCacheRequest isBehind: false.
	server sent

I remember the requests of a step, to tell what the cache did.
"
Class {
	#name : 'HTTPCacheConversationServer',
	#superclass : 'Object',
	#instVars : [
		'step',
		'sent'
	],
	#category : 'HTTPCache-Checks-Conversations',
	#package : 'HTTPCache-Checks',
	#tag : 'Conversations'
}

{ #category : 'converting' }
HTTPCacheConversationServer class >> dictionaryOf: someFields [
	"Answer the fields by their names in lower case, several lines as one."

	| dictionary |
	dictionary := Dictionary new.
	someFields names do: [ :field | dictionary at: field asLowercase put: (', ' join: (someFields linesAt: field)) ].
	^ dictionary
]

{ #category : 'answering' }
HTTPCacheConversationServer >> answer: aRequest isBehind: aBoolean [

	sent add: (Dictionary new
			 at: 'headers' put: (self class dictionaryOf: aRequest fields);
			 at: 'behind' put: aBoolean;
			 yourself).
	(step at: 'fails') ifTrue: [ ^ ConnectionTimedOut signal: 'The server is down' ].
	((aRequest isGet or: [ aRequest isHead ]) and: [ (self fullAnswer at: 'status') = 200 ]) ifFalse: [ ^ self wholeTo: aRequest ].
	(self isUnchangedFor: aRequest) ifTrue: [ ^ self status: 304 headers: (step at: 'renewal') body: nil ].
	^ (self rangeOf: aRequest) ifNil: [ self wholeTo: aRequest ] ifNotNil: [ :range | self part: range ]
]

{ #category : 'private' }
HTTPCacheConversationServer >> fullAnswer [

	^ step at: 'answer'
]

{ #category : 'private' }
HTTPCacheConversationServer >> isUnchangedFor: aRequest [

	| names since tag modified |
	tag := step at: 'etag'.
	modified := step at: 'modified'.
	names := aRequest fields membersAt: 'If-None-Match'.
	names ifNotEmpty: [
			^ (names includes: '*') or: [
				  tag isNotNil and: [ names anySatisfy: [ :each | (each withoutPrefix: 'W/') = (tag withoutPrefix: 'W/') ] ] ] ].
	since := HTTPCacheDate parse: (aRequest fields at: 'If-Modified-Since' ifAbsent: [ ^ false ]) now: (step at: 'now').
	^ since isNotNil and: [ modified isNotNil and: [ modified <= since ] ]
]

{ #category : 'private' }
HTTPCacheConversationServer >> part: anArray [
	"The first and the last byte that are asked for, counted from 0."

	| body first last |
	body := self fullAnswer at: 'body'.
	first := anArray first.
	last := anArray last min: body size - 1.
	first >= body size ifTrue: [
			^ self
				  status: 416
				  headers: ((self fullAnswer at: 'headers') copyWith: {
							   'Content-Range'.
							   ('bytes */' , body size printString) })
				  body: nil ].
	^ self
		  status: 206
		  headers: ((self fullAnswer at: 'headers') copyWith: {
					   'Content-Range'.
					   ('bytes {1}-{2}/{3}' format: {
							    first.
							    last.
							    body size }) })
		  body: (body copyFrom: first + 1 to: last + 1)
]

{ #category : 'private' }
HTTPCacheConversationServer >> rangeOf: aRequest [
	"Answer the first and the last byte of a single range, or nil."

	| text parts size |
	(aRequest isGet and: [ (aRequest fields includes: 'If-Range') not ]) ifFalse: [ ^ nil ].
	text := aRequest fields at: 'Range' ifAbsent: [ ^ nil ].
	((text beginsWith: 'bytes=') and: [ (text includes: $,) not ]) ifFalse: [ ^ nil ].
	parts := $- split: (text allButFirst: 6).
	size := (self fullAnswer at: 'body') size.
	parts first ifEmpty: [
			^ {
				  (size - parts second asInteger max: 0).
				  (size - 1) } ].
	^ {
		  parts first asInteger.
		  (parts second ifEmpty: [ size - 1 ] ifNotEmpty: [ :last | last asInteger ]) }
]

{ #category : 'accessing' }
HTTPCacheConversationServer >> sent [
	"Answer the fields of each request of this step, and if it was sent behind an answer."

	^ sent asArray
]

{ #category : 'private' }
HTTPCacheConversationServer >> status: anInteger headers: somePairs body: aStringOrNil [

	^ HTTPCacheResponse
		  status: anInteger
		  fields: (HTTPCacheFields withAll: (somePairs collect: [ :each | each first -> each second ]))
		  body: (aStringOrNil ifNotNil: [ HTTPCacheBytesBody on: aStringOrNil asByteArray ])
]

{ #category : 'accessing' }
HTTPCacheConversationServer >> step: aDictionary [

	step := aDictionary.
	sent := OrderedCollection new
]

{ #category : 'private' }
HTTPCacheConversationServer >> wholeTo: aRequest [

	| status |
	status := self fullAnswer at: 'status'.
	^ self
		  status: status
		  headers: (self fullAnswer at: 'headers')
		  body: ((aRequest isHead or: [ status = 204 ]) ifFalse: [ self fullAnswer at: 'body' ])
]
