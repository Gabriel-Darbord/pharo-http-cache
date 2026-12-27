Extension { #name : 'Socket' }

{ #category : '*HTTPCache-Proxy' }
Socket >> resetUnlessDone: aBlock [
	"A connection that closes before the block is done is reset and not ended, so that the other side sees an error. This holds too when another process closes me, or when the image is killed, because the system then closes me. The bytes are a struct linger: at first on with a time of 0, afterwards off. It is me who closes when the block fails, because destroy, which Zinc sends when the other side does not send any more, would set the option back."

	| result |
	self primSocket: socketHandle setOption: 'SO_LINGER' value: #[ 1 0 0 0 0 0 0 0 ].
	result := aBlock ifCurtailed: [ self isValid ifTrue: [ self close ] ].
	self isValid ifTrue: [ self primSocket: socketHandle setOption: 'SO_LINGER' value: #[ 0 0 0 0 0 0 0 0 ] ].
	^ result
]
