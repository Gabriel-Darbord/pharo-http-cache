"
I say whether an answer can be kept, and why: see HTTPCachePolicy>>verdictOn:to:.
"
Class {
	#name : 'HTTPCacheVerdict',
	#superclass : 'Object',
	#instVars : [
		'isStorable',
		'reason'
	],
	#category : 'HTTPCache-Core-Rules',
	#package : 'HTTPCache-Core',
	#tag : 'Rules'
}

{ #category : 'instance creation' }
HTTPCacheVerdict class >> keep: aSymbol [

	^ self new isStorable: true reason: (HTTPCacheReason rule: aSymbol)
]

{ #category : 'instance creation' }
HTTPCacheVerdict class >> keep: aSymbol detail: aString [

	^ self new isStorable: true reason: (HTTPCacheReason rule: aSymbol detail: aString)
]

{ #category : 'instance creation' }
HTTPCacheVerdict class >> refuse: aSymbol [

	^ self refuse: aSymbol detail: ''
]

{ #category : 'instance creation' }
HTTPCacheVerdict class >> refuse: aSymbol detail: aString [

	^ self new isStorable: false reason: (HTTPCacheReason rule: aSymbol detail: aString)
]

{ #category : 'testing' }
HTTPCacheVerdict >> isStorable [

	^ isStorable
]

{ #category : 'initialization' }
HTTPCacheVerdict >> isStorable: aBoolean reason: aReason [

	isStorable := aBoolean.
	reason := aReason
]

{ #category : 'printing' }
HTTPCacheVerdict >> printOn: aStream [

	aStream
		nextPutAll: (isStorable
				 ifTrue: [ 'keep, ' ]
				 ifFalse: [ 'do not keep, ' ]);
		print: reason
]

{ #category : 'accessing' }
HTTPCacheVerdict >> reason [

	^ reason
]
