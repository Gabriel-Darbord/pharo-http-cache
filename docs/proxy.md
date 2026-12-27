# In front of a server

`HTTPCacheProxy` is a small shared cache between clients and one server, the origin.

```smalltalk
origin := ZnServer startOn: 8081.
proxy := HTTPCacheProxy on: 8080 origin: 'http://localhost:8081'.
proxy start.
ZnClient new get: 'http://localhost:8080/random/64'.
proxy cache log last explanation
```

The last line says that this answer was not kept: its server did not say for how long it is
fresh, and gave no `ETag`.

It is a `ZnServer`: `start`, `stop`, `bindingAddress:` and the log are the same. As every
`ZnServer`, it listens to the whole network, unless you give it an address:

```smalltalk
proxy bindingAddress: NetNameResolver loopBackAddress
```

The cache is in memory at first. To use a folder:

```smalltalk
cache := HTTPCache onDisk: 'proxy-cache' asFileReference.
cache beShared.
proxy cache: cache
```

Do not forget `beShared`. Without it, the cache follows the rules for one user, and gives the
private answer of one user to the next one.

## What it keeps

Only what its origin allows for many users:

- Nothing with `Cache-Control: private`.
- Nothing that was asked for with `Authorization`, unless the answer has `public`, `s-maxage` or
  `must-revalidate`.
- Nothing with `Set-Cookie`, unless the answer says for how long it is fresh. This is a rule of
  this cache, not of the RFC.

**An origin that chooses its answer by a cookie must say so**, with `Cache-Control: private` or
with `Vary: Cookie`. A cache cannot see it.

## What it changes

It passes on any method, any address, any status and the bytes of a content as they came, interim
answers such as 103 included. A content that comes slowly, such as a stream of events, is passed on
part by part.

It adds `Age` and `Cache-Status` to an answer, a `Date` when there is none, and `Via` to a request. A
CR or null inside of a header becomes a space, because another program could read it as the end of a
line.

When the origin cannot be reached, the client gets 502, or an old answer if that is allowed.

When the connection to the origin breaks in the middle of an answer, the proxy breaks off its answer
too, so the client sees that something is missing. [The rules](rules.md#what-is-kept) say what the
proxy can see. For a client that asks with HTTP/1.0, an answer without a size ends when the connection
does. So the proxy resets the connection when such an answer is cut, also when the proxy itself is
stopped or killed.

## How many clients

It takes 32 connections at the same time, as Zinc does by default, and answers 503 to one more.
For more clients, raise two numbers before the start. The second is the number of semaphores that
the VM has for sockets: a socket needs three, and each client can need a second socket, to the
origin. When they are used up, the image ends.

```smalltalk
proxy maximumNumberOfConcurrentConnections: 100.
Smalltalk vm maxExternalSemaphoresSilently: 1024
```

## What it does not do

It has one origin, speaks HTTP/1.1 without TLS, and opens a connection to the origin for each
request that it sends. For a site with much traffic, use nginx, Varnish or Apache Traffic
Server.
