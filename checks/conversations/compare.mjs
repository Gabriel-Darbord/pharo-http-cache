// Compares what two caches did in the same conversations, and judges the first one.
//
//   node compare.mjs conversations.ndjson ours.ndjson peer.ndjson
//
// It fails when our cache gave a wrong answer, and when the caches differ for a reason
// that differences.mjs does not name. With KEEP=file it writes the shortest conversation of
// each reason to that file, up to the request where the caches differ: kept.ndjson is made so.
import { readFileSync, writeFileSync } from 'node:fs'
import { faultOf } from './referee.mjs'
import { nameOf } from './differences.mjs'

const [conversations, ours, peer] = process.argv.slice(2, 5).map(name =>
  readFileSync(name, 'utf8').trim().split('\n').map(line => JSON.parse(line)))

const validators = ['if-none-match', 'if-modified-since']

// use, use and ask behind it, ask, fetch or refuse.
export const decisionOf = (step, { status, sent }) => {
  const asked = sent.filter(each => !each.behind)
  if (asked.length === 0) return status === 504 ? 'refuse' : sent.length > 0 ? 'use+ask' : 'use'
  const own = step.request.map(([name]) => name.toLowerCase())
  return validators.some(name => name in asked[0].headers && !own.includes(name)) ? 'ask' : 'fetch'
}

const wrong = []
const unexplained = []
const counts = new Map()
let steps = 0
let reads = 0
let used = 0
let same = 0

conversations.forEach((conversation, index) => {
  const [mine, theirs] = [ours[index].results, peer[index].results]
  if (ours[index].id !== conversation.id || peer[index].id !== conversation.id) throw new Error('The files do not belong together')
  conversation.steps.forEach((step, at) => {
    steps++
    const fault = faultOf(conversation, at, mine)
    if (fault) wrong.push(`${conversation.id} step ${at}: ${fault}`)
    if (step.method !== 'GET') return
    reads++
    const decisions = [decisionOf(step, mine[at]), decisionOf(step, theirs[at])]
    if (decisions[0].startsWith('use')) used++
    if (decisions[0] === decisions[1]) { same++; return }
    const name = nameOf({ conversation, at, mine, theirs, decisions })
    if (name === null) unexplained.push({ index, id: conversation.id, at, decisions, held: [mine[at].held, theirs[at].held] })
    const count = counts.get(name) ?? { total: 0, shortest: [index, at] }
    count.total++
    if (at < count.shortest[1]) count.shortest = [index, at]
    counts.set(name, count)
  })
})

console.log(`${conversations.length} conversations, ${steps} requests, ${reads} of them GET`)
console.log(`${used} answers given from the store, ${wrong.length} of them or of the others wrong`)
console.log(`${same} times the same decision as the other cache, ${reads - same} times another one:`)
for (const [name, { total }] of [...counts].sort((a, b) => b[1].total - a[1].total)) {
  console.log(`${String(total).padStart(7)}  ${name ?? 'NOT EXPLAINED'}`)
}
wrong.slice(0, 20).forEach(each => console.log(`wrong: ${each}`))
unexplained.slice(0, 20).forEach(each => console.log(`not explained: ${JSON.stringify(each)}`))
if (process.env.KEEP) {
  writeFileSync(process.env.KEEP, [...counts].map(([name, { shortest: [index, at] }]) =>
    JSON.stringify({ ...conversations[index], id: `kept: ${name}`, steps: conversations[index].steps.slice(0, at + 1) }) + '\n').sort().join(''))
}
process.exitCode = wrong.length + unexplained.length === 0 ? 0 : 1
