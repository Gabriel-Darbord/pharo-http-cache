"
I run against the HTTP/2 server in checks/memory/large.mjs. Only that check loads pharo-http2. The server holds back bytes, resets streams and finally stops listening so the client cannot reconnect.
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
HTTPCacheHTTP2Check >> checkEntryLimit [
	"Refuse at the headers, before reserving space or making anyone wait."

	| stream |
	cache store entryLimit: 5.
	[
		stream := self get: '/oversize'.
		self assert: stream size equals: 6.
		self assert: cache log last verdict reason rule name equals: #tooLarge.
		self assert: cache flights size equals: 0.
		self assert: stream upToEnd equals: 'abcdef' asByteArray ] ensure: [ cache store entryLimit: nil ]
]

{ #category : 'checking' }
HTTPCacheHTTP2Check >> checkStaleIfError [
	"The second request is reset before its headers. The server stops listening and the third cannot connect."

	self assert: (self get: '/failure') upToEnd equals: 'old' asByteArray.
	2 timesRepeat: [
			self assert: (self get: '/failure') upToEnd equals: 'old' asByteArray.
			self assert: cache log last notes last rule name equals: #staleIfError.
			client close ].
	self should: [ self get: '/missing' ] raise: (self class environment at: #H2TransportError)
]

{ #category : 'checking' }
HTTPCacheHTTP2Check >> checkStreams [

	| other cancelled reset empty |
	other := self get: '/other'.
	self assert: (other next: 2) equals: 'ab' asByteArray.
	cancelled := self get: '/cancel'.
	self assert: cancelled next equals: 97.
	self checkWaiterFor: '/cancel' while: [ cancelled close ].
	empty := self get: '/empty'.
	reset := self get: '/reset'.
	self assert: (reset next: 3) equals: 'abc' asByteArray.
	self checkWaiterFor: '/reset' while: [
			self assert: (self get: '/release') upToEnd equals: 'ok' asByteArray.
			self
				should: [ reset atEnd ]
				raise: (self class environment at: #H2StreamEnded)
				withExceptionDo: [ :error | self assert: error code equals: (self class environment at: #H2ErrorCode) internalError ] ].
	self should: [ empty upToEnd ] raise: (self class environment at: #H2StreamEnded).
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
		self checkEntryLimit.
		2 timesRepeat: [ (HTTPCacheLargeBody new readFrom: (self get: '/large')) reportFromStore: cache log last isHit ].
		self checkStaleIfError ] ensure: [ client close ]
]
