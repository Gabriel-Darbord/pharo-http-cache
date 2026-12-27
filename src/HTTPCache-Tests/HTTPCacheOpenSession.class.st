"
I stand for the TLS session of a connection, and I change no byte: what I am given as encrypted is the text. So a test can read through the TLS stream of Zinc without a certificate. See HTTPCacheOpenSecureStream.
"
Class {
	#name : 'HTTPCacheOpenSession',
	#superclass : 'Object',
	#category : 'HTTPCache-Tests-Parts',
	#package : 'HTTPCache-Tests',
	#tag : 'Parts'
}

{ #category : 'operations' }
HTTPCacheOpenSession >> decrypt: aByteArray from: start to: stop into: anotherByteArray [
	"Answer how many bytes there are."

	anotherByteArray
		replaceFrom: 1
		to: stop - start + 1
		with: aByteArray
		startingAt: start.
	^ stop - start + 1
]

{ #category : 'operations' }
HTTPCacheOpenSession >> destroy [
	"I hold nothing."

	
]

{ #category : 'testing' }
HTTPCacheOpenSession >> isConnected [

	^ true
]
