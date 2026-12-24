"
I am an answer that a cache keeps, with what is needed to decide if it can be used again: when it was asked for, when it came, and the fields of the request that chose it.

	entry ageAt: now.
	entry matches: aRequest

I never change. What a 304 renews is a new entry with the same content: see renewedBy:requestTime:responseTime:.

Of the request I keep only a digest of the fields that chose me, salted with my id, so a token or a cookie is never written (see HTTPCacheSelector).

My content opens as a body, as often as asked: it is an HTTPCacheContent. My range is nil when I am complete.
"
Class {
	#name : 'HTTPCacheEntry',
	#superclass : 'Object',
	#instVars : [
		'id',
		'url',
		'status',
		'reason',
		'fields',
		'requestTime',
		'responseTime',
		'selectors',
		'range',
		'content',
		'lastUsed',
		'directives',
		'unusableAfter',
		'location'
	],
	#category : 'HTTPCache-Core-Rules',
	#package : 'HTTPCache-Core',
	#tag : 'Rules'
}

{ #category : 'instance creation' }
HTTPCacheEntry class >> newId [
	"Answer a name that no other entry has, in this image or in another one."

	^ (UUID new asString copyWithout: $-) first: 24
]

{ #category : 'freshness' }
HTTPCacheEntry >> ageAt: now [
	"RFC 9111 section 4.2.3, with its names."

	| apparentAge correctedAge residentTime |
	apparentAge := responseTime - self dateSeconds max: 0.
	correctedAge := self ageField + (responseTime - requestTime max: 0).
	residentTime := now - responseTime max: 0.
	^ (apparentAge max: correctedAge) + residentTime
]

{ #category : 'freshness' }
HTTPCacheEntry >> ageField [
	"Answer the first member of Age, or 0 when it is no number (RFC 9111 section 5.1)."

	| members |
	members := fields membersAt: 'Age'.
	^ (members isNotEmpty and: [ HTTPCacheDirectives isNumber: members first ])
		  ifTrue: [ HTTPCacheDirectives clamp: members first ]
		  ifFalse: [ 0 ]
]

{ #category : 'ranges' }
HTTPCacheEntry >> allowsRangeOf: aRequest [
	"If-Range asks for the part only when the content is still the same; else for the whole (RFC 9110 section 13.1.5)."

	| condition |
	condition := aRequest fields at: 'If-Range' ifAbsent: [ ^ true ].
	^ (condition includes: $")
		  ifTrue: [ self hasStrongTag: condition ]
		  ifFalse: [ condition = self lastModified ]
]

{ #category : 'freshness' }
HTTPCacheEntry >> cameAfter: now [
	"Did the clock go back since I came?"

	^ now < responseTime
]

{ #category : 'accessing' }
HTTPCacheEntry >> content [

	^ content
]

{ #category : 'accessing' }
HTTPCacheEntry >> content: aContent [

	content := aContent
]

{ #category : 'accessing' }
HTTPCacheEntry >> dateSeconds [
	"An answer without a date that can be read counts from when it came (RFC 9110 section 6.6.1)."

	^ (HTTPCacheDate parse: (fields at: 'Date' ifAbsent: [ '' ]) now: responseTime) ifNil: [ responseTime ]
]

{ #category : 'accessing' }
HTTPCacheEntry >> directives [

	^ directives ifNil: [ directives := HTTPCacheDirectives fromLines: (fields linesAt: 'Cache-Control') ]
]

{ #category : 'accessing' }
HTTPCacheEntry >> entityTag [
	"Answer the value of ETag with its quotes, or nil."

	^ fields at: 'ETag' ifAbsent: [ nil ]
]

{ #category : 'accessing' }
HTTPCacheEntry >> fields [

	^ fields
]

{ #category : 'accessing' }
HTTPCacheEntry >> fields: someFields [

	fields := someFields.
	directives := nil
]

{ #category : 'validating' }
HTTPCacheEntry >> hasSameValidatorsAs: aResponse [
	"Does this answer to HEAD speak of my content? One without a validator does not say so."

	| names |
	names := #( 'ETag' 'Last-Modified' 'Content-Length' ) select: [ :name | aResponse fields includes: name ].
	^ (names copyWithout: 'Content-Length') isNotEmpty and: [
		  names allSatisfy: [ :name | (aResponse fields linesAt: name) = (fields linesAt: name) ] ]
]

{ #category : 'validating' }
HTTPCacheEntry >> hasStrongTag: aString [
	"The strong comparison of RFC 9110 section 8.8.3.2: a weak tag never matches."

	^ self entityTag ifNil: [ false ] ifNotNil: [ :tag | tag = aString and: [ (tag beginsWith: 'W/') not ] ]
]

{ #category : 'validating' }
HTTPCacheEntry >> hasTag: aString [
	"The weak comparison of RFC 9110 section 8.8.3.2."

	^ self entityTag ifNil: [ false ] ifNotNil: [ :tag | (tag withoutPrefix: 'W/') = (aString withoutPrefix: 'W/') ]
]

{ #category : 'testing' }
HTTPCacheEntry >> hasValidator [

	^ self entityTag isNotNil or: [ self lastModifiedSeconds isNotNil ]
]

{ #category : 'testing' }
HTTPCacheEntry >> hasVary [

	^ fields includes: 'Vary'
]

{ #category : 'accessing' }
HTTPCacheEntry >> id [

	^ id
]

{ #category : 'accessing' }
HTTPCacheEntry >> id: aString [

	id := aString
]

{ #category : 'freshness' }
HTTPCacheEntry >> isMoreRecentThan: anEntry [
	"The most recent by Date, then by when it came."

	self dateSeconds = anEntry dateSeconds ifFalse: [ ^ self dateSeconds > anEntry dateSeconds ].
	self responseTime = anEntry responseTime ifFalse: [ ^ self responseTime > anEntry responseTime ].
	^ id >= anEntry id
]

{ #category : 'validating' }
HTTPCacheEntry >> isNamedBy: aResponse [
	"Is it me that this 304 speaks of? RFC 9111 section 4.3.4: by its strong validator, by its weak one, or by having none."

	| tag modified |
	tag := aResponse fields at: 'ETag' ifAbsent: [ nil ].
	tag ifNotNil: [
			^ (tag beginsWith: 'W/')
				  ifTrue: [ self hasTag: tag ]
				  ifFalse: [ self hasStrongTag: tag ] ].
	modified := aResponse fields at: 'Last-Modified' ifAbsent: [ ^ true ].
	^ modified = self lastModified
]

{ #category : 'testing' }
HTTPCacheEntry >> isPartial [

	^ range isNotNil
]

{ #category : 'validating' }
HTTPCacheEntry >> isUnchangedFor: aRequest [
	"Does the client that asks have my content already? If-None-Match goes before If-Modified-Since (RFC 9111 section 4.3.2)."

	| tags since |
	(aRequest fields includes: 'If-None-Match') ifTrue: [
			tags := aRequest fields membersAt: 'If-None-Match'.
			^ (tags includes: '*') or: [ tags anySatisfy: [ :each | self hasTag: each ] ] ].
	since := HTTPCacheDate parse: (aRequest fields at: 'If-Modified-Since' ifAbsent: [ ^ false ]) now: responseTime.
	^ since isNotNil and: [ (self lastModifiedSeconds ifNil: [ self dateSeconds ]) <= since ]
]

{ #category : 'testing' }
HTTPCacheEntry >> isUnusableAt: now [

	^ unusableAfter isNotNil and: [ unusableAfter < now ]
]

{ #category : 'testing' }
HTTPCacheEntry >> isWholeWith: anInteger [
	"Is this the number of bytes that the answer announced? A part says it twice, and a server can be wrong."

	^ range isNil or: [ range size = anInteger ]
]

{ #category : 'accessing' }
HTTPCacheEntry >> lastModified [

	^ fields at: 'Last-Modified' ifAbsent: [ nil ]
]

{ #category : 'accessing' }
HTTPCacheEntry >> lastModifiedSeconds [

	^ self lastModified ifNotNil: [ :text | HTTPCacheDate parse: text now: responseTime ]
]

{ #category : 'accessing' }
HTTPCacheEntry >> lastUsed [

	^ lastUsed ifNil: [ responseTime ]
]

{ #category : 'accessing' }
HTTPCacheEntry >> lastUsed: seconds [

	lastUsed := seconds
]

{ #category : 'accessing' }
HTTPCacheEntry >> location [
	"Answer where my store has me, or nil. Only the store knows what this is."

	^ location
]

{ #category : 'accessing' }
HTTPCacheEntry >> location: anObject [

	location := anObject
]

{ #category : 'testing' }
HTTPCacheEntry >> matches: aRequest [
	"Would this request have been given me by the server? (RFC 9111 section 4.1)"

	^ selectors allSatisfy: [ :each | each matches: aRequest salt: id ]
]

{ #category : 'ranges' }
HTTPCacheEntry >> partFor: aRequest [
	"Answer the part of the whole content that the request asks for and that I have, or nil. The request has a range: see HTTPCacheRequest>>rangeText."

	| total part |
	total := self totalSize ifNil: [ ^ nil ].
	part := (HTTPCacheRange requestedBy: aRequest rangeText of: total) ifNil: [ ^ nil ].
	^ (range isNil or: [ range includes: part ]) ifTrue: [ part ]
]

{ #category : 'printing' }
HTTPCacheEntry >> printOn: aStream [

	aStream
		print: status;
		space;
		nextPutAll: url asString
]

{ #category : 'accessing' }
HTTPCacheEntry >> range [

	^ range
]

{ #category : 'accessing' }
HTTPCacheEntry >> range: aRange [

	range := aRange
]

{ #category : 'accessing' }
HTTPCacheEntry >> reason [

	^ reason
]

{ #category : 'accessing' }
HTTPCacheEntry >> reason: aString [

	reason := aString
]

{ #category : 'updating' }
HTTPCacheEntry >> renewedBy: someFields requestTime: requestSeconds responseTime: responseSeconds [
	"Answer a copy with the fields that a 304 or an answer to HEAD brings (RFC 9111 section 3.2). What describes my bytes as they are stored stays."

	| renewed |
	renewed := fields copy.
	renewed
		remove: 'Age';
		remove: 'Date'.
	someFields names do: [ :name |
			(#( 'content-length' 'content-encoding' 'content-range' ) includes: name) ifFalse: [
					renewed remove: name.
					(someFields linesAt: name) do: [ :value | renewed add: (someFields spellingOf: name) value: value ] ] ].
	^ self copy
		  fields: renewed;
		  requestTime: requestSeconds;
		  responseTime: responseSeconds;
		  yourself
]

{ #category : 'accessing' }
HTTPCacheEntry >> requestTime [

	^ requestTime
]

{ #category : 'accessing' }
HTTPCacheEntry >> requestTime: seconds [

	requestTime := seconds
]

{ #category : 'accessing' }
HTTPCacheEntry >> responseTime [

	^ responseTime
]

{ #category : 'accessing' }
HTTPCacheEntry >> responseTime: seconds [

	responseTime := seconds
]

{ #category : 'accessing' }
HTTPCacheEntry >> selectors [

	^ selectors
]

{ #category : 'accessing' }
HTTPCacheEntry >> selectors: someSelectors [

	selectors := someSelectors
]

{ #category : 'accessing' }
HTTPCacheEntry >> size [
	"Answer about how many bytes I take."

	^ content size + fields size + url size + 200
]

{ #category : 'accessing' }
HTTPCacheEntry >> status [

	^ status
]

{ #category : 'accessing' }
HTTPCacheEntry >> status: anInteger [

	status := anInteger
]

{ #category : 'ranges' }
HTTPCacheEntry >> totalSize [
	"Answer the size of the whole content, of which I can have a part only."

	^ range ifNil: [ content size ] ifNotNil: [ range total ]
]

{ #category : 'accessing' }
HTTPCacheEntry >> unusableAfter [
	"Answer the time after which I can never be given again, or nil when I can always be validated."

	^ unusableAfter
]

{ #category : 'accessing' }
HTTPCacheEntry >> unusableAfter: seconds [

	unusableAfter := seconds
]

{ #category : 'accessing' }
HTTPCacheEntry >> url [

	^ url
]

{ #category : 'accessing' }
HTTPCacheEntry >> url: aString [

	url := aString
]
