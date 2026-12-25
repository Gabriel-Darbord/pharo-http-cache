# Reading a public API twice

This program reads the last thousand commits of Pharo from GitHub, a hundred at a time. It needs
no account. Without one, GitHub answers 60 requests an hour.

```smalltalk
client := (HTTPCache onDisk: 'github' asFileReference) newClient.
read := [ | requests bytes |
	requests := bytes := 0.
	1 to: 10 do: [ :page |
		| text |
		text := client get: 'https://api.github.com/repos/pharo-project/pharo/commits?per_page=100&page='
			, page printString.
		client event isHit ifFalse: [ requests := requests + 1 ].
		client event forwardStatus = 200 ifTrue: [ bytes := bytes + text utf8Encoded size ] ].
	requests -> bytes ].

first := read value.
second := read value.
2 minutes wait.
third := read value.
{ first. second. third }
```

This is what it answered on 25 December 2026:

| Reading | Requests | Bytes of content |
| --- | --- | --- |
| The first | 10 | 4,016,961 |
| The second, at once | 0 | 0 |
| The third, after more than a minute | 10 | 0 |

GitHub says `Cache-Control: public, max-age=60`, so for a minute nothing is asked. After that,
the cache sends the `ETag` of each page, and GitHub answers 304: nothing has changed. The first
reading took about four seconds and the third half a second.

GitHub's own count, in `https://api.github.com/rate_limit`, went up by 10, by 0 and by 10. So for
a client without an account, a 304 counts as a request. GitHub says that it does not count for a
[client with an account](https://docs.github.com/en/rest/using-the-rest-api/best-practices-for-using-the-rest-api).

The bytes are those of the contents after decoding. When a commit comes in between, every page
moves by one, and the third reading gets all pages again.

## An API without a lifetime

Many APIs send an `ETag` and no `max-age`. Then the cache asks each time, and mostly gets a 304.
To see which rule it was:

```smalltalk
client event explanation
```
