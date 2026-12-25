"
I am a request that a cache is asked to answer. I know nothing of Zinc: a client or a server makes me from its own request.

	HTTPCacheRequest method: 'GET' url: 'https://example.org/data.json'

My url is absolute and normalised: it is the key of the cache. The scheme and the host are in lower case, the default port and the fragment are gone.
"
Class {
	#name : 'HTTPCacheRequest',
	#superclass : 'HTTPCacheMessage',
	#instVars : [
		'method',
		'url',
		'interimHandler',
		'directives',
		'isAboutServer'
	],
	#category : 'HTTPCache-Core-Messages',
	#package : 'HTTPCache-Core',
	#tag : 'Messages'
}

{ #category : 'private' }
HTTPCacheRequest class >> accountIn: aString [
	"Answer the user and the password that an address has before its host, as they are written there, or nil when one of them is missing."

	| start authority account |
	start := aString findString: '://'.
	start = 0 ifTrue: [ ^ nil ].
	authority := (((aString allButFirst: start + 2) copyUpTo: $/) copyUpTo: $?) copyUpTo: $#.
	(authority includes: $@) ifFalse: [ ^ nil ].
	account := authority copyUpToLast: $@.
	^ ((account copyUpTo: $:) isEmpty or: [ (account copyAfter: $:) isEmpty ]) ifFalse: [ account ]
]

{ #category : 'private' }
HTTPCacheRequest class >> authorizationFor: anAccount [
	"RFC 7617. The account can have any bytes, written with percent signs. What is no such writing is taken as it is."

	| bytes |
	bytes := [
		         ByteArray streamContents: [ :stream |
				         ZnPercentEncoder new
					         decodePlusAsSpace: false;
					         decode: anAccount readStream to: stream ] ]
		         on: Error
		         do: [ :error | error return: anAccount utf8Encoded ].
	^ 'Basic ' , bytes base64Encoded
]

{ #category : 'instance creation' }
HTTPCacheRequest class >> method: aMethod url: aString [

	^ self method: aMethod url: aString fields: HTTPCacheFields new
]

{ #category : 'instance creation' }
HTTPCacheRequest class >> method: aMethod url: aString fields: someFields [
	"A user and a password in the address become the field Authorization, as in a ZnClient, unless there is one already. My url does not have them, and two accounts must not get the same answer."

	| fields |
	fields := someFields.
	(fields includes: 'Authorization') ifFalse: [
			(self accountIn: aString) ifNotNil: [ :account |
					fields := fields copy.
					fields add: 'Authorization' value: (self authorizationFor: account) ] ].
	^ self new
		  method: aMethod;
		  url: aString;
		  fields: fields;
		  yourself
]

{ #category : 'converting' }
HTTPCacheRequest class >> normalize: aString [
	"Answer the address without what does not change its meaning: the case of scheme and host, the default port, an empty path, the fragment (RFC 9110 section 4.2.3). A user name and a password go too: they must not be stored."

	| text schemeEnd scheme pathStart authority path defaultPort |
	text := aString copyUpTo: $#.
	schemeEnd := text findString: '://'.
	schemeEnd = 0 ifTrue: [ ^ text ].
	scheme := (text first: schemeEnd - 1) asLowercase.
	text := text allButFirst: schemeEnd + 2.
	pathStart := text findFirst: [ :each | '/?' includes: each ].
	pathStart = 0 ifTrue: [ pathStart := text size + 1 ].
	authority := (text first: pathStart - 1) asLowercase.
	(authority includes: $@) ifTrue: [ authority := authority copyAfterLast: $@ ].
	path := text copyFrom: pathStart to: text size.
	(path beginsWith: '/') ifFalse: [ path := '/' , path ].
	defaultPort := scheme = 'https'
		               ifTrue: [ ':443' ]
		               ifFalse: [ ':80' ].
	authority := authority withoutSuffix: defaultPort.
	^ String streamContents: [ :stream |
			  stream
				  nextPutAll: scheme;
				  nextPutAll: '://';
				  nextPutAll: authority;
				  nextPutAll: path ]
]

{ #category : 'converting' }
HTTPCacheRequest >> asGet [
	"Answer the request that would bring the content too. What the server says about it holds for a stored answer to GET."

	^ self copy
		  method: 'GET';
		  yourself
]

{ #category : 'initialization' }
HTTPCacheRequest >> beAboutServer [
	"I ask about the server as a whole: OPTIONS with a star (RFC 9112 section 3.2.4). My url is then the one of its root."

	isAboutServer := true
]

{ #category : 'accessing' }
HTTPCacheRequest >> directives [

	^ directives ifNil: [ directives := HTTPCacheDirectives fromLines: (fields linesAt: 'Cache-Control') ]
]

{ #category : 'testing' }
HTTPCacheRequest >> hasContent [

	^ body isNotNil and: [ body isExhausted not ]
]

{ #category : 'testing' }
HTTPCacheRequest >> hasRange [

	^ self isGet and: [ fields includes: 'Range' ]
]

{ #category : 'initialization' }
HTTPCacheRequest >> initialize [

	super initialize.
	isAboutServer := false
]

{ #category : 'accessing' }
HTTPCacheRequest >> interimHandler [
	"Answer the block that is given each interim answer (1xx) on the way to the final one."

	^ interimHandler ifNil: [ interimHandler := [ :response |  ] ]
]

{ #category : 'accessing' }
HTTPCacheRequest >> interimHandler: aBlock [

	interimHandler := aBlock
]

{ #category : 'testing' }
HTTPCacheRequest >> isAboutServer [

	^ isAboutServer
]

{ #category : 'testing' }
HTTPCacheRequest >> isAnswerableFromStore [

	^ self isGet or: [ self isHead ]
]

{ #category : 'testing' }
HTTPCacheRequest >> isConditional [

	^ (fields includes: 'If-None-Match') or: [ fields includes: 'If-Modified-Since' ]
]

{ #category : 'testing' }
HTTPCacheRequest >> isConditionalForOrigin [
	"Do I have a condition that only the server can judge? (RFC 9111 section 4.3.2)"

	^ (fields includes: 'If-Match') or: [ fields includes: 'If-Unmodified-Since' ]
]

{ #category : 'testing' }
HTTPCacheRequest >> isGet [

	^ method = 'GET'
]

{ #category : 'testing' }
HTTPCacheRequest >> isHead [

	^ method = 'HEAD'
]

{ #category : 'testing' }
HTTPCacheRequest >> isPost [

	^ method = 'POST'
]

{ #category : 'testing' }
HTTPCacheRequest >> isSafe [
	"The methods that the registry of IANA calls safe. The safety of any other method is unknown, and it counts as unsafe (RFC 9111 section 4.4)."

	^ #( 'GET' 'HEAD' 'OPTIONS' 'TRACE' 'PROPFIND' 'REPORT' 'SEARCH' 'QUERY' 'PRI' ) includes: method
]

{ #category : 'testing' }
HTTPCacheRequest >> isSameOrigin: aUrl [

	^ aUrl beginsWith: self origin , '/'
]

{ #category : 'accessing' }
HTTPCacheRequest >> method [

	^ method
]

{ #category : 'accessing' }
HTTPCacheRequest >> method: aString [

	method := aString asString
]

{ #category : 'converting' }
HTTPCacheRequest >> origin [
	"Answer the scheme, host and port of my address."

	| start |
	start := (url findString: '://') + 3.
	^ url first: (url indexOf: $/ startingAt: start) - 1
]

{ #category : 'converting' }
HTTPCacheRequest >> path [
	"Answer my address after the origin, with the query."

	^ url allButFirst: self origin size
]

{ #category : 'copying' }
HTTPCacheRequest >> postCopy [

	super postCopy.
	fields := fields copy.
	directives := nil
]

{ #category : 'printing' }
HTTPCacheRequest >> printOn: aStream [

	aStream
		nextPutAll: method asString;
		space;
		nextPutAll: url asString
]

{ #category : 'accessing' }
HTTPCacheRequest >> rangeText [
	"Answer the value of Range when it is one range of bytes, or nil. Range speaks to GET only."

	| text |
	self isGet ifFalse: [ ^ nil ].
	text := fields at: 'Range' ifAbsent: [ ^ nil ].
	^ (HTTPCacheRange isSingle: text) ifTrue: [ text ]
]

{ #category : 'converting' }
HTTPCacheRequest >> resolve: aReference [
	"Answer the address that a Location or Content-Location of the answer means, or nil when it is none."

	(aReference includesSubstring: '://') ifTrue: [ ^ self class normalize: aReference ].
	(aReference beginsWith: '//') ifTrue: [ ^ self class normalize: (url copyUpTo: $/) , aReference ].
	((aReference beginsWith: '/') and: [ (aReference includesSubstring: '/.') not ]) ifTrue: [
		^ self class normalize: self origin , aReference ].
	^ [ self class normalize: (url asZnUrl withRelativeReference: aReference) printString ]
		  on: Error
		  do: [ :error | error return: nil ]
]

{ #category : 'accessing' }
HTTPCacheRequest >> url [

	^ url
]

{ #category : 'accessing' }
HTTPCacheRequest >> url: aString [

	url := self class normalize: aString
]

{ #category : 'testing' }
HTTPCacheRequest >> wantsValidation [
	"Pragma speaks only when there is no Cache-Control (RFC 9111 section 5.4)."

	^ (self directives includes: 'no-cache') or: [
		  self directives isEmpty and: [ (HTTPCacheDirectives fromLines: (fields linesAt: 'Pragma')) includes: 'no-cache' ] ]
]
