// Gives the conversations to the cache of undici, and writes what it did.
//
//   node peer.mjs conversations.ndjson peer.ndjson
//
// The network is a function and the clock is Date.now, so nothing leaves the process.
import { createReadStream, createWriteStream } from 'node:fs'
import { createInterface } from 'node:readline'
import { once } from 'node:events'
import { interceptors, cacheStores } from 'undici'
import { answerOf } from './server.mjs'

const [input, output] = process.argv.slice(2)
let now = 0
Date.now = () => now * 1000

const pause = () => new Promise(resolve => setImmediate(resolve))
const asObject = pairs => {
  const object = {}
  for (const [name, value] of pairs) {
    const key = name.toLowerCase()
    object[key] = key in object ? [].concat(object[key], value) : value
  }
  return object
}

const play = async ({ id, kind, steps }) => {
  let step, sent, hasAnswer
  const network = (options, handler) => {
    sent.push({ headers: options.headers ?? {}, behind: hasAnswer })
    const controller = { pause () {}, resume () {}, abort () {}, rawHeaders: [], rawTrailers: [] }
    handler.onRequestStart?.(controller, {})
    if (step.fails) { handler.onResponseError?.(controller, new Error('The server is down')); return true }
    const answer = answerOf(step, name => {
      const value = options.headers?.[name.toLowerCase()]
      return Array.isArray(value) ? value.join(', ') : value
    })
    handler.onResponseStart?.(controller, answer.status, asObject(answer.headers), 'x')
    if (answer.body) handler.onResponseData?.(controller, Buffer.from(answer.body))
    handler.onResponseEnd?.(controller, {})
    return true
  }
  const store = new cacheStores.MemoryCacheStore()
  const dispatch = interceptors.cache({ store, type: kind, methods: ['GET', 'HEAD'] })(network)
  const results = []
  for (step of steps) {
    now = step.now
    sent = []
    hasAnswer = false
    const headers = asObject(step.request)
    // The step whose answer it holds for this request: the judge asks if both caches judged the same one.
    const held = store.get({ origin: 'http://example.org', path: step.path, method: step.method, headers })?.headers['x-answer'] ?? null
    const given = await new Promise(resolve => {
      const got = { status: 0, headers: {}, body: '' }
      dispatch({ origin: 'http://example.org', path: step.path, method: step.method, headers }, {
        onRequestStart () {},
        // What is sent after this is behind an answer that is stale and allowed.
        onResponseStart (controller, status, headers) { hasAnswer = true; got.status = status; got.headers = headers },
        onResponseData (controller, chunk) { got.body += chunk },
        onResponseEnd () { resolve(got) },
        onResponseError () { resolve({ status: 0, headers: {}, body: '' }) }
      })
    })
    await pause()
    await pause()
    results.push({ held, status: given.status, headers: given.headers, body: given.body, sent })
  }
  return { id, results }
}

const out = createWriteStream(output)
for await (const line of createInterface({ input: createReadStream(input) })) {
  if (!out.write(JSON.stringify(await play(JSON.parse(line))) + '\n')) await once(out, 'drain')
}
out.end()
await once(out, 'finish')
