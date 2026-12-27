// Writes random conversations between a client and a server, one JSON object a line.
//
//   node generate.mjs SEED COUNT > conversations.ndjson
//
// Each step has a time, a request, and what the server would answer at that time:
// in full, and with 304 when the request carries the right validator. The same seed
// gives the same conversations.
import { httpDate } from './dates.mjs'

const [seed = '1', count = '1000'] = process.argv.slice(2)

// mulberry32, public domain, by Tommy Ettinger.
const randomFrom = start => {
  let state = start >>> 0
  return () => {
    state = (state + 0x6D2B79F5) >>> 0
    let t = state
    t = Math.imul(t ^ (t >>> 15), t | 1)
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61)
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}

const EPOCH = 1700000000
const LIFETIMES = [0, 1, 5, 10, 60, 100, 600]
const ADVANCES = [0, 1, 4, 5, 6, 9, 10, 11, 30, 59, 60, 61, 100, 300, 600, 4000]

const conversation = id => {
  const random = randomFrom(Number(seed) * 1000003 + id)
  const chance = share => random() < share
  const pick = list => list[Math.floor(random() * list.length)]
  // Most conversations hold only a few strange things, so that a difference has one cause.
  const odd = chance(0.4)
  const rare = share => odd && chance(share)

  const cacheControl = personal => {
    if (chance(0.12)) return []
    const list = []
    if (chance(0.8)) list.push(`max-age=${pick(LIFETIMES)}`)
    if (chance(0.12) && !personal) list.push(`s-maxage=${pick(LIFETIMES)}`)
    if (chance(0.08)) list.push('no-cache')
    if (chance(0.04)) list.push('no-store')
    if (chance(0.12)) list.push('must-revalidate')
    if (chance(0.06)) list.push('proxy-revalidate')
    if (chance(0.1)) list.push('immutable')
    if (chance(0.15)) list.push(`stale-while-revalidate=${pick(LIFETIMES)}`)
    if (chance(0.15)) list.push(`stale-if-error=${pick(LIFETIMES)}`)
    if (personal || chance(0.08)) list.push('private')
    else if (chance(0.15)) list.push('public')
    if (rare(0.1)) list.push('no-cache="x-secret"')
    if (rare(0.1)) list.push('private="x-secret"')
    if (rare(0.05)) list.push('must-understand')
    if (rare(0.3)) {
      list.push(pick(['max-age=x', 'max-age="60"', 'max-age=-1', 'max-age', 'max-age=1.5', 'max-age = 60',
        'max-age=99999999999999999999', 'max-age=5', 'MAX-AGE=60', 'No-Cache', 'NO-STORE', '', 'unknown=1', 'unknown="a, no-store"', 'x="']))
    }
    for (let i = list.length - 1; i > 0; i--) {
      const j = Math.floor(random() * (i + 1));
      [list[i], list[j]] = [list[j], list[i]]
    }
    if (rare(0.1) && list.length > 1) return [list[0], list.slice(1).join(',')]
    return list.length ? [list.join(', ')] : []
  }

  const profile = () => {
    const personal = chance(0.08)
    return {
      personal,
      cacheControl: cacheControl(personal),
      expires: chance(0.15) ? pick(['0', 'garbage', -10, 0, 10, 60, 600, 'twice']) : null,
      validator: pick(['etag', 'etag', 'weak', 'modified', 'both', 'both', 'none']),
      vary: chance(0.25) ? pick(['Accept-Language', 'accept-language', 'Accept-Language, X-Kind', 'X-Kind', rare(0.5) ? '*' : 'X-Kind']) : null,
      status: chance(0.85) ? 200 : pick([203, 204, 301, 302, 307, 308, 400, 403, 404, 410, 500, 503]),
      cookie: rare(0.1),
      age: chance(0.1) ? pick(['0', '5', '50', '700', ...(odd ? ['x', '-5', '5, 100', '99999999999999999999'] : [])]) : null,
      date: rare(0.25) ? pick(['none', 'garbage', -10, -100, 5, 500]) : 0,
      location: null
    }
  }

  const paths = ['/a', '/b', '/a?q=1'].slice(0, pick([1, 1, 2, 3]))
  const resources = new Map(paths.map(path => [path, { version: 1, changed: EPOCH - pick([0, 10, 100, 1000, 100000]), profile: profile() }]))
  const languages = ['en', 'fr']
  let now = EPOCH
  const steps = []
  const length = 3 + Math.floor(random() * 8)

  for (let index = 0; index < length; index++) {
    now += pick(ADVANCES)
    if (rare(0.02)) now -= 50
    for (const resource of resources.values()) {
      if (chance(0.2) && now > resource.changed) { resource.version++; resource.changed = now }
      if (chance(0.12)) {
        // The server tells contents apart by their validators, so what changes the content changes them.
        const before = resource.profile
        const after = profile()
        const isOther = ['vary', 'personal', 'status'].some(name => before[name] !== after[name])
        if (!isOther || now > resource.changed) resource.profile = after
        if (isOther && now > resource.changed) { resource.version++; resource.changed = now }
      }
    }
    const path = pick(paths)
    const resource = resources.get(path)
    const p = resource.profile

    let method = 'GET'
    if (chance(0.06)) method = pick(['POST', 'PUT', 'DELETE', 'PATCH', 'POST', ...(odd ? ['FOO', 'OPTIONS'] : [])])
    else if (rare(0.06)) method = 'HEAD'
    const request = []
    if (chance(0.5)) request.push(['Accept-Language', pick(languages)])
    if (chance(0.3)) request.push(['X-Kind', pick(['1', '2'])])
    if (chance(0.12)) request.push(['Authorization', pick(['Basic YTph', 'Basic Yjpi'])])
    if (chance(0.15)) {
      request.push(['Cache-Control', pick(['no-cache', 'no-store', 'only-if-cached', 'max-age=0', 'max-age=5', 'max-age=60', 'min-fresh=5', 'min-fresh=60',
        'max-stale', 'max-stale=5', 'max-stale=60', 'max-age=60, max-stale=60', 'stale-if-error=60', ...(odd ? ['max-age=x', 'min-fresh=x', 'NO-CACHE'] : [])])])
    } else if (rare(0.05)) request.push(['Pragma', 'no-cache'])

    const header = name => request.find(([each]) => each.toLowerCase() === name.toLowerCase())?.[1] ?? ''
    // What the content depends on: what Vary names, and the user when it is personal.
    const variant = (p.vary && p.vary !== '*' ? p.vary.split(',').map(name => header(name.trim())) : [])
      .concat(p.personal ? [header('Authorization')] : []).join('|')
    const body = `${path} version ${resource.version} for <${variant}>`
    const mark = `${path}-${resource.version}-${variant}`.replace(/[^a-z0-9]/gi, c => c.charCodeAt(0).toString(16))
    const isRead = method === 'GET' || method === 'HEAD'
    const status = isRead ? p.status : pick([200, 201, 204, 303, 400, 500])

    const etag = p.validator === 'etag' || p.validator === 'both' ? `"${mark}"` : p.validator === 'weak' ? `W/"${mark}"` : null
    const modified = p.validator === 'modified' || p.validator === 'both' ? resource.changed : null
    if (isRead && rare(0.05)) request.push(['If-None-Match', pick([etag ?? '"other"', '"other"', '*'])])
    else if (method === 'GET' && rare(0.05)) request.push(['Range', pick(['bytes=0-3', 'bytes=2-', 'bytes=-4', 'bytes=0-1,4-5', 'bytes=500-'])])

    const headers = [['X-Answer', `${index}`]]
    if (p.date === 0) headers.push(['Date', httpDate(now)])
    else if (p.date === 'garbage') headers.push(['Date', 'yesterday'])
    else if (p.date !== 'none') headers.push(['Date', httpDate(now + p.date)])
    for (const line of p.cacheControl) headers.push(['Cache-Control', line])
    // For a request with Authorization a server need not say that the answer is personal.
    if (p.personal && !header('Authorization') && !p.cacheControl.join().includes('private')) headers.push(['Cache-Control', 'private'])
    if (p.expires === 'twice') headers.push(['Expires', httpDate(now + 60)], ['Expires', httpDate(now + 600)])
    else if (typeof p.expires === 'number') headers.push(['Expires', httpDate(now + p.expires)])
    else if (p.expires) headers.push(['Expires', p.expires])
    if (p.vary) headers.push(['Vary', p.vary])
    if (p.age) headers.push(['Age', p.age])
    if (p.cookie) headers.push(['Set-Cookie', `seen=${index}`])
    // The fields that a 304 can leave out: the stored ones stay.
    const renewal = headers.filter(([name]) => ['X-Answer', 'Date', 'Age'].includes(name) || !chance(0.15))
    if (etag) { headers.push(['ETag', etag]); renewal.push(['ETag', etag]) }
    if (modified !== null) { headers.push(['Last-Modified', httpDate(modified)]); if (chance(0.8)) renewal.push(['Last-Modified', httpDate(modified)]) }
    if (JSON.stringify(p.cacheControl).includes('x-secret')) headers.push(['X-Secret', `${index}`])
    if (!isRead && chance(0.3)) headers.push([pick(['Location', 'Content-Location']), pick(paths)])

    steps.push({
      now, method, path, request, fails: chance(0.05), etag, modified,
      answer: { status, headers, body: status === 204 ? '' : body }, renewal
    })
  }
  return { id: `${seed}-${id}`, kind: pick(['private', 'shared']), steps }
}

let lines = []
for (let id = 0; id < Number(count); id++) {
  lines.push(JSON.stringify(conversation(id)))
  if (lines.length === 1000) { process.stdout.write(lines.join('\n') + '\n'); lines = [] }
}
if (lines.length) process.stdout.write(lines.join('\n') + '\n')
