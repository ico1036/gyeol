// Node 24, macOS. Keep downloaded prompts and generated answers outside Git.
import {spawnSync} from 'node:child_process'
import {readFileSync,mkdtempSync,writeFileSync,constants,openSync,closeSync} from 'node:fs'
import {resolve} from 'node:path'
import {createHash} from 'node:crypto'
import {fileURLToPath} from 'node:url'
const root=fileURLToPath(new URL('../',import.meta.url))
const data=readFileSync(resolve(root,'.state/humaneval-js.json'))
if(createHash('sha256').update(data).digest('hex')!=='a015bd13b68a3ad24b0f55f8df22baa85eeebfcff5f5d6be3e41ab46c75ab5f3') throw Error('Dataset changed. Review before use.')
const dir=mkdtempSync('/private/tmp/gyeol-eval-')
console.log(dir)
const model=process.argv[2]??'Qwen3.5-9B-4bit'
const adapter=process.argv[3] ? resolve(process.argv[3]) : null
function judge(src){
 return spawnSync('/usr/bin/sandbox-exec',['-p','(version 1)(allow default)(deny network*)(deny file-write*)(deny process-fork)',process.execPath,'--permission','--no-addons','--max-old-space-size=128','-'],{cwd:dir,env:{},input:src,timeout:4000,killSignal:'SIGKILL',encoding:'utf8'})
}
const probe=judge("require('node:assert').equal(1,1);console.log('ok')")
if(probe.stdout?.trim()!=='ok') throw Error(probe.stderr)
const scores=[]
for(const {row:r} of JSON.parse(data).rows.filter((_,i)=>i%10===0)){
 const cwd=mkdtempSync(dir+'/case-')
 const prompt='아래 JavaScript 함수를 구현해 solution.cjs 파일에 함수 선언 전체를 저장하세요. 테스트나 예시 호출, export 없이 함수만 작성하세요. 저장 후 종료하세요.\n'+r.prompt
 const start=Date.now()
 const run=spawnSync(resolve(root,'bin/gyeol'),['--model',model,...(adapter?['--adapter',adapter]:[]),'--yes',prompt],{cwd,timeout:120000,killSignal:'SIGKILL',encoding:'utf8'})
 const seconds=(Date.now()-start)/1000
 writeFileSync(dir+'/'+r.name+'.log',run.stdout+run.stderr)
 let result=run.status===0?'missing':'runtime-error'
 if(run.status===0){
  try{
   const fd=openSync(cwd+'/solution.cjs',constants.O_RDONLY|constants.O_NOFOLLOW|constants.O_NONBLOCK)
   const src=readFileSync(fd,'utf8')
   closeSync(fd)
   const check=judge(src+'\n;'+r.tests+'\nconsole.log("completed")')
   result=check.status===0&&check.stdout.trim()==='completed'?'pass':check.signal?'timeout':'fail'
   writeFileSync(dir+'/'+r.name+'.err',check.stderr)
  }catch(e){if(e.code!=='ENOENT')throw e}
 }
 scores.push({name:r.name,seconds,result})
 console.log(r.name,seconds,result)
 writeFileSync(dir+'/results.json',JSON.stringify({model,adapter:adapter?.split('/').pop(),scores},null,2)+'\n')
 if(result==='runtime-error'&&scores.length===1&&!run.stdout.includes('도구 ›'))throw Error(run.stderr.slice(-500))
}
