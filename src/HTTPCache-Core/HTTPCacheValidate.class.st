"
I decide to ask the server if the stored answer has changed, with If-None-Match and If-Modified-Since (RFC 9111 section 4.3.1).
"
Class {
	#name : 'HTTPCacheValidate',
	#superclass : 'HTTPCacheFetch',
	#category : 'HTTPCache-Core-Rules',
	#package : 'HTTPCache-Core',
	#tag : 'Rules'
}

{ #category : 'requests' }
HTTPCacheValidate >> requestFrom: aRequest [
	"My own conditions take the place of the client's: when the server says that the stored answer has not changed, the client's conditions are judged against that one."

	| request |
	request := aRequest copy.
	request fields
		remove: 'If-None-Match';
		remove: 'If-Modified-Since'.
	entry entityTag ifNotNil: [ :tag | request fields at: 'If-None-Match' put: tag ].
	entry lastModifiedSeconds ifNotNil: [ :seconds | request fields at: 'If-Modified-Since' put: entry lastModified ].
	^ request
]

{ #category : 'testing' }
HTTPCacheValidate >> validatesEntry [

	^ true
]

{ #category : 'accessing' }
HTTPCacheValidate >> verb [

	^ 'ask again'
]
