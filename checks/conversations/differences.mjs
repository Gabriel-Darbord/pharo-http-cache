// Why our cache and that of undici can decide differently. Each reason is a test on the
// messages, so that a difference with another cause stays without a name and is a failure.
// docs/checks.md says for each who is right by the RFC.
import { directivesOf, linesOf, isNumber, seconds, speaksOfAll, lifetimeOf, ageOf } from './rules.mjs'
import { isRenewal, storedAnswer } from './referee.mjs'
import { readDate } from './dates.mjs'
import { answerOf } from './server.mjs'

// Statuses of the conversations whose rules our cache does not claim to know (RFC 9111 section 5.2.2.3).
const UNCLAIMED = [400, 403, 500, 502, 503, 504]
const has = (pairs, name) => linesOf(pairs, name).length > 0

const gotAnother = ({ step, index }, results) => results[index].sent.length > 0 && !isRenewal(step, results[index])
const oneRenewedIt = ({ origin, mine, theirs, index }) => isRenewal(origin, mine[index]) !== isRenewal(origin, theirs[index])

// Both caches judged the same stored answer.
const judgements = {
  'the clock went back': ({ given, step }) => step.now < given.arrived,
  'the client has a condition of its own': ({ step }) => has(step.request, 'if-none-match'),
  'no validator, and the other asks with a time of its own': ({ given, decisions }) =>
    !has(given.headers, 'etag') && !has(given.headers, 'last-modified') && decisions.includes('ask') && decisions.includes('fetch'),
  'age equal to the lifetime': ({ staleness }) => staleness === 0,
  'guessed lifetime': ({ lifetime }) => !lifetime.isExplicit,
  'age equal to max-age of the request': ({ request, age }) => isNumber(request.get('max-age')) && seconds(request.get('max-age')) === age,
  'remaining lifetime equal to min-fresh': ({ request, staleness }) => isNumber(request.get('min-fresh')) && seconds(request.get('min-fresh')) === -staleness,
  'max-stale without a number': ({ request }) => request.has('max-stale') && request.get('max-stale') === null,
  'a directive that comes twice': ({ given, kind }) => ['max-age', ...(kind === 'shared' ? ['s-maxage'] : [])].some(name => timesOf(given.headers, name) > 1),
  'a 304 without Cache-Control': ({ origin, theirs, index }) => {
    if (!isRenewal(origin, theirs[index])) return false
    return !has(answerOf(origin, name => theirs[index].sent.at(-1).headers[name.toLowerCase()]).headers, 'cache-control')
  },
  'max-age of the request that cannot be read': ({ request }) => request.has('max-age') && !isNumber(request.get('max-age')),
  'a quote that never ends': ({ given }) => linesOf(given.headers, 'cache-control').some(line => line.split('"').length % 2 === 0),
  'stale-while-revalidate against a limit of the client': ({ request, decisions }) =>
    decisions[1] === 'use+ask' && ['max-age', 'min-fresh'].some(name => isNumber(request.get(name))),
  'one got the held answer whole, the other as 304': oneRenewedIt
}

// Only our cache holds an answer for this request.
const oursOnly = {
  'an answer that is stale when it comes': ({ ageOnArrival, lifetime }) => ageOnArrival >= lifetime.seconds,
  'an answer to a request with Authorization, in a private cache': ({ origin, kind }) => kind === 'private' && has(origin.request, 'authorization'),
  'a Date that cannot be read': ({ given }) => has(given.headers, 'date') && readDate(linesOf(given.headers, 'date')[0]) === null,
  'an Age that cannot be read': ({ given }) => has(given.headers, 'age') && !isNumber(linesOf(given.headers, 'age')[0]),
  'an answer to POST': ({ origin }) => origin.method === 'POST',
  'must-understand beside no-store': ({ directives }) => directives.has('must-understand') && directives.has('no-store'),
  'an answer that the other has thrown away': ({ staleness, lifetime, directives }) => {
    const windows = ['stale-while-revalidate', 'stale-if-error'].filter(name => isNumber(directives.get(name))).map(name => seconds(directives.get(name)))
    return staleness >= (windows.length > 0 ? Math.max(...windows) : lifetime.seconds)
  },
  'guessed lifetime': judgements['guessed lifetime'],
  'a quote that never ends': judgements['a quote that never ends'],
  'a directive that comes twice': judgements['a directive that comes twice'],
  'Set-Cookie, in a shared cache': ({ given, kind }) => kind === 'shared' && has(given.headers, 'set-cookie'),
  'a 304 after which the other forgets or keeps the old headers': ({ between, theirs }) => between.some(({ step, index }) => isRenewal(step, theirs[index])),
  'one got the held answer whole, the other as 304': oneRenewedIt,
  'an answer to HEAD that renewed ours': ({ origin }) => origin.method === 'HEAD',
  'a newer answer that the other may not keep, in the place of the older one': ({ between, theirs }) => between.slice(1).some(each => gotAnother(each, theirs)),
  'a part of the content': ({ index, mine }) => mine[index].status === 206,
  'the other gave the old answer in the place of an error': ({ index, theirs }) => Number(theirs[index].held) < index && theirs[index].sent.length > 0 && theirs[index].held !== null,
  'the other did not ask then': ({ index, theirs }) => theirs[index].sent.length === 0
}

