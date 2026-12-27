// Sends a large answer through the cache, and looks at the memory of Pharo meanwhile.
//
//   node large.mjs MEGABYTES WORK VM IMAGE [ARGUMENT...]
//
// The answer goes twice through a proxy with a store on disk, twice through one with a store
// in memory, which is too small for it, and twice into a streaming client. It fails when a
// byte differs, when the second time does not come from the disk, and when Pharo grew by more
// than GROWTH.
import { spawn, execFileSync } from 'node:child_process'
import { createServer } from 'node:http'
import fs from 'node:fs'
import path from 'node:path'
import { crc32 } from 'node:zlib'

const [megabytes, work, vm, image, ...options] = process.argv.slice(2)
const SIZE = Number(megabytes) * 1024 * 1024
const GROWTH = 200 * 1024 * 1024
const problems = []

// Each part of 64 KB begins with its number, so that a part that is lost or doubled is seen.
const parts = function * () {
  const part = Buffer.alloc(65536, 'large ')
  for (let i = 0; i < SIZE / part.length; i++) {
    part.writeUInt32BE(i)
    yield Buffer.from(part)
  }
}
let checksum = 0
for (const part of parts()) checksum = crc32(part, checksum)

let asked = 0
const origin = createServer(async (request, response) => {
  asked++
  response.writeHead(200, { 'Content-Length': SIZE, 'Content-Type': 'application/octet-stream', 'Cache-Control': 'max-age=3600', ETag: '"large"' })
  for (const part of parts()) {
    if (!response.write(part)) await new Promise(resolve => response.once('drain', resolve))
  }
  response.end()
})
await new Promise(resolve => origin.listen(0, '127.0.0.1', resolve))
const url = `http://localhost:${origin.address().port}`

const running = new Set()
process.on('exit', () => running.forEach(child => child.kill('SIGKILL')))

const start = code => {
  const child = spawn(vm, [...options, image, 'eval', code], { stdio: ['ignore', 'pipe', 'inherit'] })
  running.add(child)
  const it = { child, said: '', memory: 0 }
  child.stdout.on('data', data => { it.said += data })
  it.exit = new Promise(resolve => child.on('exit', status => { running.delete(child); resolve(status) }))
  return it
}
const memoryOf = ({ child }) => {
  try { return Number(execFileSync('ps', ['-o', 'rss=', '-p', child.pid], { encoding: 'utf8' })) * 1024 } catch { return 0 }
}
// Runs something, and answers the most memory that the process had in the meantime.
const watch = async (it, something) => {
  let most = memoryOf(it)
  const timer = setInterval(() => { most = Math.max(most, memoryOf(it)) }, 100)
  await something()
  clearInterval(timer)
  return most
}
// Of a proxy before its first large answer. The client starts with its first one.
let idle = 0
const text = bytes => `${Math.round(bytes / 1024 / 1024)} MB`
const report = (name, seconds, before, most, expected, before_) => {
  const times = asked - before_
  console.log(`${name}: ${seconds.toFixed(1)} s, memory ${text(before)} before and at most ${text(most)}, the server was asked ${times} time(s)`)
  if (most - before > GROWTH) problems.push(`${name}: the memory grew by ${text(most - before)}`)
  if (times !== expected) problems.push(`${name}: the server was asked ${times} times`)
}

const proxy = async (kind, expected) => {
  const it = start(`HTTPCacheCheckProxy serve: '${kind}' origin: '${url}' folder: '${path.join(work, 'proxy')}' megabytes: ${3 * megabytes}`)
  while (!/listening \d+\n/.test(it.said)) {
    if (it.child.exitCode !== null) throw new Error(`Pharo ended: ${it.said}`)
    await new Promise(resolve => setTimeout(resolve, 50))
  }
  const base = `http://localhost:${it.said.match(/listening (\d+)/)[1]}`
  // A small one first, so that what the image loads for its first request is no growth.
  await (await fetch(`${base}/`, { method: 'HEAD' })).arrayBuffer()
  const before = idle = memoryOf(it)
  for (const [index, name] of ['first', 'second'].entries()) {
    const began = Date.now()
    const askedBefore = asked
    const most = await watch(it, async () => {
      let sum = 0
      let size = 0
      for await (const part of (await fetch(`${base}/large`)).body) { sum = crc32(part, sum); size += part.length }
      if (sum !== checksum || size !== SIZE) problems.push(`${kind}, ${name}: ${size} bytes, and not the right ones`)
    })
    report(`proxy with store ${kind === 'memory' ? 'in memory' : 'on disk'}, ${name} time`, (Date.now() - began) / 1000, before, most, expected[index], askedBefore)
  }
  it.child.kill('SIGKILL')
  await it.exit
}

await proxy('shared', [1, 0])
await proxy('memory', [1, 1])

const began = Date.now()
const askedBefore = asked
const client = start(`HTTPCacheLargeBody read: '${url}/large' folder: '${path.join(work, 'client')}' megabytes: ${3 * megabytes}`)
const most = await watch(client, () => client.exit)
report('client, twice', (Date.now() - began) / 1000, idle, most, 1, askedBefore)
for (const source of ['server', 'store']) {
  const line = `read ${SIZE} bytes with checksum ${checksum}, from the ${source}\n`
  if (!client.said.includes(line)) problems.push(`the client did not say "${line.trim()}" but: ${client.said}`)
}

origin.close()
problems.forEach(each => console.log(`FAILED ${each}`))
fs.rmSync(path.join(work, 'proxy'), { recursive: true, force: true })
fs.rmSync(path.join(work, 'client'), { recursive: true, force: true })
process.exit(problems.length === 0 ? 0 : 1)
