"
I am a fault that is put into the cache on purpose, to see that a check finds it. I replace one method.

	(HTTPCachePlantedFault named: 'vary') during: [ HTTPCacheConversations replay: input to: output ]

The names: vary (an answer is given to any request for its address), age (the field Age of an answer is not read), renewal (a 304 does not change the stored fields).
"
Class {
	#name : 'HTTPCachePlantedFault',
	#superclass : 'Object',
	#instVars : [
		'target',
		'source'
	],
	#category : 'HTTPCache-Checks-Conversations',
	#package : 'HTTPCache-Checks',
	#tag : 'Conversations'
}

{ #category : 'faults' }
HTTPCachePlantedFault class >> age [
	"The time that an answer spent in other caches is not counted."

	^ self in: HTTPCacheEntry source: 'ageField

	^ 0'
]

{ #category : 'instance creation' }
HTTPCachePlantedFault class >> in: aClass source: aString [

	^ self new target: aClass source: aString
]

{ #category : 'instance creation' }
HTTPCachePlantedFault class >> named: aString [

	^ self perform: aString asSymbol
]

{ #category : 'faults' }
HTTPCachePlantedFault class >> renewal [
	"A 304 makes the stored answer fresh again and changes no field but Date."

	^ self in: HTTPCacheEntry source: 'renewedBy: someFields requestTime: requestSeconds responseTime: responseSeconds

	| renewed |
	renewed := fields copy.
	renewed remove: ''Age''; at: ''Date'' put: (HTTPCacheDate print: responseSeconds).
	^ self copy
		fields: renewed;
		requestTime: requestSeconds;
		responseTime: responseSeconds;
		yourself'
]

{ #category : 'faults' }
HTTPCachePlantedFault class >> vary [
	"An answer is given to any request for its address."

	^ self in: HTTPCacheEntry source: 'matches: aRequest

	^ true'
]

{ #category : 'running' }
HTTPCachePlantedFault >> during: aBlock [
	"The right method comes back at the end."

	| faulty right |
	faulty := target compiler compile: source.
	right := target >> faulty selector.
	^ [
		  target addSelectorSilently: faulty selector withMethod: faulty.
		  aBlock value ] ensure: [ target addSelectorSilently: right selector withMethod: right ]
]

{ #category : 'initialization' }
HTTPCachePlantedFault >> target: aClass source: aString [

	target := aClass.
	source := aString
]
