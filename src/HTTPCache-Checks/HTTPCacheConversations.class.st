"
I play the random conversations of checks/conversations against the cache, and write what it did, one JSON object a line. Another program compares that with another cache, and looks for wrong answers.

	HTTPCacheConversations replay: 'conversations.ndjson' asFileReference to: 'ours.ndjson' asFileReference

The clock is the one of the conversation, and the server is an HTTPCacheConversationServer, so nothing leaves the image.
"
Class {
	#name : 'HTTPCacheConversations',
	#superclass : 'Object',
	#instVars : [
		'clock',
		'server',
		'cache',
		'behindCount'
	],
	#category : 'HTTPCache-Checks-Conversations',
	#package : 'HTTPCache-Checks',
	#tag : 'Conversations'
}

{ #category : 'running' }
HTTPCacheConversations class >> replay: anInput to: anOutput [

	^ self new replay: anInput to: anOutput
]

{ #category : 'private' }
HTTPCacheConversations >> describe: aResponseOrNil [
	"Nil is an error of the network. The body is read here, so that what it brings is stored."

	aResponseOrNil ifNil: [
			^ Dictionary new
				  at: 'status' put: 0;
				  at: 'headers' put: Dictionary new;
				  at: 'body' put: '';
				  yourself ].
	^ Dictionary new
		  at: 'status' put: aResponseOrNil status;
		  at: 'headers' put: (HTTPCacheConversationServer dictionaryOf: aResponseOrNil fields);
		  at: 'body' put: (aResponseOrNil body ifNil: [ '' ] ifNotNil: [ :body | body upToEnd asString ]);
		  yourself
]

{ #category : 'running' }
HTTPCacheConversations >> play: aDictionary [
	"Answer what the cache gives at each step of one conversation."

	clock := HTTPCacheManualClock new.
	server := HTTPCacheConversationServer new.
	cache := HTTPCache inMemory.
	cache clock: clock.
	(aDictionary at: 'kind') = 'shared' ifTrue: [ cache beShared ].
	^ Dictionary new
		  at: 'id' put: (aDictionary at: 'id');
		  at: 'results' put: ((aDictionary at: 'steps') collect: [ :each | self playStep: each ]);
		  yourself
]

{ #category : 'private' }
HTTPCacheConversations >> playStep: aStep [

	| request held response result |
	clock now: (aStep at: 'now').
	server step: aStep.
	behindCount := 0.
	request := self requestOf: aStep.
	held := (cache decide: request) entry.
	response := [
		            cache execute: request through: [ :sent | server answer: sent isBehind: false ] inBackground: [ :sent |
				            behindCount := behindCount + 1.
				            server answer: sent isBehind: true ] ]
		            on: NetworkError
		            do: [ :error | nil ].
	result := self describe: response.
	response ifNotNil: [ self waitForBackgroundOf: response event ].
	^ result
		  at: 'held' put: (held ifNotNil: [ held fields at: 'X-Answer' ifAbsent: [ nil ] ]);
		  at: 'sent' put: server sent;
		  yourself
]

{ #category : 'running' }
HTTPCacheConversations >> replay: anInput to: anOutput [
	"Answer the number of conversations."

	| count line |
	count := 0.
	anInput readStreamDo: [ :input |
			anOutput ensureDelete.
			anOutput writeStreamDo: [ :output |
					[ (line := input nextLine) isNil ] whileFalse: [
							output
								nextPutAll: (STONJSON toString: (self play: (STONJSON fromString: line)));
								nextPut: Character lf.
							count := count + 1 ] ] ].
	^ count
]

{ #category : 'private' }
HTTPCacheConversations >> requestOf: aStep [

	^ HTTPCacheRequest
		  method: (aStep at: 'method')
		  url: 'http://example.org' , (aStep at: 'path')
		  fields: (HTTPCacheFields withAll: ((aStep at: 'request') collect: [ :each | each first -> each second ]))
]

{ #category : 'private' }
HTTPCacheConversations >> waitForBackgroundOf: anEvent [
	"What is asked behind an answer is asked at the same step, before the clock goes on."

	anEvent decision sendsBehind ifFalse: [ ^ self ].
	1 to: 1000 do: [ :try |
			(behindCount > 0 and: [ cache flights size isZero ]) ifTrue: [ ^ self ].
			Processor yield ].
	self error: 'What was to be asked behind the answer did not come'
]
