"
I tell the time as whole seconds since 1970. A cache asks me and nobody else, so a check can give it a clock of its own.

	HTTPCacheClock new now
"
Class {
	#name : 'HTTPCacheClock',
	#superclass : 'Object',
	#category : 'HTTPCache-Core-Rules',
	#package : 'HTTPCache-Core',
	#tag : 'Rules'
}

{ #category : 'accessing' }
HTTPCacheClock >> microseconds [
	"Answer the time in microseconds since 1970. The system counts from 1901."

	^ Time primUTCMicrosecondsClock - 2177452800000000
]

{ #category : 'accessing' }
HTTPCacheClock >> now [

	^ self microseconds // 1000000
]
