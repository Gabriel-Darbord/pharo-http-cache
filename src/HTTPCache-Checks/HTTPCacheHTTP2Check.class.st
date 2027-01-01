"
I run against the HTTP/2 server in checks/memory/large.mjs. Only that check loads pharo-http2. The server holds back the ends of three answers until asked to release them.
"
Class {
	#name : 'HTTPCacheHTTP2Check',
	#superclass : 'TestAsserter',
	#instVars : [
		'cache',
		'client'
	],
	#category : 'HTTPCache-Checks-Servers',
	#package : 'HTTPCache-Checks',
	#tag : 'Servers'
}

{ #category : 'running' }
HTTPCacheHTTP2Check class >> read: aUrl folder: aPath megabytes: anInteger [

	^ self new read: aUrl folder: aPath megabytes: anInteger
]

{ #category : 'checking' }
HTTPCacheHTTP2Check >> checkStreams [

	| other cancelled reset |
	other := self get: '/other'.
	self assert: (other next: 2) equals: 'ab' asByteArray.
	cancelled := self get: '/cancel'.
	self assert: cancelled next equals: 97.
	self checkWaiterFor: '/cancel' while: [ cancelled close ].
	reset := self get: '/reset'.
	self assert: (reset next: 3) equals: 'abc' asByteArray.
	self checkWaiterFor: '/reset' while: [
			self assert: (self get: '/release') upToEnd equals: 'ok' asByteArray.
			self
				should: [ reset atEnd ]
				raise: (self class environment at: #H2StreamEnded)
				withExceptionDo: [ :error | self assert: error code equals: (self class environment at: #H2ErrorCode) internalError ] ].
	self assert: other upToEnd equals: 'cdef' asByteArray.
	self assert: (self get: '/other') upToEnd equals: 'abcdef' asByteArray.
	self assert: cache log last isHit
]

{ #category : 'checking' }
HTTPCacheHTTP2Check >> checkValidation [

	2 timesRepeat: [ self assert: (self get: '/stale') upToEnd equals: 'complete' asByteArray ].
	self assert: cache log last forwardStatus equals: 304
]

{ #category : 'checking' }
HTTPCacheHTTP2Check >> checkWaiterFor: aPath while: aBlock [
	"The next reader must wake before the normal timeout and fetch a complete replacement."

	| done bytes |
	done := Semaphore new.
	[
		bytes := (self get: aPath) upToEnd.
		done signal ] forkAt: Processor activePriority + 1.
	self deny: done isSignaled.
	aBlock value.
	self deny: (done waitTimeoutSeconds: 5).
	self assert: bytes equals: 'retry' asByteArray.
	self assert: (self get: aPath) upToEnd equals: bytes.
	self assert: cache log last isHit
]

{ #category : 'private' }
HTTPCacheHTTP2Check >> get: aPath [

	^ (cache streamHTTP2: (client request: #GET path: aPath) through: client) entity stream
]

{ #category : 'running' }
HTTPCacheHTTP2Check >> read: aUrl folder: aPath megabytes: anInteger [

	cache := HTTPCache onDisk: aPath asFileReference.
	cache sizeLimit: anInteger * 1024 * 1024.
	client := (self class environment at: #H2Client) to: aUrl.
	[
		self checkStreams.
		self checkValidation.
		2 timesRepeat: [ (HTTPCacheLargeBody new readFrom: (self get: '/large')) reportFromStore: cache log last isHit ] ] ensure: [
		client close ]
]
