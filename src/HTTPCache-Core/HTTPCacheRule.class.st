"
I am one rule that a cache follows, with the place it comes from and its sentence there.

	(HTTPCacheRule named: #mustRevalidate) source. ""'RFC 9111 section 5.2.2.2'""
	(HTTPCacheRule named: #mustRevalidate) sentence

What an RFC says in parentheses, such as the numbers of other sections, is left out of the sentence, and [...] stands for more that is left out. A rule that is a choice of this cache, and no sentence of an RFC, says 'this cache' as its source.
"
Class {
	#name : 'HTTPCacheRule',
	#superclass : 'Object',
	#instVars : [
		'name',
		'source',
		'sentence'
	],
	#classInstVars : [
		'catalog'
	],
	#category : 'HTTPCache-Core-Rules',
	#package : 'HTTPCache-Core',
	#tag : 'Rules'
}

{ #category : 'accessing' }
HTTPCacheRule class >> catalog [
	"Answer the rules by name."

	^ catalog ifNil: [ catalog := self newCatalog ]
]

{ #category : 'rules' }
HTTPCacheRule class >> failureRules [

	^ #(
	( #staleIfError 'RFC 5861 section 4' 'when an error is encountered, a cached stale response MAY be used to satisfy the request, regardless of other freshness information.' )
	( #staleWhenUnreachable 'RFC 9111 section 4.2.4' 'A cache MUST NOT generate a stale response unless it is disconnected or doing so is explicitly permitted' )
	( #incomplete 'RFC 9111 section 3.3' 'A cache MUST NOT use an incomplete response to answer requests unless the response has been made complete' )
	( #invalidated 'RFC 9111 section 4.4' 'A cache MUST invalidate the target URI when it receives a non-error status code in response to an unsafe request method' ) )
]

{ #category : 'rules' }
HTTPCacheRule class >> forwardingRules [

	^ #(
	( #nothingStored 'RFC 9111 section 4' 'the presented target URI and that of the stored response match' )
	( #varyMismatch 'RFC 9111 section 4.1' 'the cache MUST NOT use that stored response without revalidation unless all the presented request header fields nominated by that Vary field value match those fields in the original request' )
	( #partOnly 'RFC 9111 section 3.3' 'A cache MUST NOT use an incomplete response to answer requests unless the response has been made complete, or the request is partial and specifies a range wholly within the incomplete response.' )
	( #methodForwarded 'RFC 9111 section 4' 'A cache MUST write through requests with methods that are unsafe to the origin server' )
	( #conditionForOrigin 'RFC 9111 section 4.3.2' 'the If-Match and If-Unmodified-Since conditional header fields are not applicable to a cache' )
	( #responseNoCache 'RFC 9111 section 5.2.2.4' 'the response MUST NOT be used to satisfy any other request without forwarding it for validation and receiving a successful response' )
	( #requestNoCache 'RFC 9111 section 5.2.1.4' 'The no-cache request directive indicates that the client prefers a stored response not be used to satisfy the request without successful validation on the origin server.' )
	( #requestMaxAge 'RFC 9111 section 5.2.1.1' 'The max-age request directive indicates that the client prefers a response whose age is less than or equal to the specified number of seconds.' )
	( #requestMinFresh 'RFC 9111 section 5.2.1.3' 'the client wants a response that will still be fresh for at least the specified number of seconds.' )
	( #stale 'RFC 9111 section 4.2.4' 'A cache MUST NOT generate a stale response unless it is disconnected or doing so is explicitly permitted by the client or origin server' )
	( #mustRevalidate 'RFC 9111 section 5.2.2.2' 'once the response has become stale, a cache MUST NOT reuse that response to satisfy another request until it has been successfully validated by the origin' )
	( #proxyRevalidate 'RFC 9111 section 5.2.2.8' 'once the response has become stale, a shared cache MUST NOT reuse that response to satisfy another request until it has been successfully validated by the origin' )
	( #sharedMaxAgeRevalidate 'RFC 9111 section 5.2.2.10' 'A shared cache MUST NOT reuse a stale response with s-maxage to satisfy another request until it has been successfully validated by the origin' )
	( #onlyIfCached 'RFC 9111 section 5.2.1.7' 'respond with either a stored response consistent with the other constraints of the request or a 504 (Gateway Timeout) status code.' ) )
]

{ #category : 'accessing' }
HTTPCacheRule class >> named: aSymbol [

	^ self catalog at: aSymbol
]

{ #category : 'private' }
HTTPCacheRule class >> newCatalog [

	| rules |
	rules := OrderedDictionary new.
	self storingRules , self reusingRules , self forwardingRules , self failureRules , self ownRules do: [ :each |
		rules at: each first put: (self new name: each first source: each second sentence: each third) ].
	^ rules
]

{ #category : 'rules' }
HTTPCacheRule class >> ownRules [

	^ #( #( #notUseful 'this cache' 'An answer that is never fresh, that cannot be validated and that may not be given stale is not kept.' )
	     #( #tooLarge 'this cache' 'An answer larger than the limit for one answer is not kept.' )
	     #( #partOfWrongSize 'this cache' 'A part whose size is not the one in its Content-Range is not kept.' )
	     #( #cookieInShared 'this cache' 'A shared cache does not keep an answer with Set-Cookie whose server did not say how long it is fresh.' )
	     #( #statusForItsRequest 'this cache' 'A 304, 412 or 416 answers a condition or a range of its own request, so it is not kept for others.' )
	     #( #clockWentBack 'this cache' 'An answer that came later than now has no age that can be trusted, so it is validated.' )
	     #( #contentLost 'this cache' 'When the stored content is gone or is not what was written, the request is sent again.' )
	     #( #requestWithContent 'this cache' 'RFC 9110 section 9.3.1 gives no meaning to the content of a GET, but some servers do. Such a request is forwarded, and nothing is kept.' )
	     #( #disabled 'this cache' 'The cache is switched off: every request is forwarded and nothing is kept.' ) )
]

{ #category : 'initialization' }
HTTPCacheRule class >> reset [
	"The catalog is made again when it is asked for."

	catalog := nil
]

{ #category : 'rules' }
HTTPCacheRule class >> reusingRules [

	^ #(
	( #fresh 'RFC 9111 section 4.2' 'When a response is fresh, it can be used to satisfy subsequent requests without contacting the origin server' )
	( #sharedMaxAge 'RFC 9111 section 4.2.1' 'If the cache is shared and the s-maxage response directive is present, use its value' )
	( #maxAge 'RFC 9111 section 4.2.1' 'If the max-age response directive is present, use its value' )
	( #expires 'RFC 9111 section 4.2.1' 'If the Expires response header field is present, use its value minus the value of the Date response header field' )
	( #heuristic 'RFC 9111 section 4.2.2' 'caches are encouraged to use a heuristic expiration value that is no more than some fraction of the interval since that time.' )
	( #maxStale 'RFC 9111 section 5.2.1.2' 'The max-stale request directive indicates that the client will accept a response that has exceeded its freshness lifetime.' )
	( #staleWhileRevalidate 'RFC 5861 section 3' 'caches MAY serve the response in which it appears after it becomes stale, up to the indicated number of seconds.' )
	( #validated 'RFC 9111 section 4.3.3' 'A 304 (Not Modified) response status code indicates that the stored response can be updated and reused' )
	( #freshenedByHead 'RFC 9111 section 4.3.5' 'If a cache updates a stored response with the metadata provided in a HEAD response, the cache MUST use the header fields provided in the HEAD response to update the stored response' ) )
]

{ #category : 'rules' }
HTTPCacheRule class >> storingRules [

	^ #(
	( #explicitFreshness 'RFC 9111 section 3' 'the response contains at least one of the following: [...] an Expires header field; a max-age response directive' )
	( #heuristicallyCacheable 'RFC 9111 section 3' 'the response contains at least one of the following: [...] a status code that is defined as heuristically cacheable' )
	( #markedPublic 'RFC 9111 section 5.2.2.9' 'The public response directive indicates that a cache MAY store the response even if it would otherwise be prohibited, subject to the constraints defined in Section 3.' )
	( #markedPrivate 'RFC 9111 section 5.2.2.7' 'a private cache MAY store the response, subject to the constraints defined in Section 3, even if the response would not otherwise be heuristically cacheable by a private cache.' )
	( #contentLocation 'RFC 9110 section 9.3.3' 'Responses to POST requests are only cacheable when they include explicit freshness information and a Content-Location header field that has the same value as the POST''s target URI' )
	( #methodNotStored 'RFC 9111 section 3' 'A cache MUST NOT store a response to a request unless: the request method is understood by the cache' )
	( #statusNotStored 'RFC 9111 section 3' 'if the response status code is 206 or 304, or the must-understand cache directive is present: the cache understands the response status code' )
	( #statusNotCacheable 'RFC 9111 section 3' 'the response contains at least one of the following: [...] a status code that is defined as heuristically cacheable' )
	( #responseNoStore 'RFC 9111 section 5.2.2.5' 'The no-store response directive indicates that a cache MUST NOT store any part of either the immediate request or the response' )
	( #requestNoStore 'RFC 9111 section 5.2.1.5' 'The no-store request directive indicates that a cache MUST NOT store any part of either this request or any response to it.' )
	( #privateInShared 'RFC 9111 section 5.2.2.7' 'The unqualified private response directive indicates that a shared cache MUST NOT store the response' )
	( #authorizationInShared 'RFC 9111 section 3.5' 'A shared cache MUST NOT use a cached response to a request with an Authorization header field to satisfy any subsequent request unless the response contains a Cache-Control field with a response directive that allows it to be stored by a shared cache' )
	( #varyStar 'RFC 9111 section 4.1' 'A stored response with a Vary header field value containing a member "*" always fails to match.' )
	( #rangeNotUnderstood 'RFC 9111 section 3.3' 'a cache MUST NOT store incomplete or partial-content responses if it does not support the Range and Content-Range header fields or if it does not understand the range units used in those fields.' ) )
]

{ #category : 'accessing' }
HTTPCacheRule >> name [

	^ name
]

{ #category : 'initialization' }
HTTPCacheRule >> name: aSymbol source: aString sentence: aSentence [

	name := aSymbol.
	source := aString.
	sentence := aSentence
]

{ #category : 'printing' }
HTTPCacheRule >> printOn: aStream [

	aStream
		nextPutAll: name;
		nextPutAll: ' (';
		nextPutAll: source;
		nextPut: $)
]

{ #category : 'accessing' }
HTTPCacheRule >> sentence [

	^ sentence
]

{ #category : 'accessing' }
HTTPCacheRule >> source [

	^ source
]
