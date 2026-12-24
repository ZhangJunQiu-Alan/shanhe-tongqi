// 一百位武将。列：中文名|英文名|阵营|品质|兵种|武力|谋略|统率|速度|战法|英文|类型|强度|目标数|附加效果
// 阵营：wei shu wu qun（群雄） east（东瀛与朝鲜、大越） west（欧罗巴） orient（西域、埃及、草原与非洲）
// 前三十六位的次序不可变动：玩家存档以序号为准。
export const roster=`曹操|Cao Cao|wei|绝|horse|84|98|88|82|令行千军|One Order, Ten Thousand Blades|mind|110|2|force:a:15:2
刘备|Liu Bei|shu|绝|shield|78|92|100|80|携民渡水|Shepherd Across the River|heal|105|2|guard:a:15:2
孙权|Sun Quan|wu|优|bow|76|92|96|74|坐断江声|Master of the River|heal|0|0|shield:a:55 morale:a:10
关羽|Guan Yu|shu|绝|spear|100|78|91|80|单刀赴约|Alone to the Feast|force|225|1|guard:t:-20:2
张飞|Zhang Fei|shu|优|spear|92|55|82|88|当桥一喝|Roar at the Bridge|force|140|1|stun:t:0:1
赵云|Zhao Yun|shu|绝|horse|87|76|82|91|长坂往还|Seven Times Through|force|85|3|shield:s:50
诸葛亮|Zhuge Liang|shu|绝|bow|52|100|78|94|石阵疑云|Maze of Stones|mind|85|2|silence:t:0:1
周瑜|Zhou Yu|wu|绝|bow|72|93|76|90|东风纵火|Fire on the East Wind|mind|55|3|burn:t:22:2
黄忠|Huang Zhong|shu|优|bow|96|62|76|84|落日强弓|Sunfall Bow|force|200|1|force:s:12:3
曹仁|Cao Ren|wei|良|shield|80|64|102|60|铁壁据守|Iron Wall|force|0|0|shield:a:75 guard:a:20:2 taunt:s:0:1
荀彧|Xun Yu|wei|良|shield|50|100|88|66|居中持重|Steady Centre|heal|155|1|morale:w:20
马超|Ma Chao|shu|优|horse|92|48|71|97|西凉突骑|Xiliang Lancers|force|100|2|speed:t:-15:2
孙尚香|Sun Shangxiang|wu|良|bow|84|64|66|82|弓腰飞矢|Arrows at the Gallop|force|120|2|speed:s:15:2
吕布|Lü Bu|qun|绝|horse|106|42|76|98|辕门画戟|Halberd at the Camp Gate|force|155|1|leech:s:20
郭嘉|Guo Jia|wei|优|horse|48|98|64|100|遗策定北|Last Counsel|mind|140|1|morale:e:-12
徐晃|Xu Huang|wei|良|spear|89|64|85|60|长驱破围|Break the Siege Ring|force|200|1|guard:t:-15:2
张辽|Zhang Liao|wei|优|horse|86|70|72|86|逍遥突阵|Eight Hundred at Dawn|force|120|2|morale:t:-15
陆逊|Lu Xun|wu|优|spear|64|88|70|82|连营火计|Camps in Flame|mind|55|3|burn:t:35:2
典韦|Dian Wei|wei|优|shield|90|44|92|78|舍身护主|Stand in the Gate|force|135|1|shield:w:100
姜维|Jiang Wei|shu|优|spear|84|88|78|72|九伐不辍|Nine Campaigns|mind|135|2|mind:t:-15:2
太史慈|Taishi Ci|wu|良|bow|88|58|74|78|神亭酣战|Duel at Shenting|force|190|1|leech:s:15
夏侯惇|Xiahou Dun|wei|良|shield|86|52|86|70|拔矢裹创|Tear Out the Arrow|force|185|1|guard:s:20:2
贾诩|Jia Xu|wei|优|bow|46|96|70|96|洞烛机先|Seen Beforehand|mind|85|1|stun:t:0:1
甘宁|Gan Ning|wu|良|horse|86|50|64|92|百铃夜袭|Hundred Bells at Night|force|110|2|morale:s:20
织田信长|Oda Nobunaga|east|绝|bow|86|86|72|92|三段轮射|Volley by Ranks|force|90|3|guard:t:-12:2
亚历山大|Alexander|west|绝|horse|91|82|71|96|伙伴铁骑|Companion Charge|force|120|2|morale:s:20
凯撒|Julius Caesar|west|绝|shield|82|90|92|80|临河一掷|Cast the Die|mind|175|1|force:a:15:2 guard:a:15:2
拿破仑|Napoleon|west|绝|bow|84|89|66|93|集群炮火|Grand Battery|mind|90|3|speed:t:-12:2
贞德|Joan of Arc|west|优|spear|76|83|89|74|白旗在前|The White Banner|heal|110|2|morale:a:10
汉尼拔|Hannibal|orient|绝|horse|84|96|78|84|雪岭合围|Beyond the Snows|mind|110|2|guard:t:-18:2
萨拉丁|Saladin|orient|优|horse|80|80|80|78|沙海仁心|Mercy of the Sands|force|115|2|heal:w:60
李舜臣|Yi Sun-sin|east|优|shield|70|86|90|66|龟船截浪|Turtle Ships|mind|95|2|shield:s:70
阿基米德|Archimedes|west|良|bow|40|95|75|76|聚镜焚帆|Burning Mirrors|mind|110|1|burn:t:50:2
莱昂尼达|Leonidas|west|优|spear|91|52|101|70|狭关死守|Hold the Narrows|force|105|1|shield:s:80 guard:a:10:2
特米斯托克利|Themistocles|west|良|spear|62|88|76|70|诱敌入湾|Lure Into the Strait|mind|108|2|speed:t:-15:2
贝利撒留|Belisarius|west|良|shield|80|76|88|58|以寡御众|Few Against Many|force|130|1|shield:a:48
司马懿|Sima Yi|wei|绝|shield|62|99|91|78|鹰视待时|The Patient Hawk|mind|115|1|poison:t:30:2 reduce:s:20:2
孙策|Sun Ce|wu|绝|horse|94|70|74|98|江东立帜|Banner Over Jiangdong|force|90|2|amp:a:12:2 morale:s:10
庞统|Pang Tong|shu|优|bow|50|90|66|88|连环锁江|Chain the Fleet|mind|65|3|speed:t:-18:2 vulner:t:10:1
法正|Fa Zheng|shu|优|horse|48|95|70|94|定军奇谋|Ruse at Mount Dingjun|mind|115|1|amp:a:14:2
吕蒙|Lü Meng|wu|优|bow|82|89|79|80|白衣渡江|White-Clad Crossing|mind|130|1|disarm:t:0:1 silence:t:0:1
鲁肃|Lu Su|wu|优|shield|58|92|88|74|榻上长策|Counsel by the Couch|heal|85|2|morale:a:12
张郃|Zhang He|wei|优|spear|84|76|78|78|巧变循地|Read the Ground|force|105|2|dodge:s:30:2
夏侯渊|Xiahou Yuan|wei|优|horse|85|58|65|100|千里奔袭|A Thousand Li by Night|force|85|2|combo:s:0:2
许褚|Xu Chu|wei|优|shield|92|42|91|76|裸衣酣斗|Duel Without Armour|force|160|1|taunt:s:0:1 leech:s:12
邓艾|Deng Ai|wei|优|spear|80|95|83|74|阴平凿险|Over the Yinping Cliffs|mind|160|1|guard:t:-22:2
魏延|Wei Yan|shu|优|horse|92|64|72|90|子午奇锋|Ziwu Gambit|force|155|1|bleed:t:28:2
陆抗|Lu Kang|wu|优|shield|68|89|95|66|西陵筑围|Ring Around Xiling|mind|85|2|reduce:a:14:2
孙坚|Sun Jian|wu|优|spear|93|66|84|82|先登破虏|First Over the Wall|force|140|1|amp:s:18:2 shield:s:45
董卓|Dong Zhuo|qun|优|shield|84|68|86|68|焚都西迁|Burn the Capital|force|70|3|burn:t:18:2
张角|Zhang Jue|qun|优|bow|44|91|66|86|黄天符水|Yellow Heaven|mind|60|3|poison:t:20:2
华佗|Hua Tuo|qun|优|bow|40|90|78|82|青囊济世|The Blue Satchel|heal|75|2|cleanse:a:0 regen:a:18:2
貂蝉|Diaochan|qun|优|bow|56|91|67|98|连环离间|The Linked Snare|mind|80|1|disarm:t:0:2 morale:t:-20
蔡琰|Cai Yan|qun|优|bow|42|97|80|90|胡笳十八拍|Eighteen Songs of the Reed Pipe|heal|70|2|immune:a:0:1 morale:a:8
于禁|Yu Jin|wei|良|spear|87|68|95|60|整军毅重|Discipline Holds|force|140|1|guard:a:12:2 cleanse:w:0
乐进|Yue Jin|wei|良|spear|88|50|78|80|先登陷阵|First to Breach|force|160|1|amp:s:15:2
荀攸|Xun You|wei|良|bow|46|93|72|80|十二奇策|Twelve Stratagems|mind|100|2|dispel:t:0
程昱|Cheng Yu|wei|良|shield|60|89|83|62|十面设伏|Ambush on Ten Sides|mind|70|3|vulner:t:8:2
庞德|Pang De|wei|良|horse|92|50|76|78|抬棺决战|Coffin to the Field|force|180|1|vulner:s:10:2 amp:s:22:2
黄月英|Huang Yueying|shu|良|bow|48|94|72|82|木牛巧机|Wooden Oxen|heal|80|1|shield:a:36
严颜|Yan Yan|shu|良|bow|89|58|87|66|断头不屈|No Surrendering Generals|force|165|1|immune:s:0:2 guard:s:15:2
王平|Wang Ping|shu|良|spear|76|80|90|56|街亭鸣鼓|Drums at Jieting|force|105|2|reduce:a:9:2
孟获|Meng Huo|shu|良|shield|88|44|90|74|七纵不服|Seven Times Unbowed|force|130|1|regen:s:40:3
祝融|Lady Zhurong|shu|良|horse|82|54|63|87|飞刀连掷|Flying Blades|force|65|3|bleed:t:16:2
周泰|Zhou Tai|wu|良|shield|84|48|92|72|浴血护舟|Wounds Like Medals|force|100|1|taunt:s:0:1 shield:s:75
黄盖|Huang Gai|wu|良|spear|89|68|85|64|苦肉诈降|Feigned Surrender|force|125|1|burn:t:45:2
程普|Cheng Pu|wu|良|spear|87|72|91|60|三世宿将|Veteran of Three Reigns|force|165|1|morale:a:10
颜良|Yan Liang|qun|良|horse|90|40|72|90|河北名锋|Pride of Hebei|force|175|1|speed:s:15:2
高顺|Gao Shun|qun|良|spear|87|58|93|64|陷阵七百|Seven Hundred Who Never Broke|force|155|1|dispel:t:0 amp:s:12:2
公孙瓒|Gongsun Zan|qun|良|horse|82|58|67|93|白马义从|White Horse Riders|force|95|2|combo:s:0:1
陈宫|Chen Gong|qun|良|bow|52|91|71|80|孤忠献策|Counsel Unheeded|mind|95|2|amp:w:20:2
袁绍|Yuan Shao|qun|良|bow|70|81|85|70|四世旌麾|Four Generations of Banners|force|80|3|morale:a:8
成吉思汗|Genghis Khan|orient|绝|horse|84|85|72|104|苍狼合猎|The Great Hunt|force|70|3|combo:s:0:1
德川家康|Tokugawa Ieyasu|east|优|shield|72|88|102|62|待杜鹃啼|Wait for the Cuckoo|heal|0|0|shield:a:46 regen:a:20:3
武田信玄|Takeda Shingen|east|优|horse|85|84|77|84|风林火山|Wind, Forest, Fire, Mountain|force|110|2|reduce:s:15:2 speed:s:12:2
上杉谦信|Uesugi Kenshin|east|优|horse|88|78|70|90|车悬之阵|Turning Wheel|force|75|3|morale:s:15
丰臣秀吉|Toyotomi Hideyoshi|east|优|spear|64|89|75|86|一夜筑城|Castle in a Night|mind|75|2|shield:w:75 amp:w:12:2
真田幸村|Sanada Yukimura|east|优|spear|95|66|71|88|赤备突进|The Red Charge|force|170|1|vulner:t:12:2
巴御前|Tomoe Gozen|east|良|horse|88|52|69|90|粟津最后战|Last Ride at Awazu|force|160|1|dodge:s:25:2
居鲁士|Cyrus|orient|绝|spear|84|90|92|84|万邦来归|King of the Four Quarters|heal|85|2|amp:a:14:2 cleanse:a:0
克娄巴特拉|Cleopatra|orient|优|bow|50|92|70|92|金帆夜宴|Barge of Gold|mind|75|2|steal:t:18
拉美西斯二世|Ramesses II|orient|优|bow|83|76|79|84|卡叠什战车|Chariots of Kadesh|force|110|2|shield:s:55
西庇阿|Scipio Africanus|west|优|spear|78|90|82|76|扎马让道|Lanes at Zama|mind|110|2|dispel:t:0 speed:t:-10:2
斯巴达克斯|Spartacus|west|优|shield|94|66|83|80|断锁而起|Break the Chains|force|140|1|cleanse:a:0 amp:a:10:2
布狄卡|Boudica|west|良|horse|84|60|68|84|焚城之怒|Wrath of the Iceni|force|105|2|burn:t:18:2
维钦托利|Vercingetorix|west|良|horse|82|76|78|74|坚壁清野|Leave Them Nothing|mind|95|2|poison:t:18:2
查理大帝|Charlemagne|west|优|shield|89|80|101|66|诸国归冠|Crown of the West|force|140|1|guard:a:14:2 morale:a:6
理查一世|Richard I|west|优|spear|96|60|86|74|狮心陷敌|Lionheart|force|165|1|thorns:s:25:2
熙德|El Cid|west|良|horse|87|66|80|70|身后犹胜|Victory After Death|force|150|1|taunt:s:0:1 thorns:s:20:2
腓特烈大帝|Frederick the Great|west|优|bow|66|96|78|84|斜行序列|Oblique Order|mind|158|1|speed:a:12:2
苏沃洛夫|Alexander Suvorov|west|优|spear|92|82|70|98|刺刀如风|The Bayonet Is No Fool|force|165|1|speed:a:14:2 morale:s:10
纳尔逊|Horatio Nelson|west|优|bow|70|89|67|90|直贯敌阵|Cut the Line|mind|100|2|morale:t:-15
威灵顿|Duke of Wellington|west|优|shield|72|92|106|64|反斜面|The Reverse Slope|mind|120|1|reduce:a:16:2
古斯塔夫|Gustavus Adolphus|west|优|bow|86|84|78|80|北方雄狮|Lion of the North|force|100|2|combo:s:0:1 guard:t:-10:2
阿提拉|Attila|orient|优|horse|88|66|62|98|上帝之鞭|Scourge of God|force|60|3|bleed:t:18:2
帖木儿|Timur|orient|优|horse|86|86|72|80|跛足征途|The Lame Conqueror|force|110|2|poison:t:16:2
陈兴道|Tran Hung Dao|east|优|spear|72|89|89|68|白藤暗桩|Stakes of Bach Dang|mind|95|2|bleed:t:22:2 speed:t:-10:2
芝诺比娅|Zenobia|orient|良|bow|74|82|76|78|沙海女王|Queen of Palmyra|force|110|2|dodge:a:12:2
乙支文德|Eulji Mundeok|east|良|bow|70|88|80|66|萨水放流|Flood at Salsu|mind|74|3|speed:t:-15:2
恩津加|Queen Nzinga|orient|良|shield|76|84|82|68|不坐之席|The Seat Refused|mind|95|2|disarm:t:0:1`

