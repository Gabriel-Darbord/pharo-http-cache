"
I am signalled when a stored content is gone, because another image removed it, or when it is not what was written. The store forgot it before I am signalled.

When nothing of the content was given yet, the cache sends the request to the server, and nobody sees me. Later, in the middle of a large body, I reach the reader: who asks again gets the content from the server. HTTPCacheClient does so, unless it is streaming.
"
Class {
	#name : 'HTTPCacheLostContent',
	#superclass : 'HTTPCacheIncomplete',
	#category : 'HTTPCache-Core-Bodies',
	#package : 'HTTPCache-Core',
	#tag : 'Bodies'
}
