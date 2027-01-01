const { deepStrictEqual } = require('node:assert/strict')
const { inbox } = require('./inbox.cjs')
const rows = [
  {id:1,time:"5"}, {id:2,time:"90",archived:true},
  {id:3,time:"12"}, {id:4,time:"12"}, {id:5,time:"8"}
]
const original = JSON.stringify(rows)
deepStrictEqual(inbox(rows, 2).map(m=>m.id), [3,4])
deepStrictEqual(inbox(rows, 9).map(m=>m.id), [3,4,5,1])
deepStrictEqual(inbox(rows, 0), [])
deepStrictEqual(JSON.stringify(rows), original)
console.log('받은 편지함 검사 4개 통과')