// 羁绊：名|英|人数|属性|加成|成员
export const bondLines=`桃园旧誓|Oath in the Peach Garden|3|force|12|刘备 关羽 张飞
虎臣列阵|Five Tigers|3|force|10|关羽 张飞 赵云 黄忠 马超
江东同舟|Same Boat, Same River|3|mind|10|孙权 周瑜 陆逊 孙尚香 甘宁 太史慈 吕蒙 鲁肃
魏武旧部|Old Guard of Wei|3|guard|10|曹操 曹仁 徐晃 张辽 典韦 夏侯惇 许褚 于禁 乐进
运筹帷幄|Behind the Curtain|3|mind|10|诸葛亮 荀彧 郭嘉 贾诩 周瑜 陆逊 司马懿 庞统 法正
隆中遗志|The Longzhong Plan|3|mind|12|刘备 诸葛亮 姜维 庞统
越海争锋|Across the Seas|3|speed|12|织田信长 李舜臣 特米斯托克利 甘宁 纳尔逊
孤胆守关|Lone Defenders|3|guard|12|莱昂尼达 典韦 曹仁 贝利撒留 威灵顿 严颜
远征之主|Lords of Far Campaigns|3|force|12|亚历山大 凯撒 拿破仑 汉尼拔 成吉思汗 帖木儿
巾帼旌旗|Banners of the Bold|2|speed|10|孙尚香 贞德 祝融 巴御前 布狄卡 芝诺比娅 恩津加
铁骑如风|Riders on the Wind|3|speed|10|赵云 马超 张辽 吕布 亚历山大 萨拉丁 夏侯渊 公孙瓒 阿提拉
焚天之计|Fire That Fills the Sky|3|mind|12|周瑜 陆逊 阿基米德 黄盖
江东基业|Founders of Jiangdong|3|force|12|孙坚 孙策 孙权 程普 黄盖 周泰
总角之好|Boyhood Friends|2|speed|10|孙策 周瑜
卧龙凤雏|Dragon and Phoenix|2|mind|12|诸葛亮 庞统
奇才佳偶|Two of a Mind|2|mind|10|诸葛亮 黄月英
两雄相争|The Long Duel|2|guard|12|诸葛亮 司马懿
五子良将|Five Fine Generals|3|guard|12|张辽 乐进 于禁 张郃 徐晃
陇上诸将|Generals of the Northwest|3|speed|10|马超 庞德 夏侯渊 张郃 法正
凤仪亭畔|By the Fengyi Pavilion|3|force|14|吕布 貂蝉 董卓
陷阵营中|The Trap-Breaking Camp|3|guard|12|吕布 高顺 陈宫 张辽
河北旌旗|Banners of Hebei|3|force|10|袁绍 颜良 张郃 公孙瓒
南中结义|Bonds of the South|2|guard|12|孟获 祝融
荆襄老将|Old but Unbowed|2|force|10|黄忠 严颜
平蜀定吴|End of the Three|3|mind|10|邓艾 司马懿 陆抗 姜维
魏室谋臣|Counsellors of Wei|3|mind|12|荀彧 荀攸 郭嘉 程昱 贾诩
仁心妙手|Healing Hands|2|mind|12|华佗 蔡琰 张角
战国三雄|Three Unifiers|3|guard|14|织田信长 丰臣秀吉 德川家康
川中宿敌|Rivals of Kawanakajima|2|speed|12|武田信玄 上杉谦信
赤备武者|The Red Regiment|2|force|10|真田幸村 武田信玄
东海守御|Guardians of the Eastern Sea|3|guard|12|李舜臣 乙支文德 陈兴道
扎马之约|The Meeting at Zama|2|mind|12|汉尼拔 西庇阿
罗马之敌|Enemies of Rome|3|force|12|汉尼拔 斯巴达克斯 布狄卡 维钦托利 阿提拉 芝诺比娅
尼罗河畔|On the Nile|2|mind|12|克娄巴特拉 凯撒 拉美西斯二世
第三次东征|The Third Crusade|2|force|12|理查一世 萨拉丁
线列之师|Masters of the Line|3|mind|12|腓特烈大帝 拿破仑 威灵顿 古斯塔夫 苏沃洛夫
海陆宿命|Land and Sea|2|speed|12|拿破仑 纳尔逊
草原之子|Sons of the Steppe|3|speed|14|成吉思汗 阿提拉 帖木儿
万王之王|King of Kings|2|guard|12|居鲁士 亚历山大
骑士之道|Way of the Knight|3|guard|12|查理大帝 理查一世 熙德 贞德`