// Only the other one does.
const peerOnly = {
  'the private answer of another account': ({ origin, step, kind }) => kind === 'private' && linesOf(origin.request, 'authorization')[0] !== linesOf(step.request, 'authorization')[0],
  'immutable without a lifetime': ({ directives, lifetime }) => directives.has('immutable') && !lifetime.isExplicit,
  'must-understand with a status that ours leaves alone': ({ directives, index, theirs }) => directives.has('must-understand') && UNCLAIMED.includes(theirs[index].status),
  'a quote that never ends': judgements['a quote that never ends'],
  'only-if-cached': ({ request }) => request.has('only-if-cached'),
  'an answer 412 or 416': ({ index, theirs }) => [412, 416].includes(theirs[index].status),
  'a request of another method that failed': ({ between }) => between.some(({ step }) => step.fails && !['GET', 'HEAD'].includes(step.method)),
  'a 304 after which a shared cache may not keep the answer': ({ between, mine, kind }) =>
    kind === 'shared' && between.some(({ step, index }) => isRenewal(step, mine[index])),
  'a 304 that names another content': ({ between, mine }) => between.some(({ index }) => mine[index].sent.filter(each => !each.behind).length > 1),
  'a request of another method with no-store, which the other does not watch': ({ between }) =>
    between.some(({ step }) => !['GET', 'HEAD'].includes(step.method) && directivesOf(step.request).has('no-store')),
  'one got the held answer whole, the other as 304': oneRenewedIt,
  'a newer answer that ours may not keep, in the place of the older one': ({ between, mine }) => between.slice(1).some(each => gotAnother(each, mine)),
  'ours did not ask then': ({ index, mine }) => mine[index].sent.length === 0
}

// Each holds an answer, and not the same one.
const both = {
  'the clock went back': ours => ours.step.now < ours.given.arrived,
  'an answer to HEAD that renewed ours': ours => ours.origin.method === 'HEAD',
  'an answer without Vary beside one that has it': (ours, other) => has(ours.given.headers, 'vary') && !has(other.given.headers, 'vary'),
  'an older answer than the newest': (ours, other) =>
    other.index < ours.index && other.theirs[ours.index].sent.length > 0 && !isRenewal(ours.origin, other.theirs[ours.index]),
  'ours gave the old answer in the place of an error': (ours, other) => other.index > ours.index && ours.mine[other.index].held === String(ours.index) && ours.mine[other.index].sent.length > 0,
  'the headers from before a 304': (ours, other) => other.index < ours.index && other.theirs[ours.index].held === String(other.index) && other.theirs[ours.index].sent.length > 0
}

const timesOf = (pairs, name) => linesOf(pairs, 'cache-control').join(',').split(',').filter(each => each.trim().toLowerCase().split(/\s*=/)[0] === name).length

export const nameOf = ({ conversation, at, mine, theirs, decisions }) => {
  const step = conversation.steps[at]
  const [held, other] = [mine[at].held, theirs[at].held]
  const factsOf = (index, results) => {
    const given = storedAnswer(conversation, index, results)
    const lifetime = lifetimeOf(given, conversation.kind)
    const age = ageOf(given, step.now)
    // The requests from the one that brought the answer to the one before this one.
    const between = conversation.steps.map((each, position) => ({ step: each, index: position })).slice(index, at).filter(each => each.step.path === step.path)
    return {
      between, index, mine, theirs, step, given, lifetime, age, decisions, origin: conversation.steps[index],
      ageOnArrival: ageOf(given, given.arrived), staleness: age - lifetime.seconds, kind: conversation.kind,
      directives: directivesOf(given.headers), request: directivesOf(step.request)
    }
  }
  const first = (reasons, facts) => Object.keys(reasons).find(name => reasons[name](facts)) ?? null
  if (held !== null && held === other) return first(judgements, factsOf(Number(held), mine))
  if (held !== null && other === null) return first(oursOnly, factsOf(Number(held), mine))
  if (held === null) return first(peerOnly, factsOf(Number(other), theirs))
  const [ours, others] = [factsOf(Number(held), mine), factsOf(Number(other), theirs)]
  return Object.keys(both).find(name => both[name](ours, others)) ?? (ours.index > others.index ? first(oursOnly, ours) : first(peerOnly, others))
}
