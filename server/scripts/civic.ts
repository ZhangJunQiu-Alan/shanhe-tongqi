export type Civic='food'|'wood'|'stone'|'iron'|'coin'|'all'

export const civic=new Map<string,Civic>([
 ['food','曹操 荀彧 鲁肃 邓艾 夏侯惇 程昱 刘备 司马懿 蔡琰·胡笳'],
 ['wood','黄月英 李舜臣 陈兴道 特米斯托克利 纳尔逊 周瑜'],
 ['stone','丰臣秀吉 阿基米德 陆抗 拉美西斯二世 曹仁 帖木儿'],
 ['iron','古斯塔夫 腓特烈大帝 武田信玄 上杉谦信 织田信长'],
 ['coin','克娄巴特拉 芝诺比娅 恩津加 大乔 甄姬 蔡琰 小乔 孙权'],
 ['all','诸葛亮 德川家康 居鲁士 查理大帝'],
].flatMap(([kind,names])=>names.split(' ').map(name=>[name,kind as Civic])))
