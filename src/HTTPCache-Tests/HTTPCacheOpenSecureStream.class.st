"
I am the stream that Zinc uses for TLS, with a session that encrypts nothing. My buffers and my end are those of a real one.

	HTTPCacheOpenSecureStream on: aSocket
"
Class {
	#name : 'HTTPCacheOpenSecureStream',
	#superclass : 'ZdcSecureSocketStream',
	#category : 'HTTPCache-Tests-Parts',
	#package : 'HTTPCache-Tests',
	#tag : 'Parts'
}

{ #category : 'accessing' }
HTTPCacheOpenSecureStream >> sslSessionClass [

	^ HTTPCacheOpenSession
]
