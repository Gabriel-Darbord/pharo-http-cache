# Tests and checks

The tests need nothing but the image. The checks compare the cache with other programs, kill it,
and measure it.

## Tests

Load the group `tests`, then run the package `HTTPCache-Tests` in the test runner. The tests use
servers in the same image only, and folders that they make themselves. The clock is one that they
turn by hand.

## Checks

```sh
checks/run.sh                        # all of them, on Pharo 14
PHARO=130 checks/run.sh cache-tests  # one of them, on Pharo 13
```

It runs on macOS and on Linux. The head of [the script](../checks/run.sh) says which programs it
needs and what can be set. It downloads the newest image of that Pharo and loads this checkout. It
ends with an error when a check fails, and then says where the logs are.

| Check | What it does |
| --- | --- |
| `cache-tests` | Runs [cache-tests](https://github.com/http-tests/cache-tests), the tests that browsers and proxies are compared with. |
| `conversations` | Plays 20,000 random conversations to this cache and to the one of [undici](https://github.com/nodejs/undici), and compares what they do. |
| `kill` | Kills an image 200 times while two of them write into one folder. |
| `memory` | Sends 1 GB through the proxy and both streaming clients, and measures memory use. |
| `designs` | Compares two ways to store on disk, see [the folder](disk.md#why-files). It cannot fail. |

The versions of cache-tests and undici are pinned. Nothing of them is in this repository. Both
have their own licences: BSD-3-Clause and MIT.

## cache-tests

The suite has a server and a client in JavaScript. The proxy of this library stands between
them, three times: as a cache for one user, as a shared cache, and switched off. Switched off, no
optimal test may pass. This shows that the suite can see the difference.

It has 480 tests at the pinned commit: 182 are required, 153 are optimal, and 145 only look at what
a cache does. It says itself that it is no proof of conformance. Some tests are for one kind of
cache only.

| | Required | Optimal |
| --- | --- | --- |
| Cache for one user | 152 of 163 | 107 of 121 |
| Shared cache | 169 of 179 | 136 of 151 |

**The required tests that do not pass** are these, and any other one is a failure of the check:

- Ten tests of `CDN-Cache-Control` (their names begin with `cdn-`). That header is for the caches of
  a content network, and this cache does not claim to be one. Both kinds.
- `cc-resp-immutable-stale`, for the cache of one user. It wants the `max-age=0` that a browser
  sends when somebody reloads a page.

**The optimal tests that do not pass:**

- Seven more of `CDN-Cache-Control`.
- `vary-normalise-lang-select` and `vary-normalise-lang-order`. They want the cache to understand
  `Accept-Language`.
- Four named `partial-store-partial-reuse-partial`. Their server says in `Content-Range` that it
  sends 6 bytes, and sends 5. This cache does not keep a part whose size is wrong.
- `partial-store-partial-complete`. It wants the cache to ask for the rest of a part.
- `conditional-lm-fresh-no-lm`, for the shared cache. The stored answer has no `Last-Modified`, and
  the cache gives it whole, as section 4.3.2 of RFC 9111 allows.

These are the results that cache-tests publishes for other caches, of all its tests:

| | Optimal | Required |
| --- | --- | --- |
| **This cache, shared** | **136** | **169** |
| Apache Traffic Server | 125 | 161 |
| **This cache, one user** | **107** | **152** |
| Apache httpd | 105 | 146 |
| nginx | 95 | 103 |
| Chrome | 91 | 131 |
| Safari | 91 | 131 |
| Fastly | 90 | 115 |
| Squid | 89 | 130 |
| Varnish | 87 | 138 |
| HAProxy | 78 | 102 |
| Caddy | 64 | 134 |
| Firefox | 63 | 119 |

This cache was written with the suite at hand. The table does not say which cache is the better
one.

## Conversations

A program makes conversations from a seed: a server with a clock, some addresses, random headers,
times and methods, and answers that fail. Both caches get the same ones, the one of undici in Node
and this one in Pharo. Then a third program looks at both.

**It knows which content is right.** The server says for each moment what it would send. An answer
from a cache that the RFC does not allow is wrong, and one is enough to fail.

**It compares what the caches did**: use, ask again, or fetch. A difference must have a name in
[differences.mjs](../checks/conversations/differences.mjs), which is a condition on the messages.
A difference without a name is a failure.

`SEED` begins the random numbers, and `CONVERSATIONS` says how many. The conversations that once
showed an error are kept in `kept.ndjson` and are played first.

### Where undici does something else

About a quarter of the requests are answered differently. Nearly all of these come from a few causes.
The first is a choice that the RFC leaves; so are all others that have no sentence.

| Cause | This cache | undici | RFC 9111 |
| --- | --- | --- | --- |
| An old answer | Keeps it, and asks if it has changed | Throws it away after some time | |
| An answer that is stale when it comes | Keeps it when it can be validated | Does not | |
| Age equal to the lifetime | Stale | Fresh | 4.2: "response_is_fresh = (freshness_lifetime > current_age)" |
| No `ETag` and no `Last-Modified` | Fetches | Asks with a time of its own | |
| `max-age` twice | The first counts | The strictest counts | 4.2.1: "either the first occurrence should be used or the response should be considered stale" |
| `Age` or `Date` that cannot be read | Keeps the answer | Does not | |
| `Authorization`, one user | Keeps the answer, and gives it to the same account only | Does not keep it, or gives it to another account when the answer allows a shared cache to keep it | 3.5 speaks of shared caches only |
| `Set-Cookie`, shared | Keeps the answer when it has a lifetime | Does not | |
| After a 304 | Gives the new headers | Gives the old ones, or forgets the answer | 3.2: "Caches are required to update a stored response's header fields from another (typically newer) response in several situations" |
| Two answers match | Gives the newest | Gives the first one | 4: "a cache MUST use the most recent one" |
| `immutable` without a lifetime | Guesses the lifetime | Keeps it for a year | |
| `must-understand` | Knows it | Does not | 5.2.2.3: "limits caching of the response to a cache that understands and conforms to the requirements for that response's status code" |
| 412 and 416 | Does not keep them | Keeps them | |
| `only-if-cached` with a stale answer | 504 | Sends the request | 5.2.1.7: "indicates that the client only wishes to obtain a stored response" |
| `max-stale` without a number | Accepts any age | Ignores it | 5.2.1.2: "If no value is assigned to max-stale, then the client will accept a stale response of any age." |
| An unsafe request with `no-store`, or one that failed | Makes the address invalid | Does not | 4.4: "MUST invalidate the target URI" after a non-error status |

### Planted faults

The same conversations are played with a fault in the cache: `Vary` is not looked at, `Age` is not
read, or a 304 does not change the stored headers. Each time, the check must find wrong answers.
The tests of the image find these faults too.

## Kill

Two images read, write, renew and invalidate in one folder with a limit of 8 MB. One of them after
the other gets `SIGKILL` at a random moment, and starts again. Each content can be computed from its
headers, so an image sees each byte that is wrong. The size of the folder is measured from
outside, about twenty times a second. After the last kill, another image reads all that is stored.
No entry may be broken, and the size may never be over the limit.

At that moment the folder can be full of what killed images were writing, with no entry left. So two
images run on until that is removed, and all is read once more. Now there must be entries.

Then the same is done with files that are cut or changed after each kill, as after a loss of power.
Now an image may say that a content is lost, but may give nothing that is wrong. Before all is
read for the last time, every content that is a file of its own is damaged, and the image that reads
must say that some are lost.

The clock of these images runs 60 times faster, so that what killed ones leave is removed while the
check runs. Sometimes the folder is full of it all the same, and an answer is not kept. This is
[known](disk.md#when-an-image-is-killed), counted and shown.

## Memory

A content of 1 GB goes twice through the proxy with a folder, twice through the proxy in memory,
and twice into each of two streaming clients, Zinc and HTTP/2. Checksums must be equal.
When the cache could keep the answer, the second read must leave the server alone.
The memory of the image may not grow by more than 200 MB.

Only this check loads [pharo-http2](https://github.com/Gabriel-Darbord/pharo-http2).
On one connection the server holds back bytes, sees a cancellation, resets streams after
their declared lengths and lets another finish. A waiting reader must fetch a complete
replacement. The server also answers a conditional request with 304.

An answer known to exceed the entry limit must leave no reader waiting. The check also
asks for a stale answer after a reset before the headers and again after the server stops.

## In CI

Every pull request runs the tests on each Pharo of the README's badge, and the checks but `designs`
on Pharo 14. The development version of Pharo runs in a workflow of its own, for which no merge
waits.
