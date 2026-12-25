// 造一份势均力敌的战报，供客户端摆拍检查：node scripts/sample.ts 输出路径
import {writeFileSync} from 'node:fs'
import {army,battle} from '../src/battle/battle.ts'
const side=(heroIds:string[],n:number)=>army({heroIds,formation:'wedge',troops:[n,n,n],level:20})
const r=battle([side(['h1','h9','h7'],1500),side(['h26','h10','h36'],1400)],Number(process.argv[3]??3))
const meta={id:'sample',at:Date.now(),title:'摆拍',side:0}
writeFileSync(process.argv[2],JSON.stringify({...r,...meta}))
console.log(r.result,r.rounds.length)
