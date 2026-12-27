// Kills Pharo while it writes into a folder that another image uses too, again and again.
//
//   node kill.mjs KILLS WORK VM IMAGE [ARGUMENT...]
//
// Two images run HTTPCacheStress on one folder below WORK. One of them, by turns, gets
// SIGKILL after a random time and is started again. All the while the size of the folder
// is measured from outside. After the last kill another image reads all that is stored. Then two
// images run until what the killed ones left is removed, and all is read once more. It fails when
// an image met something broken, when the folder was over its limit, and when nothing is stored
// at the end.
//
// With DAMAGE=1 in the environment, some files are also cut or changed after each kill, as
// when the computer itself loses power. An image can then say that a content is lost, but
// must never give what is wrong. While they run they meet a damaged content only by chance, and
// mostly ask for it again without a word. So before all is read for the last time, every content
// that is a file of its own is damaged, and the image that reads has to say that some are lost.
import { spawn } from 'node:child_process'
import fs from 'node:fs'
import path from 'node:path'

const [count, work, vm, image, ...options] = process.argv.slice(2)
const LIMIT = 8 * 1024 * 1024
const BLOCK = 4096
const folder = path.join(work, 'cache')
const sleep = milliseconds => new Promise(resolve => setTimeout(resolve, milliseconds))
const reports = []

const start = (index, message) => {
  const report = path.join(work, `report-${reports.length}.log`)
  reports.push(report)
  fs.writeFileSync(report, '')
  const code = `(HTTPCacheStress on: '${folder}' asFileReference sizeLimit: ${LIMIT} report: '${report}' asFileReference) ${message}`
  const child = spawn(vm, [...options, image, 'eval', code], { stdio: ['ignore', fs.openSync(path.join(work, `pharo-${index}.log`), 'a'), 'inherit'] })
  return { child, report, exit: new Promise(resolve => child.on('exit', (status, signal) => resolve(signal ?? status))) }
}
const said = async ({ report, child }, word) => {
  for (let i = 0; i < 600; i++) {
    if (fs.readFileSync(report, 'utf8').includes(word)) return
    if (child.exitCode !== null) throw new Error(`Pharo ended with ${child.exitCode}`)
    await sleep(20)
  }
  throw new Error(`Pharo did not say ${word}`)
}

// The blocks of all files. One that is renamed while I look can be seen twice, so each counts once.
const measure = () => {
  const sizes = new Map()
  const walk = directory => {
    let names = []
    try { names = fs.readdirSync(directory, { withFileTypes: true }) } catch { return }
    for (const each of names) {
      const name = path.join(directory, each.name)
      if (each.isDirectory()) { walk(name); continue }
      try {
        const { ino, size } = fs.statSync(name)
        sizes.set(ino, Math.ceil(size / BLOCK) * BLOCK)
      } catch { /* it has gone */ }
    }
  }
  walk(folder)
  return [...sizes.values()].reduce((a, b) => a + b, 0)
}

// Cut the end of stored files, or change one byte of them. Each becomes another file, so that who
// reads it at this moment reads what was written.
let damaged = 0
const damage = (kind, chance) => {
  for (const each of fs.readdirSync(folder, { recursive: true })) {
    const name = path.join(folder, each)
    if (!kind.test(name) || Math.random() >= chance) continue
    try {
      let bytes = fs.readFileSync(name)
      const place = Math.floor(Math.random() * bytes.length)
      if (Math.random() < 0.5) bytes = bytes.subarray(0, place)
      else bytes[place] ^= 1 << Math.floor(Math.random() * 8)
      fs.writeFileSync(path.join(work, 'damaged'), bytes)
      if (!fs.existsSync(name)) continue
      fs.renameSync(path.join(work, 'damaged'), name)
      damaged++
    } catch { /* it has gone */ }
  }
}

