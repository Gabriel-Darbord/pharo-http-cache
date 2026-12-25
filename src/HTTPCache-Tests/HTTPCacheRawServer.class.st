"
I am a server that does not read HTTP. I give each connection to a block, as a binary stream, and close it afterwards. So a test can see the bytes that came, and answer what a ZnServer never sends.

	(HTTPCacheRawServer on: 8080)
		onConnection: [ :stream | stream nextPutAll: 'HTTP/1.1 200 OK' asByteArray ];
		start
"
Class {
	#name : 'HTTPCacheRawServer',
	#superclass : 'ZnManagingMultiThreadedServer',
	#instVars : [
		'connectionBlock'
	],
	#category : 'HTTPCache-Tests-Support',
	#package : 'HTTPCache-Tests',
	#tag : 'Support'
}

{ #category : 'request handling' }
HTTPCacheRawServer >> executeOneRequestResponseOn: aStream [

	connectionBlock value: aStream.
	aStream flush.
	^ true
]

{ #category : 'accessing' }
HTTPCacheRawServer >> onConnection: aBlock [

	connectionBlock := aBlock
]
