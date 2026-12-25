# Seeing why

## One answer

A client knows what the cache did for its last answer, and why:

```smalltalk
client get: 'https://example.org/data.json'.
client event explanation
```

```
GET https://example.org/data.json -> 200
fetch: requestNoCache (RFC 9111 section 5.2.1.4)
	"The no-cache request directive indicates that the client prefers a stored response not be used to satisfy the request without successful validation on the origin server."
the server answered 200
keep: explicitFreshness (RFC 9111 section 3): 60 seconds, maxAge (RFC 9111 section 4.2.1)
	"the response contains at least one of the following: [...] an Expires header field; a max-age response directive"
```

The first part says what was done with the request: `use`, `use and renew`, `ask again` (has it
changed?), `fetch`, or `refuse`. The last part says what was done with the new answer: `keep` or
`do not keep`. Each has the name of a rule, its place in
the RFC, and its sentence. A rule with the source `this cache` is a choice of this library;
[the rules](rules.md) lists them.

`client event isHit` is true when no request was sent for the answer.

## Before asking

```smalltalk
cache explain: 'https://example.org/data.json'
```

This says what the cache would do with a plain `GET` now. It sends nothing.

## The last answers

`cache log` has the last events, the newest at the end:

```smalltalk
(cache log reject: [ :each | each isHit ]) collect: [ :each | each url ]
```

It is in memory only. It holds addresses, but no header and no content.

## In the inspector

Inspect a cache. The page `Stored` has a line for each stored answer: fresh or stale, the
seconds that are left, the status, the size and the address. The page `Answers given` is the log.
Select a line to read its explanation.

## For other programs

Each answer has the header `Cache-Status` of [RFC 9211](https://www.rfc-editor.org/rfc/rfc9211):

```
Pharo; hit; ttl=60; detail=fresh
Pharo; fwd=stale; fwd-status=304; ttl=60; stored; detail=validated
```

`detail` is the name of the rule. `Pharo` is the name of the cache; `cache name: 'images'` changes
it. When the server's own caches wrote this header, theirs come first.