// What an image was about to write is in the directory t, under a name that begins with the
// number of its writer. A live one is done in much less than a second.
const seen = new Map()
const left = new Set()
const lookForLeft = () => {
  let names = []
  try { names = fs.readdirSync(path.join(folder, 'private-1', 't')) } catch { return }
  for (const writer of new Set(names.map(each => each.split('.')[0]))) {
    if (!seen.has(writer)) seen.set(writer, Date.now())
    else if (Date.now() - seen.get(writer) > 1000) left.add(writer)
  }
}

let largest = 0
let measured = 0
const timer = setInterval(() => { largest = Math.max(largest, measure()); measured++; lookForLeft() }, 50)

const countsIn = report => {
  const last = fs.readFileSync(report, 'utf8').split('\n').filter(line => line.startsWith('counts')).at(-1) ?? ''
  return [...last.matchAll(/(\w+)=(\d+)/g)].map(([, name, value]) => [name, Number(value)])
}
const audit = async () => {
  const { report, exit } = start(0, 'audit')
  const status = await exit
  return { status, entries: 0, lost: 0, ...Object.fromEntries(countsIn(report)) }
}

const running = [start(0, 'run: 3'), start(1, 'run: 3')]
const killBoth = async () => {
  await Promise.all(running.map(each => said(each, 'counts')))
  for (const each of running) { each.child.kill('SIGKILL'); await each.exit }
}
process.on('exit', () => running.forEach(({ child }) => child.kill('SIGKILL')))
for (let i = 0; i < Number(count); i++) {
  const turn = i % 2
  await said(running[turn], 'started')
  await sleep(100 + Math.random() * 900)
  running[turn].child.kill('SIGKILL')
  if (await running[turn].exit !== 'SIGKILL') throw new Error('Pharo ended before it was killed')
  if (process.env.DAMAGE) damage(/\.[be]$/, 0.1)
  running[turn] = start(turn, 'run: 3')
}
await killBoth()
// Now the folder can be full of what killed images were writing, with no entry left. That is
// removed after five minutes, which are five seconds for the images.
const audits = [await audit()]
running.forEach((_, index) => { running[index] = start(index, 'run: 3') })
await sleep(8000)
await killBoth()
if (process.env.DAMAGE) damage(/\.b$/, 1)
audits.push(await audit())
clearInterval(timer)

const lines = reports.flatMap(report => fs.readFileSync(report, 'utf8').split('\n'))
// A store that is full of what killed images were writing keeps no new answer for a while: this
// is allowed, and counted. Every other failure of the store is not.
const isFull = line => line.includes('failure: There is no room')
const full = reports.filter(report => fs.readFileSync(report, 'utf8').split('\n').some(isFull)).length
const broken = lines.filter(line => line.startsWith('broken') || (line.includes('failure:') && !isFull(line)))
const totals = {}
for (const [name, value] of reports.flatMap(countsIn)) totals[name] = (totals[name] ?? 0) + value
console.log(`${count} images killed, and 4 at the end; ${left.size} files were left half done`)
if (process.env.DAMAGE) console.log(`${damaged} files damaged`)
console.log(`in the images: ${Object.entries(totals).map(each => each.join(' ')).join(', ')}`)
audits.forEach(({ status, entries, lost }, index) => {
  console.log(`${index ? 'at the end' : 'after the last kill'}: ${entries} entries read, ${lost} of them lost, Pharo ended with ${status}`)
})
console.log(`largest size ${largest} of ${LIMIT} bytes, measured ${measured} times`)
console.log(`${full} images did not keep an answer once, because there was no room`)
console.log(`${broken.length} broken`)
broken.slice(0, 20).forEach(line => console.log(line))
const { entries, lost } = audits.at(-1)
const isRead = audits.every(({ status }) => status === 0) && entries > 0
if (!isRead) console.log(fs.readFileSync(path.join(work, 'pharo-0.log'), 'utf8').slice(-4000))
process.exitCode = broken.length === 0 && largest <= LIMIT && isRead && (process.env.DAMAGE ? lost > 0 : !totals.lost) ? 0 : 1
