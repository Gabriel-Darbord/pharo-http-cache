// The server of a conversation: what it answers at one step to the request that reached it.
// HTTPCacheConversationServer in Pharo does the same.
import { readDate } from './dates.mjs'

const opaque = tag => tag.trim().replace(/^W\//, '')

export const answerOf = (step, header) => {
  const { status, headers, body } = step.answer
  const isRead = step.method === 'GET' || step.method === 'HEAD'
  if (isRead && status === 200) {
    const names = header('If-None-Match')
    const since = header('If-Modified-Since')
    const isUnchanged = names !== undefined
      ? names === '*' || (step.etag !== null && names.split(',').some(name => opaque(name) === opaque(step.etag)))
      : since !== undefined && step.modified !== null && readDate(since) !== null && step.modified <= readDate(since)
    if (isUnchanged) return { status: 304, headers: step.renewal, body: '' }
    const range = step.method === 'GET' && header('If-Range') === undefined ? /^bytes=(\d*)-(\d*)$/.exec(header('Range') ?? '') : null
    if (range) {
      const first = range[1] === '' ? Math.max(0, body.length - Number(range[2])) : Number(range[1])
      const last = range[1] === '' || range[2] === '' ? body.length - 1 : Math.min(Number(range[2]), body.length - 1)
      if (first >= body.length) return { status: 416, headers: [...headers, ['Content-Range', `bytes */${body.length}`]], body: '' }
      return { status: 206, headers: [...headers, ['Content-Range', `bytes ${first}-${last}/${body.length}`]], body: body.slice(first, last + 1) }
    }
  }
  return { status, headers, body: step.method === 'HEAD' ? '' : body }
}
