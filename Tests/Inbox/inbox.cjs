const { newestFirst } = require('./order.cjs')
function inbox(messages, limit) {
  return messages.slice(0, limit).sort(newestFirst).filter(m => !m.archived)
}
module.exports = { inbox }
