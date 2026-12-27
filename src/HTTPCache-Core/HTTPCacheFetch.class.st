"
I decide to send the request to the server. My forwardReason is the word of RFC 9211 for why: uri-miss, vary-miss, stale, partial, request, method or bypass.

My entry, if there is one, is a stored answer that cannot be used now, but perhaps when the server fails.
"
Class {
	#name : 'HTTPCacheFetch',
	#superclass : 'HTTPCacheDecision',
	#instVars : [
		'forwardReason'
	],
	#category : 'HTTPCache-Core-Rules',
	#package : 'HTTPCache-Core',
	#tag : 'Rules'
}

{ #category : 'instance creation' }
HTTPCacheFetch class >> forwardReason: aString reason: aReason entry: anEntry [

	^ self new
		  reason: aReason entry: anEntry;
		  forwardReason: aString;
		  yourself
]

{ #category : 'instance creation' }
HTTPCacheFetch class >> renewing: anEntry forwardReason: aString reason: aReason [
	"Ask if it has changed where the stored answer has a validator, else ask for a new one."

	^ (anEntry hasValidator
		   ifTrue: [ HTTPCacheValidate ]
		   ifFalse: [ self ]) forwardReason: aString reason: aReason entry: anEntry
]

{ #category : 'visiting' }
HTTPCacheFetch >> executeOn: anExchange [

	^ anExchange fetch: self
]

{ #category : 'accessing' }
HTTPCacheFetch >> forwardReason [

	^ forwardReason
]

{ #category : 'accessing' }
HTTPCacheFetch >> forwardReason: aString [

	forwardReason := aString
]

{ #category : 'testing' }
HTTPCacheFetch >> isCollapsible [
	"Not when the answer to another request may not be used without asking."

	^ (#( 'uri-miss' 'vary-miss' 'stale' ) includes: forwardReason) and: [ (reason isRule: #responseNoCache) not ]
]

{ #category : 'requests' }
HTTPCacheFetch >> requestFrom: aRequest [
	"Answer the request to send."

	^ aRequest
]

{ #category : 'testing' }
HTTPCacheFetch >> validatesEntry [
	"Does the request that I send carry the validators of my entry?"

	^ false
]

{ #category : 'accessing' }
HTTPCacheFetch >> verb [

	^ 'fetch'
]

{ #category : 'converting' }
HTTPCacheFetch >> writeCacheStatusOn: aStream [

	aStream
		nextPutAll: '; fwd=';
		nextPutAll: forwardReason
]
