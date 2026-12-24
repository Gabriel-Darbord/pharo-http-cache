Extension { #name : 'HTTPCache' }

{ #category : '*HTTPCache-Inspector' }
HTTPCache >> inspectionLog: aBuilder [
	"The newest first."

	<inspectorPresentationOrder: 1 title: 'Answers given'>
	^ aBuilder newTable
		  addColumn: ((SpStringTableColumn title: 'What' evaluated: [ :each | each decision verb ]) width: 90);
		  addColumn: ((SpStringTableColumn title: 'Rule' evaluated: [ :each | each decision reason rule name ]) width: 150);
		  addColumn: ((SpStringTableColumn title: 'Method' evaluated: #method) width: 80);
		  addColumn: ((SpStringTableColumn title: 'Status' evaluated: #status) width: 70);
		  addColumn: (SpStringTableColumn title: 'Address' evaluated: #url);
		  items: self log reversed;
		  beResizable;
		  yourself
]

{ #category : '*HTTPCache-Inspector' }
HTTPCache >> inspectionStored: aBuilder [

	<inspectorPresentationOrder: 0 title: 'Stored'>
	^ aBuilder newTable
		  addColumn: ((SpStringTableColumn title: 'State' evaluated: #stateName) width: 70);
		  addColumn: ((SpStringTableColumn title: 'Seconds left' evaluated: #secondsLeft) width: 110);
		  addColumn: ((SpStringTableColumn title: 'Status' evaluated: [ :each | each entry status ]) width: 70);
		  addColumn: ((SpStringTableColumn title: 'Bytes' evaluated: [ :each | each entry content size ]) width: 90);
		  addColumn: (SpStringTableColumn title: 'Address' evaluated: [ :each | each entry url ]);
		  items: (HTTPCacheStoredAnswer allIn: self);
		  beResizable;
		  yourself
]
