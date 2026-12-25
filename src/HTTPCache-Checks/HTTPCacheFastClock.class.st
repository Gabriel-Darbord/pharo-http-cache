"
I am sixty times as fast as the time. What a store does after five minutes, it does after five seconds with me. All images of one check that use me tell the same time.

	HTTPCacheFastClock new now
"
Class {
	#name : 'HTTPCacheFastClock',
	#superclass : 'HTTPCacheClock',
	#category : 'HTTPCache-Checks-Disk',
	#package : 'HTTPCache-Checks',
	#tag : 'Disk'
}

{ #category : 'accessing' }
HTTPCacheFastClock >> microseconds [

	^ super microseconds * 60
]
