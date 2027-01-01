# In front of a client

## ZnClient

```smalltalk
cache := HTTPCache onDisk: 'cache' asFileReference.
client := cache newClient.
client get: 'https://example.org/'
```

`newClient` answers an `HTTPCacheClient`, which is a `ZnClient`. Options, redirects, cookies,
passwords, retries and streaming work as before. It opens a connection only when the server
must be asked.

Make one cache for the program, and as many clients as you like. A cache can be used by
several processes. A client, as every `ZnClient`, by one at a time.

`cache get: url` is short for a client that is used once. It answers the contents, and signals
an error when the status is not a success.

One thing is different from `ZnClient`: that one sends the contents of a `POST` again with a
`GET` that follows it. This client does not, because such a `GET` cannot be kept.

## What you can set

| Message to the cache | What it does | At first |
| --- | --- | --- |
| `sizeLimit:` | The most bytes it keeps | 32 MB in memory, 256 MB in a folder |
| `beShared` | Follow the rules for a cache of many users | One user |
| `staleWhenUnreachable:` | Give an answer that is stale by this much when the server cannot be reached | Never |
| `collapseLimit:` | How long a process waits for the same request of another one | 10 seconds |
| `logLimit:` | How many events the log keeps | 200 |
| `switchOff` | Send everything, keep nothing | On |

`cache policy` has two more: `heuristicFraction:` and `heuristicLimit:`, see
[the rules](rules.md#how-long-an-answer-is-fresh).

An answer larger than half of `sizeLimit:` is not kept. Its reader gets it all the same.

To forget something:

```smalltalk
cache invalidate: 'https://example.org/data.json'.
cache removeAll
```

## Large contents

With a client that streams, the content goes to the program and into the store at the same
time:

```smalltalk
client := cache newClient.
client streaming: true.
stream := client get: 'https://example.org/large.zip'.
[ stream atEnd ] whileFalse: [ "read some" ].
client close
```

It is kept when it was read to its end. When the program closes the stream before that, nothing
is kept.

A cache in memory holds each content whole. Use a folder for large ones.

### HTTP/2

With the `client` group of [pharo-http2](https://github.com/Gabriel-Darbord/pharo-http2)
loaded, use `streamHTTP2:through:` for a large download. The cache itself needs only Zinc.

```smalltalk
cache := HTTPCache onDisk: 'cache' asFileReference.
cache sizeLimit: 3 * 1024 * 1024 * 1024.
http2 := H2Client to: 'https://example.org'.
[
    response := cache
        streamHTTP2: (ZnRequest get: 'https://example.org/large.zip')
        through: http2.
    response entity ifNotNil: [ :entity |
        [ 'large.zip' asFileReference binaryWriteStreamDo: [ :out |
            entity stream writeOn: out ] ] ensure: [ entity close ] ]
] ensure: [ http2 close ]
```

The answer is a `ZnResponse` as soon as the headers arrive. On a hit the same stream protocol
reads from the file. To take a piece at a time, use `next:` for a given count or
`readAvailableInto:startingAt:count:` for what has come so far. Read to the end, even when
you know the size. The server can still reset the stream after sending that many bytes.

Closing the entity early cancels just that download. You can keep `http2` open for other
requests. A reset during a read signals `H2StreamEnded`. In either case the cache drops the
unfinished copy and wakes anyone waiting for it. If the connection fails or the stream resets
before the headers, the cache can [give an old answer](#a-server-that-is-down).

## Another client

A client that speaks with the messages of Zinc needs one block. Here
[pharo-http2](https://github.com/Gabriel-Darbord/pharo-http2) reads the whole answer
into memory.

```smalltalk
http2 := H2Client to: 'https://example.org'.
request := ZnRequest get: 'https://example.org/data.json'.
response := cache executeZinc: request through: [ :each | http2 execute: each ]
```

The block gets a request, sends it, and answers what came. The request is not always yours: the
cache adds `If-None-Match` or `If-Modified-Since` when it asks whether something has changed.

A `ZnClient` in this block reads the whole answer first. It then does not notice a connection that
breaks, nor a chunk that was cut, and the cache gets no sign of it. With `streaming: true` in that
client, the cache reads the answer itself and sees both. `HTTPCache>>newClient` always does.

For anything else, there are two classes without Zinc, `HTTPCacheRequest` and
`HTTPCacheResponse`:

```smalltalk
request := HTTPCacheRequest method: 'GET' url: 'https://example.org/data.json'.
response := cache execute: request through: [ :each |
	HTTPCacheResponse
		status: 200
		fields: (HTTPCacheFields new add: 'Cache-Control' value: 'max-age=60'; yourself)
		body: (HTTPCacheBytesBody on: 'hello' asByteArray) ].
response contents
```

Three things to know:

- The block signals a `NetworkError` when the server cannot be reached. Then the cache can
  give an old answer.
- Read the answer to its end, or close it. It is stored while it is read.
- `execute:through:inBackground:` takes a second block, for `stale-while-revalidate`. It runs in
  another process, so it needs a connection of its own. Without it, that directive is not used.

## Several processes, one request

When a process asks for something that another process of the image is fetching, it waits, and
then gets the stored answer. When that answer could not be kept, or when it takes more than
`collapseLimit:`, it sends its own request. Two images do not wait for each other.

## A server that is down

An answer can say for how long it may be given in the place of an error (`stale-if-error`). For
all others, you decide:

```smalltalk
cache staleWhenUnreachable: 1 day
```

An answer with `must-revalidate` or `no-cache` is never given then, as the RFC asks. In a shared
cache, neither is one with `proxy-revalidate` or `s-maxage`. To see
what happened, look at `client event isHit` or at
[the explanation](why.md).
