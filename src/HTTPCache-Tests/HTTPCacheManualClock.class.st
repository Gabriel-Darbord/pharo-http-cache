"
I am a clock that a test sets. My microseconds grow each time they are asked for, so that two events have an order.

	clock := HTTPCacheManualClock new.
	clock advance: 60.
	clock now
"
Class {
	#name : 'HTTPCacheManualClock',
	#superclass : 'HTTPCacheClock',
	#instVars : [
		'seconds',
		'count'
	],
	#category : 'HTTPCache-Tests-Support',
	#package : 'HTTPCache-Tests',
	#tag : 'Support'
}

{ #category : 'accessing' }
HTTPCacheManualClock >> advance: anInteger [

	seconds := seconds + anInteger
]

{ #category : 'initialization' }
HTTPCacheManualClock >> initialize [

	super initialize.
	seconds := 1700000000.
	count := 0
]

{ #category : 'accessing' }
HTTPCacheManualClock >> microseconds [

	count := count + 1.
	^ seconds * 1000000 + (count \\ 1000000)
]

{ #category : 'accessing' }
HTTPCacheManualClock >> now [

	^ seconds
]

{ #category : 'accessing' }
HTTPCacheManualClock >> now: anInteger [

	seconds := anInteger
]
