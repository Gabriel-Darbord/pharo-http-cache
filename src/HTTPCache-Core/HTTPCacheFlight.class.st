"
I am a request on its way, that others wait for. I land when its answer is stored, or as soon as it is known that it will not be.
"
Class {
	#name : 'HTTPCacheFlight',
	#superclass : 'Object',
	#instVars : [
		'url',
		'leader',
		'isLanded',
		'semaphore'
	],
	#category : 'HTTPCache-Core-Engine',
	#package : 'HTTPCache-Core',
	#tag : 'Engine'
}

{ #category : 'instance creation' }
HTTPCacheFlight class >> to: aUrl [

	^ self new url: aUrl
]

{ #category : 'testing' }
HTTPCacheFlight >> isLedByMe [

	^ leader == Processor activeProcess
]

{ #category : 'waiting' }
HTTPCacheFlight >> land [

	isLanded := true.
	semaphore signal
]

{ #category : 'accessing' }
HTTPCacheFlight >> url [

	^ url
]

{ #category : 'initialization' }
HTTPCacheFlight >> url: aUrl [

	url := aUrl.
	leader := Processor activeProcess.
	isLanded := false.
	semaphore := Semaphore new
]

{ #category : 'waiting' }
HTTPCacheFlight >> waitAtMost: aDuration [
	"Who wakes up wakes the next one."

	isLanded ifTrue: [ ^ self ].
	(semaphore waitTimeoutSeconds: aDuration asSeconds) ifFalse: [ semaphore signal ]
]
