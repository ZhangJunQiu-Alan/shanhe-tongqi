import {listen} from './core/server.ts'
const app=await listen({port:Number(process.env.PORT??8787),scale:Number(process.env.TIME_SCALE??1),dev:process.env.DEV==='1',proxy:process.env.PROXY==='1',host:process.env.HOST??'0.0.0.0'})
console.log(`SLG 服务已启动，端口 ${app.port}`)
process.once('SIGINT',()=>app.close())
process.once('SIGTERM',()=>app.close())
