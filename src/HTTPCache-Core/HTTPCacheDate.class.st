"
I read and write the dates of HTTP (RFC 9110 section 5.6.7) as whole seconds since 1970.

	HTTPCacheDate parse: 'Sun, 06 Nov 1994 08:49:37 GMT' now: 0. ""784111777""
	HTTPCacheDate print: 784111777 ""'Sun, 06 Nov 1994 08:49:37 GMT'""

I read the three formats that the RFC names, and answer nil for anything else: a cache must take a date it cannot read as a time in the past, so being lenient would make an answer fresh that its server did not mean so.
"
Class {
	#name : 'HTTPCacheDate',
	#superclass : 'Object',
	#category : 'HTTPCache-Core-Rules',
	#package : 'HTTPCache-Core',
	#tag : 'Rules'
}

{ #category : 'constants' }
HTTPCacheDate class >> dayNames [

	^ #( 'sun' 'mon' 'tue' 'wed' 'thu' 'fri' 'sat' )
]

{ #category : 'private' }
HTTPCacheDate class >> daysTo: year month: month day: day [
	"Answer the days since 1 January 1970."

	^ (Date year: year month: month day: day) julianDayNumber - 2440588
]

{ #category : 'private' }
HTTPCacheDate class >> isZone: aString [

	^ aString sameAs: 'GMT'
]

{ #category : 'constants' }
HTTPCacheDate class >> longDayNames [

	^ #( 'sunday' 'monday' 'tuesday' 'wednesday' 'thursday' 'friday' 'saturday' )
]

{ #category : 'constants' }
HTTPCacheDate class >> monthNames [

	^ #( 'jan' 'feb' 'mar' 'apr' 'may' 'jun' 'jul' 'aug' 'sep' 'oct' 'nov' 'dec' )
]

{ #category : 'private' }
HTTPCacheDate class >> number: aString size: anInteger [

	^ (aString size = anInteger and: [ HTTPCacheDirectives isNumber: aString ]) ifTrue: [ aString asInteger ]
]

{ #category : 'converting' }
HTTPCacheDate class >> parse: aString now: nowSeconds [
	"Answer the seconds since 1970, or nil when it is no date of HTTP. The time now is needed for a year of two digits only."

	| parts |
	parts := aString trimBoth substrings: ' '.
	(parts anySatisfy: [ :each | each isEmpty ]) ifTrue: [ ^ nil ].
	parts size = 6 ifTrue: [ ^ self parseFixed: parts of: aString trimBoth ].
	parts size = 4 ifTrue: [ ^ self parseObsolete: parts of: aString trimBoth now: nowSeconds ].
	parts size = 5 ifTrue: [ ^ self parseC: parts of: aString trimBoth ].
	^ nil
]

{ #category : 'private' }
HTTPCacheDate class >> parseC: parts of: aString [
	"Sun Nov  6 08:49:37 1994"

	| day |
	(aString size = 24 and: [ self dayNames includes: parts first asLowercase ]) ifFalse: [ ^ nil ].
	day := self number: parts third size: parts third size.
	^ self
		  year: (self number: parts fifth size: 4)
		  month: parts second
		  day: day
		  time: parts fourth
]

{ #category : 'private' }
HTTPCacheDate class >> parseFixed: parts of: aString [
	"Sun, 06 Nov 1994 08:49:37 GMT"

	(aString size = 29 and: [ parts first size = 4 and: [ parts first last = $, and: [ self isZone: parts last ] ] ]) ifFalse: [
		^ nil ].
	(self dayNames includes: (parts first first: 3) asLowercase) ifFalse: [ ^ nil ].
	^ self
		  year: (self number: parts fourth size: 4)
		  month: parts third
		  day: (self number: parts second size: 2)
		  time: parts fifth
]

{ #category : 'private' }
HTTPCacheDate class >> parseObsolete: parts of: aString now: nowSeconds [
	"Sunday, 06-Nov-94 08:49:37 GMT. A year that seems to be more than 50 years ahead is the last one in the past with the same two digits."

	| date year seconds |
	(parts first last = $, and: [ self isZone: parts last ]) ifFalse: [ ^ nil ].
	(self longDayNames includes: parts first allButLast asLowercase) ifFalse: [ ^ nil ].
	date := parts second splitOn: $-.
	date size = 3 ifFalse: [ ^ nil ].
	year := (self number: date third size: 2) ifNil: [ ^ nil ].
	year := (DateAndTime fromUnixTime: nowSeconds) year // 100 * 100 + year.
	seconds := self
		           year: year
		           month: date second
		           day: (self number: date first size: 2)
		           time: parts third.
	seconds ifNil: [ ^ nil ].
	^ seconds > (nowSeconds + (50 * 31556952))
		  ifTrue: [
				  self
					  year: year - 100
					  month: date second
					  day: (self number: date first size: 2)
					  time: parts third ]
		  ifFalse: [ seconds ]
]

{ #category : 'converting' }
HTTPCacheDate class >> print: seconds [

	| time |
	time := (DateAndTime fromUnixTime: seconds) asUTC.
	^ String streamContents: [ :stream |
			  stream
				  nextPutAll: (self dayNames at: time dayOfWeek) capitalized;
				  nextPutAll: ', '.
			  time dayOfMonth
				  printOn: stream
				  base: 10
				  length: 2
				  padded: true.
			  stream
				  space;
				  nextPutAll: (self monthNames at: time month) capitalized;
				  space.
			  time year
				  printOn: stream
				  base: 10
				  length: 4
				  padded: true.
			  stream space.
			  time hour
				  printOn: stream
				  base: 10
				  length: 2
				  padded: true.
			  stream nextPut: $:.
			  time minute
				  printOn: stream
				  base: 10
				  length: 2
				  padded: true.
			  stream nextPut: $:.
			  time second
				  printOn: stream
				  base: 10
				  length: 2
				  padded: true.
			  stream nextPutAll: ' GMT' ]
]

{ #category : 'private' }
HTTPCacheDate class >> year: year month: monthName day: day time: aString [
	"Answer nil when a part is missing or out of its bounds. A second of 60 is a leap second."

	| month time |
	month := self monthNames indexOf: monthName asLowercase.
	(year isNil or: [ day isNil or: [ month = 0 ] ]) ifTrue: [ ^ nil ].
	(year >= 1 and: [ day between: 1 and: (Month daysInMonth: month forYear: year) ]) ifFalse: [ ^ nil ].
	(aString size = 8 and: [ (aString at: 3) = $: and: [ (aString at: 6) = $: ] ]) ifFalse: [ ^ nil ].
	time := #( 1 4 7 ) collect: [ :index | self number: (aString copyFrom: index to: index + 1) size: 2 ].
	(time includes: nil) ifTrue: [ ^ nil ].
	(time first <= 23 and: [ time second <= 59 and: [ time third <= 60 ] ]) ifFalse: [ ^ nil ].
	^ (self daysTo: year month: month day: day) * 86400 + (time first * 3600) + (time second * 60) + time third
]
