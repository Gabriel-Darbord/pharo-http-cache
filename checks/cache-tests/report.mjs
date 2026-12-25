// Reads the results of run.mjs, and compares them with those that cache-tests publishes.
//
//   node report.mjs FOLDER KIND RESULTS
//
// FOLDER is the checkout of cache-tests, KIND is `private`, `shared` or `off`. It fails when
// a required test does not pass and has no reason below, and when a reason is not needed.
// With `off` the proxy keeps nothing: then an optimal test that passes would say that the
// suite cannot tell a cache from none, and that is a failure.
import fs from 'node:fs'
import path from 'node:path'
import { pathToFileURL } from 'node:url'

const [folder, kind, file] = process.argv.slice(2)
const load = name => import(pathToFileURL(path.resolve(folder, name)))
const { default: suites } = await load('tests/index.mjs')
const { default: published } = await load('results/index.mjs')
const { determineTestResult, parseResults, resultTypes } = await load('test-engine/lib/results.mjs')

const targeted = 'CDN-Cache-Control (RFC 9213) is for the caches of a content network, which this cache does not claim to be'
const reasons = {
  private: {
    'cc-resp-immutable-stale': 'the test wants the "max-age=0" that a browser sends when its user reloads a page'
  },
  shared: {},
  off: {}
}[kind]
for (const name of ['private', 'no-store-cc-fresh', 'no-cache', 'max-age-long-cc-max-age', 'max-age-0-expires', 'fresh-cc-nostore',
  'max-age-age', 'max-age-0', 'cc-invalid-sh-type-unknown', 'cc-invalid-sh-type-wrong']) {
  reasons[`cdn-${name}`] = targeted
}

const tests = suites.flatMap(suite => suite.tests)
// Those that this kind of cache does not run: see run.mjs.
const isForUs = test => kind === 'private' ? !test.browser_skip : !test.browser_only
const resultsIn = name => parseResults(JSON.parse(fs.readFileSync(name, 'utf8'))).results
const outcomes = name => {
  const results = resultsIn(name)
  return new Map(tests.map(test => [test.id, Object.keys(resultTypes).find(each => resultTypes[each] === determineTestResult(suites, test.id, results))]))
}
const ofKind = wanted => tests.filter(test => (test.kind ?? 'required') === wanted)
const passes = (outcome, wanted) => ofKind(wanted).filter(test => outcome.get(test.id) === 'pass').length

const ours = outcomes(file)
const said = resultsIn(file)
// What the suite says of a test that does not pass. A test can also fail for one that it depends on.
const why = name => `${ours.get(name)}: ${Array.isArray(said[name]) ? said[name][1] : 'see the tests that it depends on'}`
const count = wanted => `${passes(ours, wanted)} of ${ofKind(wanted).filter(isForUs).length}`
console.log(`${tests.length} tests: ${ofKind('required').length} required, ${ofKind('optimal').length} optimal, ${ofKind('check').length} that only look`)
console.log(`${kind}: required ${count('required')}, optimal ${count('optimal')} of those for this kind of cache`)
if (kind === 'off') process.exit(passes(ours, 'optimal') === 0 ? 0 : 1)

const failed = ofKind('required').filter(isForUs).filter(test => ours.get(test.id) !== 'pass').map(test => test.id)
for (const name of failed) console.log(`${name in reasons ? 'excepted' : 'FAILED'}: ${name} (${reasons[name] ?? why(name)})`)
const useless = Object.keys(reasons).filter(name => !failed.includes(name))
for (const name of useless) console.log(`PASSED, so its reason must go: ${name}`)
for (const test of ofKind('optimal').filter(isForUs)) if (ours.get(test.id) !== 'pass') console.log(`not optimal: ${test.id} (${why(test.id)})`)

const rows = [...published.map(({ name, file: published }) => [name, outcomes(path.join(folder, 'results', published))]), [`Pharo, ${kind}`, ours]]
  .map(([name, outcome]) => ({ name, optimal: passes(outcome, 'optimal'), required: passes(outcome, 'required') }))
  .sort((a, b) => b.optimal - a.optimal)
console.log('\nPassed, of all the tests; the others are the results that cache-tests publishes:')
for (const { name, optimal, required } of rows) console.log(`${name.padEnd(16)} optimal ${String(optimal).padStart(3)}  required ${String(required).padStart(3)}`)
process.exitCode = failed.some(name => !(name in reasons)) || useless.length > 0 ? 1 : 0
