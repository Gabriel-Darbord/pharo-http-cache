# The rules

The cache follows [RFC 9111](https://www.rfc-editor.org/rfc/rfc9111) (caching), the parts of
[RFC 9110](https://www.rfc-editor.org/rfc/rfc9110) on conditions and ranges, and
[RFC 5861](https://www.rfc-editor.org/rfc/rfc5861) (`stale-while-revalidate`,
`stale-if-error`). This page says what it does where they leave a choice.

The code is in `HTTPCachePolicy` and its two subclasses, which know no network and no store. To
change a rule, make a subclass and give it to `HTTPCache>>policy:`.

## How long an answer is fresh

The first of these that is there counts: `s-maxage` (in a shared cache only), `max-age`,
`Expires`. Else the cache guesses: a tenth of the time between `Last-Modified` and `Date`, and at
most one day. Without `Last-Modified`, or with a status that the RFC does not allow to guess for,
the lifetime is 0.

An answer whose age is equal to its lifetime is stale. Time is counted in whole seconds.

## Headers that are wrong

| What came | What the cache does |
| --- | --- |
| `max-age` that is no number | The answer is stale |
| `max-age` twice | The first one counts |
| A number that is too large | It counts as more than 300 years |
| `Expires` that is no date, or twice | The answer is stale |
| `Age` with several values | The first one counts. One that is no number is not read |
| `Date` that is no date | The time at which the answer came is taken |
| White space around `=`, or a quote that never ends | Every directive that could be meant counts |
| No `Date` | The time at which the answer came becomes its `Date`, in the store and for the client |
| A CR, LF or null inside of a value | It becomes a space |

## What is kept

- An answer to `GET`. Also one to `POST`, when it names its own address in `Content-Location` and
  says for how long it is fresh.
- Not one to `HEAD`. But a `HEAD` renews the stored answer to a `GET`, or throws it out.
- Not a 304, 412 or 416, which answer only their own request, and not `Vary: *`.
- Not an answer that could never be given again, because it is stale when it comes and cannot be
  validated.
- With `must-understand`, only a status whose rules the cache knows. Then `no-store` beside it is
  ignored, as the RFC says.
- With `no-cache="Name"` or `private="Name"`, all but these headers.
- A `Set-Cookie` is kept with its answer by a cache for one user, but the client does not take the
  cookie again from a stored answer.

An answer that was cut is never kept, and reading it signals `HTTPCacheIncomplete`. The cache sees that
something is missing when:

- fewer bytes came than `Content-Length` said, or the last chunk did not come,
- an answer that says neither how long it is nor comes in chunks ends with a connection that broke,
  for example because the server crashed. When the server closed the connection, the answer is
  complete.

With TLS, one cut cannot be seen in such an answer. A server says goodbye before it closes
(`close_notify`), and the TLS plugin of the VM does not tell whether it did. So an answer that somebody
cut by closing the connection counts as complete. A reset is seen with TLS too.

A reset is seen on macOS and on Linux. On Windows this is not checked.

A user and a password in an address are never stored. They become the header `Authorization`, as in a
`ZnClient`, unless the request has one already. As there, a user without a password is not sent.

## One user, or many

A cache for one user keeps what is marked `private`. It gives the answer to a request with
`Authorization` only to a request with the same one, unless the answer says `public`. The RFC does
not ask for this. But a program can use one server with two accounts.

A shared cache keeps nothing that is private, see [the proxy](proxy.md#what-it-keeps).

## Asking again

The cache sends the `ETag` as `If-None-Match` and the `Last-Modified` as `If-Modified-Since`. The
conditions of the program are held back, and judged against the answer that the cache then has.
So a program that sends `If-None-Match` itself can still get its 304.

A 304 renews the stored headers, all but `Content-Length`, `Content-Encoding` and
`Content-Range`, which speak of the bytes that are stored. When a 304 names another `ETag` than
the stored one, the stored answer is thrown out and the request is sent again without a
condition.

After an answer with an error, 4xx or 5xx, the stored one stays. After 404 or 410 it goes.

When the clock of the computer went back, the age of a stored answer cannot be known. The server is
asked.

## What makes an answer invalid

A `PUT`, `POST`, `DELETE`, `PATCH`, or a method that the cache does not know, whose answer is no
error. The addresses in `Location` and `Content-Location` go too, when they are on the same
server. The same happens when the connection breaks before an answer comes, because the server
may have done it.

An answer to a `GET` or a `POST` that was sent before that is not kept when it comes after it.

## Old answers

A stale answer is given without asking in two cases: the request says `max-stale`, or the answer
says `stale-while-revalidate`. In the second case, the cache asks behind the answer.

A stale answer is given in the place of an error when `stale-if-error` allows it, in the answer or
in the request, or when the program said
[`staleWhenUnreachable:`](client.md#a-server-that-is-down). An error is a server that cannot be
reached, an answer that cannot be read, or a status 500, 502, 503 or 504.

`must-revalidate` and `no-cache` forbid all of it. In a shared cache, so do `proxy-revalidate` and
`s-maxage`.

## Requests

`no-store` in a `GET` or `HEAD` sends it on, and changes nothing in the store. `only-if-cached`
gets 504 when there is nothing to give. `max-age`, `min-fresh`, `max-stale` and `no-cache` do what
the RFC says. `Pragma: no-cache` is `no-cache` when there is no `Cache-Control`.

A `GET` with a content is sent on, and its answer is not kept: the content could change the
answer, and it is no part of the address.

## Parts

A request with one range gets its part from a stored whole answer. A stored part answers a
request for a range inside of it. A request with several ranges is sent on.
