// Runs the tests of https://github.com/http-tests/cache-tests through a cache.
//
//   node run.mjs FOLDER BASE KIND OUTPUT [TEST...]
//
// FOLDER is a checkout of cache-tests, BASE the address of the cache, such as
// http://localhost:18402. KIND is `private` or `shared`: the suite runs the
// tests marked `browser_only` in a browser alone, and here they run for a
// private cache too. OUTPUT is the file for the results, in the format of the
// results that cache-tests publishes. With the names of tests, only these run,
// and what they sent and got is printed.
import fs from 'node:fs'
import path from 'node:path'
import { pathToFileURL } from 'node:url'

const [folder, base, kind, output, ...names] = process.argv.slice(2)
const load = file => import(pathToFileURL(path.resolve(folder, file)))
const { default: suites } = await load('tests/index.mjs')
const { runTests, getResults, getTraces } = await load('test-engine/client/runner.mjs')
const { fetch } = await load('node_modules/undici/index.js')
const { serializeResults } = await load('test-engine/lib/results.mjs')

const wanted = suites.map(suite => ({
  ...suite,
  tests: suite.tests
    .filter(test => names.length === 0 || names.includes(test.id))
    .filter(test => kind === 'shared' || !test.browser_skip)
    .map(test => ({ ...test, browser_only: kind === 'shared' && test.browser_only, dump: names.length > 0 }))
}))
// The tests of interim answers give an agent of the installed undici to fetch. The fetch of Node
// is an undici of another version, which can wait forever with that agent.
globalThis.fetch = fetch
await runTests(wanted, false, base)
fs.writeFileSync(output, serializeResults(getResults(), getTraces()))
if (names.length > 0) for (const name of names) console.log(name, JSON.stringify(getResults()[name]))
// Connections that the client keeps open must not keep this process.
process.exit(0)
