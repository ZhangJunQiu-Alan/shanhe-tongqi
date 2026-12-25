// 武将名册。列：中文名|英文名|阵营|品质|兵种|武力|谋略|统率|速度|战法|英文|类型|强度|目标数|附加效果|原人物（可空）|形态（可空）
// 阵营：wei shu wu qun（群雄） east（东瀛与朝鲜、大越） west（欧罗巴） orient（西域、埃及、草原与非洲）
// 现有条目的次序不可变动：玩家存档以序号为准。
export const roster=`曹操|Cao Cao|wei|神|horse|41|85|88|59|令行千军|One Order, Ten Thousand Blades|mind|199|2|force:a:28:2
刘备|Liu Bei|shu|绝|shield|47|90|83|54|携民渡水|Shepherd Across the River|heal|109|2|guard:a:18:2
孙权|Sun Quan|wu|优|bow|35|83|90|72|坐断江声|Master of the River|heal|0|0|shield:a:74 morale:a:14
关羽|Guan Yu|shu|神|spear|87|82|108|53|单刀赴约|Alone to the Feast|force|245|1|guard:t:-60:2
张飞|Zhang Fei|shu|绝|spear|92|39|64|85|当桥一喝|Roar at the Bridge|force|206|1|stun:t:0:1
赵云|Zhao Yun|shu|天|horse|82|46|96|66|长坂往还|Seven Times Through|force|88|3|shield:s:58
诸葛亮|Zhuge Liang|shu|神|bow|37|87|98|51|石阵疑云|Maze of Stones|mind|153|2|silence:t:0:1
周瑜|Zhou Yu|wu|天|bow|71|90|89|50|东风纵火|Fire on the East Wind|mind|61|3|burn:t:23:2
黄忠|Huang Zhong|shu|优|bow|82|42|89|73|落日强弓|Sunfall Bow|force|130|1|force:s:9:3
曹仁|Cao Ren|wei|良|shield|76|58|86|103|铁壁据守|Iron Wall|force|0|0|shield:a:29 guard:a:7:2 taunt:s:0:1
荀彧|Xun Yu|wei|良|shield|86|100|50|74|居中持重|Steady Centre|heal|143|1|morale:w:18
马超|Ma Chao|shu|绝|horse|101|56|61|68|西凉突骑|Xiliang Lancers|force|99|2|speed:t:-17:2
孙尚香|Sun Shangxiang|wu|良|bow|97|43|50|94|弓腰飞矢|Arrows at the Gallop|force|54|2|speed:s:7:2
吕布|Lü Bu|qun|神|horse|90|60|94|50|辕门画戟|Halberd at the Camp Gate|force|245|1|leech:s:60
郭嘉|Guo Jia|wei|绝|horse|35|114|50|50|遗策定北|Last Counsel|mind|183|1|morale:e:-19
徐晃|Xu Huang|wei|良|spear|87|43|94|54|长驱破围|Break the Siege Ring|force|85|1|guard:t:-8:2
张辽|Zhang Liao|wei|绝|horse|85|50|104|50|逍遥突阵|Eight Hundred at Dawn|force|75|2|morale:t:-10
陆逊|Lu Xun|wu|绝|spear|38|88|86|60|连营火计|Camps in Flame|mind|46|3|burn:t:29:2
典韦|Dian Wei|wei|优|shield|90|50|64|83|舍身护主|Stand in the Gate|force|104|1|shield:w:84
姜维|Jiang Wei|shu|优|spear|80|115|50|50|九伐不辍|Nine Campaigns|mind|68|2|mind:t:-9:2
太史慈|Taishi Ci|wu|良|bow|77|72|91|86|神亭酣战|Duel at Shenting|force|107|1|leech:s:8
夏侯惇|Xiahou Dun|wei|良|shield|84|74|74|85|拔矢裹创|Tear Out the Arrow|force|82|1|guard:s:10:2
贾诩|Jia Xu|wei|优|bow|57|92|63|82|洞烛机先|Seen Beforehand|mind|53|1|stun:t:0:1
甘宁|Gan Ning|wu|良|horse|86|57|68|94|百铃夜袭|Hundred Bells at Night|force|39|2|morale:s:7
织田信长|Oda Nobunaga|east|天|bow|91|39|68|72|三段轮射|Volley by Ranks|force|112|3|guard:t:-17:2
亚历山大|Alexander|west|神|horse|81|62|108|65|伙伴铁骑|Companion Charge|force|144|2|morale:s:25
凯撒|Julius Caesar|west|天|shield|75|88|93|51|临河一掷|Cast the Die|mind|196|1|force:a:20:2 guard:a:20:2
拿破仑|Napoleon|west|天|bow|37|86|108|55|集群炮火|Grand Battery|mind|75|3|speed:t:-11:2
贞德|Joan of Arc|west|绝|spear|36|96|80|50|白旗在前|The White Banner|heal|135|2|morale:a:14
汉尼拔|Hannibal|orient|天|horse|35|94|97|53|雪岭合围|Beyond the Snows|mind|112|2|guard:t:-19:2
萨拉丁|Saladin|orient|绝|horse|81|65|82|91|沙海仁心|Mercy of the Sands|force|85|2|heal:w:46
李舜臣|Yi Sun-sin|east|绝|shield|50|85|75|75|龟船截浪|Turtle Ships|mind|80|2|shield:s:61
阿基米德|Archimedes|west|良|bow|55|81|77|100|聚镜焚帆|Burning Mirrors|mind|64|1|burn:t:29:2
莱昂尼达|Leonidas|west|优|spear|90|76|61|93|狭关死守|Hold the Narrows|force|83|1|shield:s:70 guard:a:10:2
特米斯托克利|Themistocles|west|良|spear|36|86|74|88|诱敌入湾|Lure Into the Strait|mind|53|2|speed:t:-10:2
贝利撒留|Belisarius|west|良|shield|66|87|81|57|以寡御众|Few Against Many|force|53|1|shield:a:25
司马懿|Sima Yi|wei|天|shield|50|90|84|52|鹰视待时|The Patient Hawk|mind|169|1|poison:t:43:2 reduce:s:29:2
孙策|Sun Ce|wu|绝|horse|87|35|94|57|江东立帜|Banner Over Jiangdong|force|69|2|amp:a:13:2 morale:s:10
庞统|Pang Tong|shu|优|bow|85|115|50|50|连环锁江|Chain the Fleet|mind|43|3|speed:t:-12:2 vulner:t:7:1
法正|Fa Zheng|shu|优|horse|67|97|50|96|定军奇谋|Ruse at Mount Dingjun|mind|99|1|amp:a:12:2
吕蒙|Lü Meng|wu|优|bow|42|88|64|95|白衣渡江|White-Clad Crossing|mind|73|1|disarm:t:0:1 silence:t:0:1
鲁肃|Lu Su|wu|优|shield|59|79|85|104|榻上长策|Counsel by the Couch|heal|74|2|morale:a:11
张郃|Zhang He|wei|优|spear|83|44|87|73|巧变循地|Read the Ground|force|61|2|dodge:s:17:2
夏侯渊|Xiahou Yuan|wei|优|horse|101|38|70|50|千里奔袭|A Thousand Li by Night|force|40|2|combo:s:0:2
许褚|Xu Chu|wei|优|shield|78|53|90|85|裸衣酣斗|Duel Without Armour|force|125|1|taunt:s:0:1 leech:s:11
邓艾|Deng Ai|wei|优|spear|48|83|85|86|阴平凿险|Over the Yinping Cliffs|mind|132|1|guard:t:-19:2
魏延|Wei Yan|shu|优|horse|79|43|86|94|子午奇锋|Ziwu Gambit|force|110|1|bleed:t:20:2
陆抗|Lu Kang|wu|优|shield|67|75|108|76|西陵筑围|Ring Around Xiling|mind|46|2|reduce:a:10:2
孙坚|Sun Jian|wu|优|spear|82|35|99|78|先登破虏|First Over the Wall|force|103|1|amp:s:14:2 shield:s:36
董卓|Dong Zhuo|qun|优|shield|81|63|86|89|焚都西迁|Burn the Capital|force|39|3|burn:t:11:2
张角|Zhang Jue|qun|优|bow|49|88|78|68|黄天符水|Yellow Heaven|mind|40|3|poison:t:15:2
华佗|Hua Tuo|qun|优|bow|35|88|68|101|青囊济世|The Blue Satchel|heal|52|2|cleanse:a:0 regen:a:13:2
貂蝉|Diaochan|qun|优|bow|66|99|50|83|连环离间|The Linked Snare|mind|71|1|disarm:t:0:2 morale:t:-19
蔡琰|Cai Yan|qun|优|bow|64|84|82|71|胡笳十八拍|Eighteen Songs of the Reed Pipe|heal|95|2|immune:a:0:1 morale:a:10
于禁|Yu Jin|wei|良|spear|85|56|70|98|整军毅重|Discipline Holds|force|93|1|guard:a:7:2 cleanse:w:0
乐进|Yue Jin|wei|良|spear|92|35|61|97|先登陷阵|First to Breach|force|105|1|amp:s:9:2
荀攸|Xun You|wei|良|bow|56|90|62|85|十二奇策|Twelve Stratagems|mind|49|2|dispel:t:0
程昱|Cheng Yu|wei|良|shield|38|93|63|76|十面设伏|Ambush on Ten Sides|mind|39|3|vulner:t:7:2
庞德|Pang De|wei|良|horse|94|63|50|106|抬棺决战|Coffin to the Field|force|84|1|vulner:s:5:2 amp:s:11:2
黄月英|Huang Yueying|shu|良|bow|48|83|72|108|木牛巧机|Wooden Oxen|heal|50|1|shield:a:21
严颜|Yan Yan|shu|良|bow|89|54|66|81|断头不屈|No Surrendering Generals|force|90|1|immune:s:0:2 guard:s:9:2
王平|Wang Ping|shu|良|spear|88|42|69|85|街亭鸣鼓|Drums at Jieting|force|51|2|reduce:a:6:2
孟获|Meng Huo|shu|良|shield|89|44|65|83|七纵不服|Seven Times Unbowed|force|76|1|regen:s:23:3
祝融|Lady Zhurong|shu|良|horse|96|84|51|108|飞刀连掷|Flying Blades|force|20|3|bleed:t:4:2
周泰|Zhou Tai|wu|良|shield|95|52|50|96|浴血护舟|Wounds Like Medals|force|51|1|taunt:s:0:1 shield:s:38
黄盖|Huang Gai|wu|良|spear|87|57|73|70|苦肉诈降|Feigned Surrender|force|92|1|burn:t:32:2
程普|Cheng Pu|wu|良|spear|73|52|104|91|三世宿将|Veteran of Three Reigns|force|78|1|morale:a:5
颜良|Yan Liang|qun|良|horse|89|52|63|100|河北名锋|Pride of Hebei|force|102|1|speed:s:9:2
高顺|Gao Shun|qun|良|spear|76|49|95|87|陷阵七百|Seven Hundred Who Never Broke|force|97|1|dispel:t:0 amp:s:7:2
公孙瓒|Gongsun Zan|qun|良|horse|93|57|50|108|白马义从|White Horse Riders|force|14|2|combo:s:0:1
陈宫|Chen Gong|qun|良|bow|86|92|50|101|孤忠献策|Counsel Unheeded|mind|50|2|amp:w:12:2
袁绍|Yuan Shao|qun|良|bow|61|95|53|68|四世旌麾|Four Generations of Banners|force|61|3|morale:a:8
成吉思汗|Genghis Khan|orient|天|horse|95|59|69|64|苍狼合猎|The Great Hunt|force|100|3|combo:s:0:1
德川家康|Tokugawa Ieyasu|east|优|shield|75|84|90|57|待杜鹃啼|Wait for the Cuckoo|heal|0|0|shield:a:43 regen:a:17:3
武田信玄|Takeda Shingen|east|优|horse|35|95|57|100|风林火山|Wind, Forest, Fire, Mountain|force|94|2|reduce:s:15:2 speed:s:11:2
上杉谦信|Uesugi Kenshin|east|优|horse|87|49|82|63|车悬之阵|Turning Wheel|force|52|3|morale:s:11
丰臣秀吉|Toyotomi Hideyoshi|east|优|spear|37|98|73|51|一夜筑城|Castle in a Night|mind|58|2|shield:w:56 amp:w:10:2
真田幸村|Sanada Yukimura|east|优|spear|83|56|81|80|赤备突进|The Red Charge|force|153|1|vulner:t:11:2
巴御前|Tomoe Gozen|east|良|horse|106|35|50|74|粟津最后战|Last Ride at Awazu|force|72|1|dodge:s:11:2
居鲁士|Cyrus|orient|绝|spear|38|77|95|95|万邦来归|King of the Four Quarters|heal|106|2|amp:a:18:2 cleanse:a:0
克娄巴特拉|Cleopatra|orient|优|bow|77|95|62|72|金帆夜宴|Barge of Gold|mind|69|2|steal:t:17
拉美西斯二世|Ramesses II|orient|优|bow|115|81|50|50|卡叠什战车|Chariots of Kadesh|force|61|2|shield:s:34
西庇阿|Scipio Africanus|west|优|spear|36|90|72|77|扎马让道|Lanes at Zama|mind|72|2|dispel:t:0 speed:t:-7:2
斯巴达克斯|Spartacus|west|优|shield|81|60|87|84|断锁而起|Break the Chains|force|101|1|cleanse:a:0 amp:a:8:2
布狄卡|Boudica|west|良|horse|94|48|69|59|焚城之怒|Wrath of the Iceni|force|36|2|burn:t:7:2
维钦托利|Vercingetorix|west|良|horse|81|58|87|77|坚壁清野|Leave Them Nothing|mind|54|2|poison:t:10:2
查理大帝|Charlemagne|west|优|shield|78|48|108|66|诸国归冠|Crown of the West|force|96|1|guard:a:10:2 morale:a:5
理查一世|Richard I|west|优|spear|93|40|74|57|狮心陷敌|Lionheart|force|112|1|thorns:s:18:2
熙德|El Cid|west|良|horse|88|76|62|108|身后犹胜|Victory After Death|force|61|1|taunt:s:0:1 thorns:s:8:2
腓特烈大帝|Frederick the Great|west|优|bow|48|82|83|81|斜行序列|Oblique Order|mind|143|1|speed:a:11:2
苏沃洛夫|Alexander Suvorov|west|优|spear|96|74|72|56|刺刀如风|The Bayonet Is No Fool|force|121|1|speed:a:12:2 morale:s:10
纳尔逊|Horatio Nelson|west|优|bow|47|99|50|101|直贯敌阵|Cut the Line|mind|79|2|morale:t:-14
威灵顿|Duke of Wellington|west|优|shield|47|89|76|70|反斜面|The Reverse Slope|mind|83|1|reduce:a:11:2
古斯塔夫|Gustavus Adolphus|west|优|bow|67|96|54|90|北方雄狮|Lion of the North|force|84|2|combo:s:0:1 guard:t:-10:2
阿提拉|Attila|orient|优|horse|102|69|50|66|上帝之鞭|Scourge of God|force|48|3|bleed:t:16:2
帖木儿|Timur|orient|优|horse|35|86|92|67|跛足征途|The Lame Conqueror|force|55|2|poison:t:10:2
陈兴道|Tran Hung Dao|east|优|spear|40|82|85|92|白藤暗桩|Stakes of Bach Dang|mind|58|2|bleed:t:14:2 speed:t:-7:2
芝诺比娅|Zenobia|orient|良|bow|35|90|75|80|沙海女王|Queen of Palmyra|force|45|2|dodge:a:7:2
乙支文德|Eulji Mundeok|east|良|bow|40|105|50|73|萨水放流|Flood at Salsu|mind|37|3|speed:t:-11:2
恩津加|Queen Nzinga|orient|良|shield|100|95|50|68|不坐之席|The Seat Refused|mind|12|2|disarm:t:0:1
貂蝉·月下|Diaochan · Moonlight|qun|天|bow|52|87|68|107|月下调阵|Moonlit Maneuver|mind|122|2|guard:t:-17:2 morale:t:-13|貂蝉|月下
蔡琰·胡笳|Cai Yan · Reed Pipe|qun|绝|bow|50|87|66|85|胡笳安军|Reed Pipe Reveille|heal|117|2|reduce:a:15:2 morale:a:8|蔡琰|胡笳
孙尚香·红妆|Sun Shangxiang · Scarlet|wu|绝|bow|95|45|65|65|红羽双射|Scarlet Twin Shot|force|113|2|bleed:t:11:2 speed:s:9:2|孙尚香|红妆
大乔|Da Qiao|wu|优|shield|66|88|80|60|护阵扇|Guarding Fan|heal|66|2|shield:a:27
小乔|Xiao Qiao|wu|优|bow|35|104|50|94|双扇扰阵|Twin Fan Feint|mind|62|2|speed:t:-9:2
甄姬|Lady Zhen|wei|绝|bow|37|93|66|80|凌波渡|River Crossing|mind|89|2|dodge:a:11:2 morale:t:-10`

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
