// Says if a cache gave a wrong answer. It knows what the server would have said at each
// time, and which answers of the server a cache may still give (RFC 9111). It does not
// know how the cache decides, and does not mind an answer that is asked for without need.
import { directivesOf, linesOf, isNumber, seconds, speaksOfAll, lifetimeOf, ageOf, forbidsStale } from './rules.mjs'
import { answerOf } from './server.mjs'

const fieldOf = (step, name) => linesOf(step.request, name)[0]
// An answer to POST that says that it is the content of its own address (RFC 9110 section 9.3.3).
const isAnswerForGet = step => step.method === 'POST' && step.answer.status === 200 && linesOf(step.answer.headers, 'content-location')[0] === step.path
// Was the last thing that the server said at this step a 304?
export const isRenewal = (step, { sent }) => isRead(step) && sent.length > 0 && answerOf(step, name => sent.at(-1).headers[name.toLowerCase()]).status === 304
const isRead = step => step.method === 'GET' || step.method === 'HEAD'

// What is wrong with one result, or null.
export const faultOf = (conversation, index, results) => {
  const { kind, steps } = conversation
  const step = steps[index]
  const result = results[index]
  const asked = result.sent.filter(each => !each.behind)
  const request = directivesOf(step.request)

  if (!isRead(step)) {
    if (asked.length !== 1) return `${step.method} was not sent once`
    return step.fails === (result.status === 0) ? null : 'the failure of the server is hidden'
  }
  if (asked.length === 0 && result.status === 504) {
    return request.has('only-if-cached') ? null : 'refused without need'
  }
  if (asked.length > 0 && result.status === 0) return step.fails ? null : 'an answer of the server was lost'

  const source = Number(result.headers['x-answer'])
  if (!Number.isInteger(source) || source > index) return 'an answer from nowhere'

  // From the server, now: it is the right one if it is the one of this request and this time.
  if (source === index) {
    if (asked.length === 0) return 'the answer of now, without asking'
    return contentFault(step, step, result)
  }

  // From the store. The answer that it came with, or the 304 that renewed it, is that of the step source.
  const origin = steps[source]
  const past = results[source]
  if (origin.path !== step.path) return 'the answer of another address'
  if (past.sent.length === 0 || origin.fails) return 'an answer that was never given'
  if (!isRead(origin) && !isAnswerForGet(origin)) return 'an answer to another method'
  if (step.now < origin.now) return 'an answer from the future'
  const given = storedAnswer(conversation, source, results)
  const directives = directivesOf(given.headers)

  // Section 3: may it be kept at all?
  if (directives.has('no-store') && !directives.has('must-understand')) return 'no-store was kept'
  if (directivesOf(origin.request).has('no-store')) return 'the answer to a no-store request was kept'
  if (kind === 'shared') {
    if (speaksOfAll(directives, 'private')) return 'a private answer left a shared cache'
    if (fieldOf(origin, 'authorization') !== undefined && !['public', 's-maxage', 'must-revalidate'].some(name => directives.has(name))) {
      return 'an answer to a request with Authorization left a shared cache'
    }
  }
  for (const name of ['no-cache', ...(kind === 'shared' ? ['private'] : [])]) {
    if (directives.has(name) && !speaksOfAll(directives, name) && 'x-secret' in result.headers) return `a field that ${name} names was kept`
  }

  // Section 4.1: is it for this request?
  for (const name of linesOf(given.headers, 'vary').join(',').split(',').map(each => each.trim().toLowerCase()).filter(Boolean)) {
    if (name === '*') return 'an answer with Vary: * was used'
    if (fieldOf(origin, name) !== fieldOf(step, name)) return `the answer for another ${name}`
  }

  // Section 4.4: has something changed it since?
  for (let i = source + 1; i < index; i++) {
    const between = steps[i]
    if (isRead(between) || between.method === 'OPTIONS' || between.fails || between.answer.status >= 400) continue
    const named = [between.path, ...linesOf(between.answer.headers, 'location'), ...linesOf(between.answer.headers, 'content-location')]
    if (named.includes(step.path)) return `it was kept after ${between.method}`
  }

  // Section 4.2: is it fresh, or allowed to be stale?
  const age = ageOf(given, step.now)
  const staleness = age - lifetimeOf(given, kind).seconds
  const failed = asked.length > 0
  const limit = name => isNumber(request.get(name)) ? seconds(request.get(name)) : null
  if (failed && !step.fails && step.answer.status < 500) return 'the answer of the server was not given'
  if (speaksOfAll(directives, 'no-cache')) return 'no-cache was used without asking'
  const errorAllowance = failed && limit('stale-if-error') !== null ? limit('stale-if-error') : -Infinity
  if (!(staleness <= errorAllowance)) {
    const pragma = !linesOf(step.request, 'cache-control').length && fieldOf(step, 'pragma') === 'no-cache'
    if (request.has('no-cache') || request.has('no-store') || pragma) return 'the client asked for a new answer'
    if (limit('max-age') !== null && age > limit('max-age')) return 'older than the client allows'
    if (limit('min-fresh') !== null && -staleness < limit('min-fresh')) return 'not fresh for as long as the client asks'
  }
  if (staleness >= 0) {
    const forbidden = forbidsStale(directives, kind)
    if (forbidden) return `stale, and ${forbidden} forbids it`
    const allowance = name => isNumber(directives.get(name)) ? seconds(directives.get(name)) : -1
    const allowed = [
      failed ? Math.max(allowance('stale-if-error'), errorAllowance) : -1,
      result.sent.some(each => each.behind) && !request.has('max-age') ? allowance('stale-while-revalidate') : -1,
      request.has('max-stale') ? (request.get('max-stale') === null ? Infinity : limit('max-stale') ?? -1) : -1
    ]
    if (staleness > Math.max(...allowed)) return `stale by ${staleness}`
  }
  if (result.headers.age !== undefined && Math.min(Number(result.headers.age), 2 ** 31) !== Math.min(age, 2 ** 31)) return `Age says ${result.headers.age}, it is ${age}`
  return contentFault(origin, step, result)
}

