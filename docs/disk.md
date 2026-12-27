# The folder

```smalltalk
cache := HTTPCache onDisk: 'cache' asFileReference.
cache sizeLimit: 1024 * 1024 * 1024
```

The folder is made when it is not there. Delete it whenever no image uses it. Do not put other
files in it.

## Secrets

The folder holds the addresses, the headers and the contents of answers **as they came, not
encrypted**. An address can have a key in it, a header can be `Set-Cookie`, a content can be a
private message.

- On macOS and Linux, the directories have the rights 700: only their owner can go in. On
  Windows, they have the rights of the folder that they are in.
- Of a request, no header is written. When `Vary` names one, the file has a digest of its value
  with a random salt, which is enough to compare. The same is done with `Authorization`.
- A user and a password in an address are not written.
- A backup of the computer would copy the folder. It has a `CACHEDIR.TAG`, which tells programs
  such as `tar` and `borg` that they can leave it out, when they are asked to.

A program that must leave nothing on the disk uses `HTTPCache inMemory`.

## The limit

`sizeLimit:` counts whole blocks of 4096 bytes, so many small files are not free. The size of the
directories themselves is not counted. Room is reserved before anything is written, so the files
never take more than the limit, not even for a moment.

When there is no room, entries go until a tenth is free: first those that can never be given
again, then those that were not used for the longest time.

## Several images

Several images can use one folder at the same time. What one has written, the next one finds
at once, because no image keeps an index. **They must have the same `sizeLimit:`**.

A cache for one user and a shared one can have the same folder. They use two directories in it,
so that a private answer never gets into the shared cache.

When an image invalidates an address, it leaves a mark for an hour. An answer that another image
asked for before that is then not kept.

## When an image is killed

A file is written under another name, and renamed when it is complete. The headers come last.
So an entry is there and complete, or it is not there.

What a killed image was writing stays, and is counted, until it is five minutes old. An image
reserves up to a sixteenth of the limit while it writes. So when many images are killed
within five minutes, the folder can be full of what they left. Until that is removed, other
entries can go to make room, and new answers may not be kept. The program gets its answers all
the same.

## When the computer loses power

The cache does not ask the system to write to the disk at once (`fsync`), because that takes
longer than many requests. So after a loss of power, a file can be there with a part of its
content missing. Each file has a checksum for every 256 KB, which is compared before the bytes are
given. When it is wrong, the entry is removed. If nothing was given yet, the request is sent again.
If a part of a large content was already given, the reader gets an `HTTPCacheLostContent` error.

## Why files

Two designs were built and compared. The other one is a journal, as in many databases: all
entries go to the end of one file, and an index in memory says where each one is. It is in
`HTTPCache-Checks`, and this compares them again:

```sh
checks/run.sh designs
```

One run on a laptop with an SSD, on Pharo 14, times in milliseconds for one entry:

| | Files | Journal |
| --- | --- | --- |
| **1000 entries of 4 KB:** write | 1.4 | 0.05 |
| read | 0.7 | 0.05 |
| renew after a 304 | 1.5 | 0.09 |
| write when the limit is reached | 1.8 | 0.3 |
| open the folder | 0.9 | 6.7 |
| entries lost with one block of the disk | 1 | 179 on average, 779 at most |
| **30 entries of 1 MB:** write | 8.2 | 10 |
| read | 7.9 | 16 |
| renew after a 304 | 0.8 | 27 |
| write when the limit is reached | 10 | 22 |
| entries lost with one block of the disk | 1 | 0.2 on average, 1 at most |

The lost block is chosen at random ten times, so its numbers change with each run.

The journal is much faster for small entries. The files were chosen all the same:

- A request on the network takes much longer than a millisecond, so nobody sees the difference.
- What a crash or a bad block takes away is one entry, and not all that came after it in the
  journal.
- Several images need no common index, and no lock.
- A 304 writes the headers only. The journal of this comparison writes the entry again.

A journal in several files, with the large contents outside, would do better than the one
compared here. It would also be much more code.
