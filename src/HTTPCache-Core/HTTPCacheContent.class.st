"
I am the content of a stored answer. I open as a body as often as asked.

	(entry content openFrom: 0 to: 99) upToEnd
"
Class {
	#name : 'HTTPCacheContent',
	#superclass : 'Object',
	#category : 'HTTPCache-Core-Bodies',
	#package : 'HTTPCache-Core',
	#tag : 'Bodies'
}

{ #category : 'testing' }
HTTPCacheContent >> isInline [
	"Are my bytes in memory, so that they are written together with the fields?"

	^ self subclassResponsibility
]

{ #category : 'opening' }
HTTPCacheContent >> open [

	^ self openFrom: 0 to: self size - 1
]

{ #category : 'opening' }
HTTPCacheContent >> openFrom: firstIndex to: lastIndex [
	"Answer a body with these bytes, counted from 0."

	^ self subclassResponsibility
]

{ #category : 'accessing' }
HTTPCacheContent >> size [

	^ self subclassResponsibility
]
