"
I send a request on a connection of its own, and answer the answer while its body is still on the way. The connection closes when the body was read or closed.

	HTTPCacheSender new send: (HTTPCacheRequest method: 'GET' url: 'https://example.org/')

I follow no redirect, keep no cookie, and send nothing twice. For all that, use a ZnClient: see HTTPCache>>newClient.
"
Class {
	#name : 'HTTPCacheSender',
	#superclass : 'Object',
	#instVars : [
		'timeout'
	],
	#category : 'HTTPCache-Core-Wire',
	#package : 'HTTPCache-Core',
	#tag : 'Wire'
}

{ #category : 'private' }
HTTPCacheSender >> close: aStream [

	[ aStream close ]
		on: NetworkError , PrimitiveFailed
		do: [ :error | error return: nil ]
]

{ #category : 'private' }
HTTPCacheSender >> connectTo: aZnUrl [

	| stream |
	ZnConnectionTimeout value: timeout during: [
			stream := ZnNetworkingUtils socketStreamToUrl: aZnUrl.
			aZnUrl hasSecureScheme ifTrue: [
					stream sslSession serverName: aZnUrl host.
					stream connect ] ].
	^ stream
]

{ #category : 'initialization' }
HTTPCacheSender >> initialize [

	super initialize.
	timeout := 30
]

{ #category : 'sending' }
HTTPCacheSender >> send: aRequest [
	"The address after the origin is not decoded: it can have any bytes."

	| stream wire response |
	stream := self connectTo: aRequest origin asZnUrl.
	wire := HTTPCacheWire on: stream.
	response := [
		            wire writeRequest: aRequest.
		            wire readResponseTo: aRequest ] ifCurtailed: [ self close: stream ].
	response body ifNil: [ self close: stream ] ifNotNil: [ :body | body endAction: [ :isComplete | self close: stream ] ].
	^ response
]

{ #category : 'accessing' }
HTTPCacheSender >> timeout: seconds [

	timeout := seconds
]
