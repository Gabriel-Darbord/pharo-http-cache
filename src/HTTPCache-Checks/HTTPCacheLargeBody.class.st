"
I read an answer through the cache on disk with a streaming client, and keep only its size and its checksum. checks/memory/large.mjs looks at the memory of the image meanwhile.

	HTTPCacheLargeBody read: 'http://localhost:8000/large' folder: 'cache' megabytes: 3000
"
Class {
	#name : 'HTTPCacheLargeBody',
	#superclass : 'Object',
	#instVars : [
		'size',
		'checksum'
	],
	#category : 'HTTPCache-Checks-Servers',
	#package : 'HTTPCache-Checks',
	#tag : 'Servers'
}

{ #category : 'running' }
HTTPCacheLargeBody class >> read: aUrl folder: aPath megabytes: anInteger [
	"Read it twice, and write what came on the standard output."

	| cache client |
	cache := HTTPCache onDisk: aPath asFileReference.
	cache sizeLimit: anInteger * 1024 * 1024.
	client := cache newClient.
	client
		streaming: true;
		url: aUrl.
	2 timesRepeat: [ (self new readFrom: client get) reportFromStore: client event decision usesStore ]
]

{ #category : 'printing' }
HTTPCacheLargeBody >> printOn: aStream [

	aStream
		print: size;
		nextPutAll: ' bytes with checksum ';
		print: (checksum bitXor: 16rFFFFFFFF)
]

{ #category : 'reading' }
HTTPCacheLargeBody >> readFrom: aStream [

	| buffer count |
	buffer := ByteArray new: 65536.
	size := 0.
	checksum := 16rFFFFFFFF.
	[ (count := aStream readInto: buffer startingAt: 1 count: buffer size) > 0 ] whileTrue: [
			size := size + count.
			checksum := ZipWriteStream
				            updateCrc: checksum
				            from: 1
				            to: count
				            in: buffer ]
]

{ #category : 'printing' }
HTTPCacheLargeBody >> reportFromStore: aBoolean [

	Stdio stdout
		nextPutAll: 'read ';
		print: self;
		nextPutAll: ', ';
		nextPutAll: (aBoolean
				 ifTrue: [ 'from the store' ]
				 ifFalse: [ 'from the server' ]);
		lf;
		flush
]
