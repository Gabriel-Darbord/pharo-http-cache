"
I test the class that I am named after.
"
Class {
	#name : 'HTTPCacheWireTest',
	#superclass : 'TestCase',
	#category : 'HTTPCache-Tests-Parts',
	#package : 'HTTPCache-Tests',
	#tag : 'Parts'
}

{ #category : 'asking' }
HTTPCacheWireTest >> requestFrom: someLines [

	^ (HTTPCacheWire on: (String crlf join: someLines) asByteArray readStream) readRequestFor: 'http://example.org'
]

{ #category : 'asking' }
HTTPCacheWireTest >> responseFrom: someLines to: aMethod [

	^ (HTTPCacheWire on: (String crlf join: someLines) asByteArray readStream) readResponseTo:
		  (HTTPCacheRequest method: aMethod url: 'http://example.org/')
]

{ #category : 'tests' }
HTTPCacheWireTest >> testAnswersWithoutBody [

	self assert: (self responseFrom: #( 'HTTP/1.1 200 OK' 'Content-Length: 5' '' '' ) to: 'HEAD') body isNil.
	self assert: (self responseFrom: #( 'HTTP/1.1 304 Not Modified' 'Content-Length: 5' '' '' ) to: 'GET') body isNil
]

{ #category : 'tests' }
HTTPCacheWireTest >> testBadAnswers [

	{
		#( 'SMTP' '' '' ).
		#( 'HTTP/1.1 20 OK' '' '' ).
		#( 'HTTP/1.1 200 OK' 'no colon' '' '' ).
		#( 'HTTP/1.1 200 OK' 'Content-Length: 5, 6' '' 'hello' ).
		#( 'HTTP/1.1 200 OK' 'Content-Length: -5' '' 'hello' ) } do: [ :each |
		self should: [ self responseFrom: each to: 'GET' ] raise: ZnParseError ].
	self should: [ self responseFrom: #( '' ) to: 'GET' ] raise: ConnectionClosed.
	self should: [ self responseFrom: #( 'HTTP/1.1 200 OK' 'X: 1' ) to: 'GET' ] raise: ConnectionClosed
]

{ #category : 'tests' }
HTTPCacheWireTest >> testBareCarriageReturn [
	"RFC 9112 section 2.2: it is invalid, or it becomes a space. RFC 9110 section 5.5 says the same of a null."

	| request |
	request := self requestFrom: {
			           'GET / HTTP/1.1'.
			           'X: a\Evil: 1' withCRs.
			           'Y: b\' withCRs.
			           ('Z: c?d' copyReplaceAll: '?' with: Character null asString).
			           ''.
			           '' }.
	self assert: (request fields at: 'X' ifAbsent: [ nil ]) equals: 'a Evil: 1'.
	self assert: (request fields at: 'Y' ifAbsent: [ nil ]) equals: 'b'.
	self assert: (request fields at: 'Z' ifAbsent: [ nil ]) equals: 'c d'.
	self deny: (request fields includes: 'Evil').
	self
		should: [
				self requestFrom: {
						'GET /\x HTTP/1.1' withCRs.
						''.
						'' } ]
		raise: ZnParseError.
	self
		assert: (self
				 responseFrom: {
						 'HTTP/1.1 200 All\right' withCRs.
						 ''.
						 '' }
				 to: 'GET') reason
		equals: 'All right'
]

{ #category : 'tests' }
HTTPCacheWireTest >> testBodyUntilClose [

	self assert: (self responseFrom: #( 'HTTP/1.1 200 OK' '' 'hello' ) to: 'GET') contents asString equals: 'hello'
]

{ #category : 'tests' }
HTTPCacheWireTest >> testEmptyTransferEncoding [

	| request |
	self assert: (self responseFrom: #( 'HTTP/1.1 200 OK' 'Transfer-Encoding:' '' 'abc' ) to: 'GET') contents asString equals: 'abc'.
	self
		assert:
		(self responseFrom: #( 'HTTP/1.1 200 OK' 'Transfer-Encoding: ,' 'Content-Length: 2' '' 'abc' ) to: 'GET') contents asString
		equals: 'ab'.
	request := self requestFrom: #( 'POST / HTTP/1.1' 'Transfer-Encoding:' 'Content-Length: 2' '' 'abc' ).
	self assert: request body upToEnd asString equals: 'ab'
]

{ #category : 'tests' }
HTTPCacheWireTest >> testInterimAnswers [

	| interim request response |
	interim := OrderedCollection new.
	request := HTTPCacheRequest method: 'GET' url: 'http://example.org/'.
	request interimHandler: [ :each | interim add: each status ].
	response := (HTTPCacheWire on:
		             (String crlf join: #( 'HTTP/1.1 103 Early Hints' 'Link: <x>' '' 'HTTP/1.1 200 OK' 'Content-Length: 0'
		                 '' '' )) asByteArray readStream) readResponseTo: request.
	self assert: response status equals: 200.
	self assert: interim asArray equals: #( 103 )
]

{ #category : 'tests' }
HTTPCacheWireTest >> testLargeBodyIsSentInParts [
	"With its size and in chunks."

	| bytes stream response |
	bytes := ByteArray new: 1000000.
	{
		(HTTPCacheBytesBody on: bytes).
		(HTTPCacheUntilCloseBody on: bytes readStream) } do: [ :body |
			stream := HTTPCacheUnsentStream new.
			response := HTTPCacheResponse status: 200 fields: HTTPCacheFields new body: body.
			(HTTPCacheWire on: stream) writeResponse: response to: (HTTPCacheRequest method: 'GET' url: 'http://example.org/').
			self assert: stream mostUnsent < 70000 ]
]

{ #category : 'tests' }
HTTPCacheWireTest >> testReadResponse [

	| response |
	response := self responseFrom: #( 'HTTP/1.1 200 All right' 'Content-Length: 5' 'X-Long: a' ' b' '' 'hello' ) to: 'GET'.
	self assert: response status equals: 200.
	self assert: response reason equals: 'All right'.
	self assert: (response fields at: 'X-Long' ifAbsent: [ nil ]) equals: 'a b'.
	self assert: response contents asString equals: 'hello'
]

{ #category : 'tests' }
HTTPCacheWireTest >> testWriteRequest [

	| text |
	text := self textWritten: [ :wire |
			        | request |
			        request := HTTPCacheRequest
				                   method: 'POST'
				                   url: 'http://example.org:81/a?b'
				                   fields: (HTTPCacheFields withAll: { ('Upgrade' -> 'x') }).
			        request body: (HTTPCacheBytesBody on: 'hello' asByteArray).
			        wire writeRequest: request ].
	self
		assert: text
		equals: (String crlf join: #( 'POST /a?b HTTP/1.1' 'Host: example.org:81' 'Connection: close' 'Content-Length: 5'
		    '' 'hello' ))
]

{ #category : 'tests' }
HTTPCacheWireTest >> testWriteResponseOfUnknownSize [

	| text |
	text := self textWritten: [ :wire |
			        wire
				        writeResponse:
				        (HTTPCacheResponse
					         status: 200
					         fields: HTTPCacheFields new
					         body: (HTTPCacheUntilCloseBody on: 'hello' asByteArray readStream))
				        to: (HTTPCacheRequest method: 'GET' url: 'http://example.org/') ].
	self assert: text equals: (String crlf join: #( 'HTTP/1.1 200 OK' 'Transfer-Encoding: chunked' '' '5' 'hello' '0' '' '' ))
]

{ #category : 'asking' }
HTTPCacheWireTest >> textWritten: aBlock [

	^ (ByteArray streamContents: [ :stream | aBlock value: (HTTPCacheWire on: stream) ]) asString
]
