Extension { #name : 'HTTPCacheEvent' }

{ #category : '*HTTPCache-Inspector' }
HTTPCacheEvent >> inspectionExplanation: aBuilder [

	<inspectorPresentationOrder: 0 title: 'Why'>
	^ aBuilder newText
		  text: self explanation;
		  beNotEditable;
		  yourself
]
