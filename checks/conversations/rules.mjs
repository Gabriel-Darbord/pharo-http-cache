// The rules of RFC 9111, written again for the judges of a conversation. This file shares
// nothing with the cache in Pharo, nor with undici, and looks at messages only.
import { readDate } from './dates.mjs'

export const linesOf = (pairs, name) => pairs.filter(([each]) => each.toLowerCase() === name).map(([, value]) => value)

// A map from the name of a directive to its value, null without one. The first one counts.
// White space beside the = is an error: the value is then empty. So is a quote that nothing
// ends, or that ends inside of a member: such a quote hides nothing that comes after it.
export const directivesOf = pairs => {
  const directives = new Map()
  for (const line of linesOf(pairs, 'cache-control')) {
    for (const [member] of line.matchAll(/(?:"(?:[^"\\]|\\.)*"(?=\s*(?:,|$))|[^,])+/g)) {
      const [, name, rest] = /^\s*([^=]*)(.*?)\s*$/s.exec(member)
      const key = name.trim().toLowerCase()
      if (key === '') continue
      const quoted = /^="((?:[^"\\]|\\.)*)"$/.exec(rest)
      const token = /^=([^\s"][^"]*|)$/.exec(rest)
      const value = rest === '' ? null : name !== name.trimEnd() ? '' : quoted?.[1] ?? token?.[1] ?? ''
      if (!directives.has(key)) directives.set(key, value)
    }
  }
  return directives
}

export const isNumber = value => value !== null && value !== undefined && /^\d+$/.test(value)
export const seconds = value => Math.min(Number(value), 2 ** 31)

// Without a name of a field behind it, no-cache and private speak of the whole answer.
export const speaksOfAll = (directives, name) => directives.has(name) && (directives.get(name) === null || !/[a-z]/i.test(directives.get(name)))

// How long an answer is fresh, and whether its server said so. Section 4.2.1.
export const lifetimeOf = (answer, kind) => {
  const { headers, status, arrived } = answer
  const directives = directivesOf(headers)
  for (const name of kind === 'shared' ? ['s-maxage', 'max-age'] : ['max-age']) {
    if (directives.has(name)) return { seconds: isNumber(directives.get(name)) ? seconds(directives.get(name)) : 0, isExplicit: true }
  }
  const date = readDate(linesOf(headers, 'date')[0]) ?? arrived
  const expires = linesOf(headers, 'expires')
  if (expires.length > 0) {
    const expiry = expires.length === 1 ? readDate(expires[0]) : null
    return { seconds: expiry === null ? 0 : Math.max(0, expiry - date), isExplicit: true }
  }
  const modified = readDate(linesOf(headers, 'last-modified')[0])
  if (modified === null) return { seconds: 0, isExplicit: false }
  const mayGuess = [200, 203, 204, 206, 300, 301, 308, 404, 405, 410, 414, 501].includes(status) || directives.has('public')
  return { seconds: mayGuess ? Math.min(86400, Math.floor(Math.max(0, date - modified) / 10)) : 0, isExplicit: false }
}

// Section 4.2.3. No time passes between a request and its answer in a conversation.
export const ageOf = ({ headers, arrived }, now) => {
  const date = readDate(linesOf(headers, 'date')[0]) ?? arrived
  const age = (linesOf(headers, 'age')[0] ?? '').split(',')[0].trim()
  return Math.max(0, arrived - date, isNumber(age) ? seconds(age) : 0) + now - arrived
}

// Why a stale answer may never be given, or null. Section 4.2.4.
export const forbidsStale = (directives, kind) =>
  ['must-revalidate', ...(kind === 'shared' ? ['proxy-revalidate', 's-maxage'] : [])].find(name => directives.has(name)) ?? null
