import {heroes,id} from './content.ts'
import {t} from './lang.ts'

const rates={良:72,优:22,绝:4,天:1.2,神:.8}
const pity={优:10,绝:40,神:200}
const fated=['赵云 拿破仑','周瑜 织田信长','司马懿 凯撒','成吉思汗 汉尼拔'].map(id)
const featured=id('貂蝉·月下 蔡琰·胡笳 孙尚香·红妆 貂蝉 蔡琰 孙尚香 黄月英 祝融 大乔 小乔 甄姬 克娄巴特拉 贞德 布狄卡 芝诺比娅 巴御前 恩津加')
const standard={rates,pity,single:1,ten:10,window:null as {start:number,end:number}|null}
export const pools=[
 {...standard,id:'normal',name:t('普通招募','Standard Recruit'),desc:t('每日可免费招募一次。','One free recruit per day.'),scene:'hall',featured:[] as string[],featuredRate:0,dailyFree:1,fated},
 {...standard,id:'beauty',name:t('红颜招募','Heroines Recruit'),desc:t('有机会招到红颜限定形态。','Chance to recruit exclusive heroine forms.'),scene:'beauty',featured,featuredRate:60,dailyFree:0,fated:[]}
].map(pool=>{
 const regular=heroes.filter(h=>!h.form&&!pool.featured.includes(h.id)).map(h=>h.id)
 return {...pool,regular}
})

export const gacha={rates,pity,dailyFree:pools[0].dailyFree,single:pools[0].single,ten:pools[0].ten,ranks:['良才=Worthy','优才=Elite','绝世=Peerless','天命=Fated','神话=Mythic'].map((entry,i)=>{
 const [name,en]=entry.split('=')
 return {id:'良优绝天神'[i],name:t(name,en)}
}),fated,overflow:{良:10,优:20,绝:60,天:90,神:120} as Record<string,number>}
