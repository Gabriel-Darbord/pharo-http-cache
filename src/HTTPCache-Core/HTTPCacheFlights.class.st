"
I know which addresses are asked for at this moment, so that several processes that want the same send one request (RFC 9111 section 4, ""collapse requests"").
"
Class {
	#name : 'HTTPCacheFlights',
	#superclass : 'Object',
	#instVars : [
		'flights',
		'mutex'
	],
	#category : 'HTTPCache-Core-Engine',
	#package : 'HTTPCache-Core',
	#tag : 'Engine'
}

{ #category : 'initialization' }
HTTPCacheFlights >> initialize [

	super initialize.
	flights := Dictionary new.
	mutex := Mutex new
]

{ #category : 'accessing' }
HTTPCacheFlights >> land: aFlight [

	mutex critical: [ (flights at: aFlight url ifAbsent: [ nil ]) == aFlight ifTrue: [ flights removeKey: aFlight url ] ].
	aFlight land
]

{ #category : 'accessing' }
HTTPCacheFlights >> lead: aUrl ifTaken: aBlock [
	"Answer a new flight that the active process leads. When there is one for this address already, answer what the block answers for it."

	| taken new |
	mutex critical: [
			taken := flights at: aUrl ifAbsent: [ nil ].
			taken ifNil: [ new := flights at: aUrl put: (HTTPCacheFlight to: aUrl) ] ].
	^ taken ifNil: [ new ] ifNotNil: [ aBlock value: taken ]
]

{ #category : 'accessing' }
HTTPCacheFlights >> size [

	^ flights size
]
