# HTTP cache for Pharo

[![Pharo](https://img.shields.io/badge/Pharo-13--15-%23aac9ff.svg)](https://github.com/pharo-project/pharo)
[![CI](https://github.com/Gabriel-Darbord/pharo-http-cache/actions/workflows/ci.yml/badge.svg?branch=main&event=push)](https://github.com/Gabriel-Darbord/pharo-http-cache/actions/workflows/ci.yml?query=branch%3Amain+event%3Apush)

A cache for the answers of web servers. It keeps an answer, and knows how long it is fresh.
When it is not fresh any more, the cache asks the server whether it has changed. When the
server is down, it gives the old answer, if that is allowed.

The rules are those of [RFC 9111](https://www.rfc-editor.org/rfc/rfc9111). For each answer,
the cache can say which rule it used.

## Example

```smalltalk
cache := HTTPCache onDisk: 'cache' asFileReference.
client := cache newClient.
2 timesRepeat: [
	client get: 'https://api.github.com/repos/pharo-project/pharo/commits?per_page=100' ].
client event explanation
```

The second time, nothing was sent. This is the answer:

```
GET https://api.github.com/repos/pharo-project/pharo/commits?per_page=100 -> 200
use: fresh (RFC 9111 section 4.2): age 0, lifetime 60 seconds, maxAge (RFC 9111 section 4.2.1)
	"When a response is fresh, it can be used to satisfy subsequent requests without contacting the origin server"
```

The client is a `ZnClient`, so a program that has one changes one line. After a minute, the
server is asked again. It says that nothing has changed, and sends no content.
[Reading a public API twice](docs/github.md) counts the requests and the bytes.

## Install

```smalltalk
Metacello new
	githubUser: 'Gabriel-Darbord' project: 'pharo-http-cache' commitish: 'main' path: 'src';
	baseline: 'HTTPCache';
	load
```

This loads the cache, the proxy and the pages of the inspector, without the tests. The other
groups are `core` (the cache alone), `tests`, `checks` and `all`. The only dependency is
[Zinc](https://github.com/svenvc/zinc), which every Pharo image has.

## What it does

- It is a cache for one user or for many. A shared cache never gives the private answer of
  one user to another.
- It keeps answers in memory or in a folder, under a limit of size. Several images can use one
  folder, and an image can be killed while it writes.
- A large content goes through as a stream. On disk, it is never whole in memory.
- Processes that ask for the same thing at the same time send one request.
- It stands in front of `ZnClient`, of [any other client](docs/client.md#another-client), and
  of [a server](docs/proxy.md).

## Secrets

**A folder of the cache can hold secrets**: the addresses, the headers and the contents of
answers, as they came. On macOS and Linux, only its owner can read it. On Windows, it has the
rights of the folder that it is in. `Authorization`, `Cookie` and the other headers of a request
are never written. [The page about the folder](docs/disk.md#secrets) says more.

## What it does not do

- **`CDN-Cache-Control`** (RFC 9213), which is for the caches of a content network.
- **Putting parts together.** A part of a file is kept and used for a request inside of it, but
  two parts do not become one.
- **`Vary` by meaning.** `en, fr` and `en,fr` are the same. `en, fr;q=0.5` and `fr;q=0.5, en`
  are not.
- **TLS and HTTP/2 in the proxy.**
- **Windows** was not tried. The code avoids what does not work there, but nobody has checked
  it.

## Superluminal

[Superluminal](https://github.com/ba-st/Superluminal) also has a cache, `ExpiringCache`, behind
its client for REST APIs. Take Superluminal when you write such a client: it also decodes the
answers, chooses media types, keeps a pool of connections, and can share its cache
between machines with memcached. It runs on Pharo 11, 12 and 13, and
on GemStone.

Take this cache when a program uses `ZnClient` or another client and should stay as it is, when
the answers must be there after a restart, or when the server uses more of the RFC than
`max-age`, `no-store` and `ETag`.

## Documentation

- [In front of a client](docs/client.md): `ZnClient`, other clients, streams, a server that is
  down
- [In front of a server](docs/proxy.md): the proxy
- [Seeing why](docs/why.md): explanations, the inspector, `Cache-Status`
- [The rules](docs/rules.md): what this cache does where the RFC leaves a choice
- [The folder](docs/disk.md): secrets, limits, several images, crashes, and why it is made so
- [Reading a public API twice](docs/github.md): requests and bytes, counted
- [Tests and checks](docs/checks.md): cache-tests, a comparison with another cache, killed
  images
- [Changelog](CHANGELOG.md)

## License

[MIT](LICENSE)
