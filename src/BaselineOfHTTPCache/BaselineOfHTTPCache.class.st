"
I say what to load of HTTPCache.

	Metacello new
		baseline: 'HTTPCache';
		repository: 'github://Gabriel-Darbord/pharo-http-cache:main/src';
		load

Without a group, that is the cache, the proxy and the inspector. The group tests adds the tests, and checks what the scripts in the folder checks need.
"
Class {
	#name : 'BaselineOfHTTPCache',
	#superclass : 'BaselineOf',
	#category : 'BaselineOfHTTPCache',
	#package : 'BaselineOfHTTPCache'
}

{ #category : 'baselines' }
BaselineOfHTTPCache >> baseline: spec [

	<baseline>
	spec for: #common do: [
			spec
				package: 'HTTPCache-Core';
				package: 'HTTPCache-Proxy' with: [ spec requires: #( 'HTTPCache-Core' ) ];
				package: 'HTTPCache-Inspector' with: [ spec requires: #( 'HTTPCache-Core' ) ];
				package: 'HTTPCache-Tests' with: [ spec requires: #( 'HTTPCache-Proxy' 'HTTPCache-Inspector' ) ];
				package: 'HTTPCache-Checks' with: [ spec requires: #( 'HTTPCache-Proxy' ) ];
				group: 'core' with: #( 'HTTPCache-Core' );
				group: 'default' with: #( 'HTTPCache-Core' 'HTTPCache-Proxy' 'HTTPCache-Inspector' );
				group: 'tests' with: #( 'default' 'HTTPCache-Tests' );
				group: 'checks' with: #( 'default' 'HTTPCache-Checks' );
				group: 'all' with: #( 'default' 'tests' 'checks' ) ]
]
