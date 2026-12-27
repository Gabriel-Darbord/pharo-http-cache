"
I read and write HTTP/1.1 messages on a binary stream, such as a socket stream.

	wire := HTTPCacheWire on: aSocketStream.
	wire writeRequest: aRequest.
	response := wire readResponseTo: aRequest

Zinc has classes for this. A cache needs four things that they do not give: the bytes of the content as they came, with their content coding; an error when a connection closes too early; interim answers; methods and statuses that nobody registered.
"
Class {
	#name : 'HTTPCacheWire',
	#superclass : 'Object',
	#instVars : [
		'stream',
		'isOldPeer',
		'keepsConnection'
	],
	#category : 'HTTPCache-Core-Wire',
	#package : 'HTTPCache-Core',
	#tag : 'Wire'
}

{ #category : 'instance creation' }
HTTPCacheWire class >> on: aBinaryStream [

	^ self new on: aBinaryStream
]

{ #category : 'private - writing' }
HTTPCacheWire >> addProxyAuthorizationFor: aRequest to: someFields [

	(self goesThroughProxy: aRequest) ifFalse: [ ^ self ].
	(ZnNetworkingUtils proxyAuthorizationHeaderValueToUrl: aRequest origin asZnUrl) ifNotNil: [ :value |
		someFields at: 'Proxy-Authorization' put: value ]
]

{ #category : 'testing' }
HTTPCacheWire >> allowsAnotherAfter: aResponse [
	"RFC 9112 section 9.3. A body without a size ends when the connection does."

	isOldPeer ifTrue: [ ^ false ].
	(aResponse fields includesMember: 'close' at: 'Connection') ifTrue: [ ^ false ].
	^ aResponse body isNil or: [
		  (aResponse fields includes: 'Content-Length') or: [ aResponse fields includesMember: 'chunked' at: 'Transfer-Encoding' ] ]
]

{ #category : 'private - reading' }
HTTPCacheWire >> bodyWith: someFields untilClose: aBoolean [
	"RFC 9112 section 6.3. A Transfer-Encoding that names nothing counts as none."

	| codings lengths |
	codings := someFields membersAt: 'Transfer-Encoding'.
	codings ifNotEmpty: [
			(codings last sameAs: 'chunked') ifTrue: [ ^ HTTPCacheChunkedBody on: stream ].
			aBoolean ifTrue: [ ^ HTTPCacheUntilCloseBody on: stream ].
			ZnParseError signal: 'The transfer coding of a request does not end with chunked' ].
	lengths := (someFields membersAt: 'Content-Length') asSet.
	lengths ifEmpty: [ ^ aBoolean ifTrue: [ HTTPCacheUntilCloseBody on: stream ] ].
	(lengths size = 1 and: [ HTTPCacheDirectives isNumber: lengths anyOne ]) ifFalse: [
		ZnParseError signal: 'Content-Length is no number' ].
	^ HTTPCacheLengthBody on: stream size: lengths anyOne asInteger
]

{ #category : 'testing' }
HTTPCacheWire >> goesThroughProxy: aRequest [

	ZnNetworkingUtils default isProxySet ifFalse: [ ^ false ].
	^ (aRequest url beginsWith: 'http:') and: [ ZnNetworkingUtils shouldProxyUrl: aRequest origin asZnUrl ]
]

{ #category : 'private - reading' }
HTTPCacheWire >> is: aTarget aboutServerFor: aMethod [
	"RFC 9112 section 3.2.4: a star, or a whole address with neither a path nor a query."

	aMethod = 'OPTIONS' ifFalse: [ ^ false ].
	aTarget = '*' ifTrue: [ ^ true ].
	^ (aTarget includesSubstring: '://') and: [
		  ((aTarget copyAfter: $:) allButFirst: 2) noneSatisfy: [ :each | '/?' includes: each ] ]
]

{ #category : 'testing' }
HTTPCacheWire >> isOldPeer [
	"Was the last request of HTTP/1.0? Then the peer does not know the chunked coding, and the connection closes after the answer."

	^ isOldPeer
]

{ #category : 'accessing' }
HTTPCacheWire >> keepsConnection [
	"May another request follow on this connection, once the body of the answer was read?"

	^ keepsConnection
]

{ #category : 'accessing' }
HTTPCacheWire >> keepsConnection: aBoolean [
	"Before a request: say whether the connection should stay open after the answer."

	keepsConnection := aBoolean
]

{ #category : 'private - reading' }
HTTPCacheWire >> lineLimit [

	^ 65536
]

{ #category : 'private - reading' }
HTTPCacheWire >> nextLine [
	"Answer the next line, each byte as the character of the same number, or nil when the stream is at its end. A CR alone does not end a line, and becomes a space (RFC 9112 section 2.2)."

	| line byte |
	byte := stream next ifNil: [ ^ nil ].
	line := WriteStream on: (String new: 80).
	[ byte = 10 ] whileFalse: [
			line position > self lineLimit ifTrue: [ ZnParseError signal: 'A line is too long' ].
			line nextPut: (Character value: byte).
			byte := stream next ifNil: [ ConnectionClosed signal: 'The connection closed inside of a line' ] ].
	^ (line contents withoutSuffix: String cr) copyReplaceAll: String cr with: ' '
]

{ #category : 'initialization' }
HTTPCacheWire >> on: aBinaryStream [

	stream := aBinaryStream.
	isOldPeer := false.
	keepsConnection := false
]

{ #category : 'private - reading' }
HTTPCacheWire >> pathIn: aTarget for: aMethod [
	"Answer the path and the query that a request line names."

	(aTarget beginsWith: '/') ifTrue: [ ^ aTarget ].
	(self is: aTarget aboutServerFor: aMethod) ifTrue: [ ^ '/' ].
	^ (aTarget includesSubstring: '://')
		  ifTrue: [ (HTTPCacheRequest method: aMethod url: aTarget) path ]
		  ifFalse: [ '/' , aTarget ]
]

{ #category : 'private - writing' }
HTTPCacheWire >> putLine: someStrings [

	| line |
	line := ((' ' join: someStrings) , String crlf) asByteArray.
	stream next: line size putAll: line startingAt: 1
]

{ #category : 'private - reading' }
HTTPCacheWire >> readFields [
	"A line that starts with a space goes on with the one before."

	| fields line name value |
	fields := HTTPCacheFields new.
	[
		line := self nextLine ifNil: [ ConnectionClosed signal: 'The connection closed inside of a header section' ].
		line isEmpty ] whileFalse: [
			(line first isSeparator and: [ name isNotNil ])
				ifTrue: [ value := value , ' ' , line trimBoth ]
				ifFalse: [
						name ifNotNil: [ fields add: name value: value ].
						(line includes: $:) ifFalse: [ ZnParseError signal: 'A field has no colon' ].
						name := (line copyUpTo: $:) trimBoth.
						value := (line copyAfter: $:) trimBoth ] ].
	name ifNotNil: [ fields add: name value: value ].
	^ fields
]

{ #category : 'reading' }
HTTPCacheWire >> readRequestFor: anOrigin [
	"Answer the next request, or nil when the client closed the connection. The origin, such as 'http://localhost:8080', stands before its path."

	| line parts request |
	line := self nextLine ifNil: [ ^ nil ].
	parts := line substrings: ' '.
	(parts size = 3 and: [ parts third beginsWith: 'HTTP/' ]) ifFalse: [ ZnParseError signal: 'No request line' ].
	isOldPeer := parts third = 'HTTP/1.0'.
	request := HTTPCacheRequest
		           method: parts first
		           url: anOrigin , (self pathIn: parts second for: parts first)
		           fields: self readFields.
	(self is: parts second aboutServerFor: parts first) ifTrue: [ request beAboutServer ].
	request body: (self bodyWith: request fields untilClose: false).
	^ request
]

{ #category : 'reading' }
HTTPCacheWire >> readResponseHead [

	| line parts response |
	line := self nextLine ifNil: [ ConnectionClosed signal: 'The server closed the connection without an answer' ].
	(line beginsWith: 'HTTP/') ifFalse: [ ZnParseError signal: 'No status line' ].
	parts := line substrings: ' '.
	(parts size >= 2 and: [ parts second size = 3 and: [ HTTPCacheDirectives isNumber: parts second ] ]) ifFalse: [
		ZnParseError signal: 'No status in the status line' ].
	isOldPeer := parts first = 'HTTP/1.0'.
	response := HTTPCacheResponse new.
	response
		status: parts second asInteger;
		reason: (' ' join: (parts allButFirst: 2));
		fields: self readFields.
	^ response
]

{ #category : 'reading' }
HTTPCacheWire >> readResponseTo: aRequest [
	"Answer the final answer. Its body reads from my stream. The interim ones before it go to the handler of the request."

	| response |
	[ (response := self readResponseHead) isInterim and: [ response status ~= 101 ] ] whileTrue: [
		aRequest interimHandler value: response ].
	(aRequest isHead or: [ response neverHasBody ]) ifFalse: [ response body: (self bodyWith: response fields untilClose: true) ].
	keepsConnection := keepsConnection and: [ self allowsAnotherAfter: response ].
	^ response
]

{ #category : 'accessing' }
HTTPCacheWire >> stream [

	^ stream
]

{ #category : 'private - writing' }
HTTPCacheWire >> targetOf: aRequest [
	"A proxy that the settings of the image name wants the whole address, unless the way goes through a tunnel."

	(self goesThroughProxy: aRequest) ifTrue: [
			^ aRequest isAboutServer
				  ifTrue: [ aRequest origin ]
				  ifFalse: [ aRequest url ] ].
	^ aRequest isAboutServer
		  ifTrue: [ '*' ]
		  ifFalse: [ aRequest path ]
]

{ #category : 'private - writing' }
HTTPCacheWire >> writeChunks: aBody [

	| block read |
	block := ByteArray new: 65536.
	[ (read := aBody readAvailableInto: block startingAt: 1 count: block size) > 0 ] whileTrue: [
			self putLine: { (read printStringBase: 16) }.
			stream next: read putAll: block startingAt: 1.
			self putLine: #(  ).
			stream flush ].
	self
		putLine: #( '0' );
		putLine: #(  ).
	stream flush
]

{ #category : 'private - writing' }
HTTPCacheWire >> writeFields: someFields body: aBody [
	"A body whose size is not known goes with the chunked coding."

	aBody ifNil: [ ^ self writeHead: someFields ].
	aBody size ifNotNil: [ :size |
			someFields at: 'Content-Length' put: size printString.
			self writeHead: someFields.
			aBody writeOn: stream.
			^ stream flush ].
	someFields remove: 'Content-Length'.
	isOldPeer ifTrue: [
			self writeHead: someFields.
			aBody writeOn: stream.
			^ stream flush ].
	someFields at: 'Transfer-Encoding' put: 'chunked'.
	self writeHead: someFields.
	self writeChunks: aBody
]

{ #category : 'private - writing' }
HTTPCacheWire >> writeHead: someFields [

	someFields namesAndValuesDo: [ :name :value |
			self putLine: {
					(name , ':').
					value } ].
	self putLine: #(  ).
	stream flush
]

{ #category : 'writing' }
HTTPCacheWire >> writeHeadOf: aResponse fields: someFields [

	self putLine: {
			'HTTP/1.1'.
			aResponse status printString.
			aResponse reason }.
	self writeHead: someFields
]

{ #category : 'writing' }
HTTPCacheWire >> writeInterim: aResponse [

	isOldPeer ifFalse: [ self writeHeadOf: aResponse fields: aResponse fields ]
]

{ #category : 'writing' }
HTTPCacheWire >> writeRequest: aRequest [
	"Fields that speak of one connection are not passed on."

	| fields |
	fields := aRequest fields withoutHopByHop.
	self putLine: {
			aRequest method.
			(self targetOf: aRequest).
			'HTTP/1.1' }.
	fields at: 'Host' put: (aRequest origin copyAfter: $/) allButFirst.
	keepsConnection ifFalse: [ fields at: 'Connection' put: 'close' ].
	self addProxyAuthorizationFor: aRequest to: fields.
	self writeFields: fields body: aRequest body
]

{ #category : 'writing' }
HTTPCacheWire >> writeResponse: aResponse to: aRequest [

	| fields |
	fields := aResponse fields withoutHopByHop.
	self putLine: {
			'HTTP/1.1'.
			aResponse status printString.
			aResponse reason }.
	(aRequest isHead or: [ aResponse neverHasBody ]) ifTrue: [
			aResponse body ifNotNil: [ :body | body drain ].
			^ self writeHead: fields ].
	aResponse body ifNil: [ fields at: 'Content-Length' put: '0' ].
	self writeFields: fields body: aResponse body
]
