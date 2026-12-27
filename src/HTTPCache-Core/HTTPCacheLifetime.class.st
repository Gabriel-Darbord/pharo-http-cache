"
I am how long an answer is fresh, and where that comes from: the server said it, or the cache guessed it (RFC 9111 section 4.2.1 and 4.2.2).
"
Class {
	#name : 'HTTPCacheLifetime',
	#superclass : 'Object',
	#instVars : [
		'seconds',
		'reason',
		'isExplicit'
	],
	#category : 'HTTPCache-Core-Rules',
	#package : 'HTTPCache-Core',
	#tag : 'Rules'
}

{ #category : 'instance creation' }
HTTPCacheLifetime class >> explicit: seconds rule: aSymbol [

	^ self new seconds: seconds reason: (HTTPCacheReason rule: aSymbol) isExplicit: true
]

{ #category : 'instance creation' }
HTTPCacheLifetime class >> guessed: seconds detail: aString [

	^ self new seconds: seconds reason: (HTTPCacheReason rule: #heuristic detail: aString) isExplicit: false
]

{ #category : 'testing' }
HTTPCacheLifetime >> isExplicit [
	"Did the server say it? Else the cache guessed it."

	^ isExplicit
]

{ #category : 'printing' }
HTTPCacheLifetime >> printOn: aStream [

	aStream
		print: seconds;
		nextPutAll: ' seconds, ';
		print: reason
]

{ #category : 'accessing' }
HTTPCacheLifetime >> reason [

	^ reason
]

{ #category : 'accessing' }
HTTPCacheLifetime >> seconds [

	^ seconds
]

{ #category : 'initialization' }
HTTPCacheLifetime >> seconds: anInteger reason: aReason isExplicit: aBoolean [

	seconds := anInteger.
	reason := aReason.
	isExplicit := aBoolean
]
