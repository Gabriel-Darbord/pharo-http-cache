# Changelog

## Unreleased

- `HTTPCache>>streamHTTP2:through:` streams a download through the disk cache with an
  optional `H2Client`. Closing the stream early cancels only that download. The cache checks
  the declared size before storing and honours `stale-if-error` on connection failures and
  resets before the headers.
- A cache that follows RFC 9111, for one user or for many: freshness, `Vary`, `Authorization`,
  the directives of requests and answers, and what an unsafe method makes invalid.
- Asking again with `ETag` and `Last-Modified`, `stale-while-revalidate` and `stale-if-error`
  (RFC 5861), `HEAD`, and parts of a file.
- Answers are kept in memory, or in a folder that several images can use. An image can be
  killed while it writes. Both have a limit of size.
- `HTTPCache>>newClient` is a `ZnClient` in front of which the cache stands. Other clients come
  in with `executeZinc:through:` or `execute:through:`.
- `HTTPCacheProxy`, a shared cache in front of a server.
- For each answer the rule of the RFC and its sentence, `Cache-Status` (RFC 9211), and pages in
  the inspector.
