"
I am what a cache does with a request, and why. My subclasses are the kinds of decisions. HTTPCachePolicy makes me, and an HTTPCacheExchange follows me.

	(policy decide: aRequest among: #() at: now) reason description
"
Class {
	#name : 'HTTPCacheDecision',
	#superclass : 'Object',
	#instVars : [
		'reason',
		'entry'
	],
	#category : 'HTTPCache-Core-Rules',
	#package : 'HTTPCache-Core',
	#tag : 'Rules'
}

{ #category : 'instance creation' }
HTTPCacheDecision class >> rule: aSymbol detail: aString entry: anEntry [

	^ self new reason: (HTTPCacheReason rule: aSymbol detail: aString) entry: anEntry
]

{ #category : 'accessing' }
HTTPCacheDecision >> entry [
	"Answer the stored answer that I speak of, or nil."

	^ entry
]

{ #category : 'visiting' }
HTTPCacheDecision >> executeOn: anExchange [

	^ self subclassResponsibility
]

{ #category : 'testing' }
HTTPCacheDecision >> isCollapsible [
	"Can the answer to the same request of another process do for this one?"

	^ false
]

{ #category : 'printing' }
HTTPCacheDecision >> printOn: aStream [

	aStream
		nextPutAll: self verb;
		nextPutAll: ', ';
		print: reason
]

{ #category : 'accessing' }
HTTPCacheDecision >> reason [

	^ reason
]

{ #category : 'initialization' }
HTTPCacheDecision >> reason: aReason entry: anEntry [

	reason := aReason.
	entry := anEntry
]

{ #category : 'testing' }
HTTPCacheDecision >> sendsBehind [
	"Is the server asked after the answer is given?"

	^ false
]

{ #category : 'testing' }
HTTPCacheDecision >> usesStore [
	"Is the server left alone, at least for this answer?"

	^ false
]

{ #category : 'accessing' }
HTTPCacheDecision >> verb [
	"Answer in one word what I decide."

	^ self subclassResponsibility
]

{ #category : 'converting' }
HTTPCacheDecision >> withoutBackground [
	"Answer what to do where nothing can be sent behind the answer."

	^ self
]

{ #category : 'converting' }
HTTPCacheDecision >> writeCacheStatusOn: aStream [
	"Write the parameter hit or fwd of RFC 9211."

	aStream nextPutAll: '; hit'
]