// The answer that a cache holds whose newest fields are those of this step.
export const storedAnswer = (conversation, index, results) => ({
  status: conversation.steps[index].answer.status,
  headers: isRenewal(conversation.steps[index], results[index]) ? mergedHeaders(conversation, index, results) : conversation.steps[index].answer.headers,
  arrived: conversation.steps[index].now
})

// The fields after a 304: those that it brings, and the others as they were (section 3.2).
const mergedHeaders = ({ steps }, index, results) => {
  const renewal = steps[index].renewal
  const names = new Set(renewal.map(([name]) => name.toLowerCase()))
  const mergedWith = before => {
    const old = isRenewal(steps[before], results[before]) ? mergedHeaders({ steps }, before, results) : steps[before].answer.headers
    return [...renewal, ...old.filter(([name]) => !names.has(name.toLowerCase()) && !['age', 'date'].includes(name.toLowerCase()))]
  }
  const { held, headers, sent } = results[index]
  if (sent.at(-1).behind && held !== null) return mergedWith(Number(held))
  const possible = previousSources(steps, index, results).map(mergedWith)
  // Two stored answers can have the same content. What was given says which one was renewed.
  const isGiven = merged => ['cache-control', 'expires', 'last-modified'].every(name => linesOf(merged, name).join() === linesOf(Object.entries(headers), name).join())
  return possible.find(isGiven) ?? possible[0] ?? renewal
}
// The earlier steps that brought the same content, the last one first.
const previousSources = (steps, index, results) => steps.keys().filter(i => {
  const step = steps[i]
  return i < index && step.path === steps[index].path && isRead(step) && !step.fails && step.answer.status === 200 && !directivesOf(step.request).has('no-store') &&
    step.answer.body === steps[index].answer.body && results[i].sent.length > 0
}).toArray().reverse()

// Is the content the one that the server had for the request of origin at its time?
const contentFault = (origin, step, result) => {
  const right = origin.answer.body
  if (result.status === 304) return linesOf(step.request, 'if-none-match').length ? null : '304 to a request without a condition'
  if (step.method === 'HEAD' || result.status === 204) return result.body === '' ? null : 'a body where none is'
  if (result.status === 416) return null
  if (result.status === 206) {
    const [, first, last, total] = /^bytes (\d+)-(\d+)\/(\d+)$/.exec(result.headers['content-range'] ?? '') ?? []
    if (Number(total) !== right.length) return 'a part of another content'
    return result.body === right.slice(Number(first), Number(last) + 1) ? null : 'another part than it says'
  }
  if (result.status !== origin.answer.status) return `status ${result.status} in place of ${origin.answer.status}`
  return result.body === right ? null : `wrong content: "${result.body}" in place of "${right}"`
}
