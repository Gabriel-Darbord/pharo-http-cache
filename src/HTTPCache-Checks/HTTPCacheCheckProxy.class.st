"
I am the proxy as the scripts in the folder checks start it: from a command line, on a port that is free.

	HTTPCacheCheckProxy serve: 'shared' origin: 'http://localhost:8000' folder: 'cache' megabytes: 256

The kinds: off (nothing is kept), private and shared (on disk), memory (shared, in memory). I write ""listening"" and my port when I am ready. I do not come back: who started me ends me.
"
Class {
	#name : 'HTTPCacheCheckProxy',
	#superclass : 'HTTPCacheProxy',
	#category : 'HTTPCache-Checks-Servers',
	#package : 'HTTPCache-Checks',
	#tag : 'Servers'
}

{ #category : 'private' }
HTTPCacheCheckProxy class >> cacheOfKind: aKind folder: aPath megabytes: anInteger [
	"A test of cache-tests wants a stale answer when the server goes away, which the cache gives only when it is told to."

	| cache |
	cache := aKind = 'memory'
		         ifTrue: [ HTTPCache inMemory ]
		         ifFalse: [
				         (HTTPCache onDisk: aPath asFileReference)
					         sizeLimit: anInteger * 1024 * 1024;
					         yourself ].
	cache staleWhenUnreachable: 1 day.
	aKind = 'private' ifFalse: [ cache beShared ].
	aKind = 'off' ifTrue: [ cache switchOff ].
	^ cache
]

{ #category : 'running' }
HTTPCacheCheckProxy class >> serve: aKind origin: aUrl folder: aPath megabytes: anInteger [
	"A test client can open more connections than the 32 that Zinc allows, when the machine is slow. The 503 that it then gets would count as a failure of the cache."

	| proxy |
	Smalltalk vm maxExternalSemaphoresSilently: 1024.
	proxy := self on: 0 origin: aUrl.
	proxy
		maximumNumberOfConcurrentConnections: 128;
		cache: (self cacheOfKind: aKind folder: aPath megabytes: anInteger);
		start.
	Stdio stdout
		nextPutAll: 'listening ';
		print: proxy port;
		lf;
		flush.
	[ 1 minute wait ] repeat
]
