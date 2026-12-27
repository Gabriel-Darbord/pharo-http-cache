// The times of a conversation are whole seconds since 1970.
export const httpDate = seconds => new Date(seconds * 1000).toUTCString()

// A date as our conversations write it, or null. Only this one form is used.
export const readDate = text => {
  if (typeof text !== 'string') return null
  if (!/^[A-Z][a-z]{2}, \d{2} [A-Z][a-z]{2} \d{4} \d{2}:\d{2}:\d{2} GMT$/.test(text)) return null
  const milliseconds = Date.parse(text)
  return Number.isNaN(milliseconds) ? null : milliseconds / 1000
}
