extends Node3D
## 3D 场景入口：
##   - 第三人称自由视角：鼠标转视角、滚轮缩放、相机碰撞回缩
##   - 玩家靠近 NPC 时显示「按 E 交谈」
##   - 只有进入 InteractArea 范围后按 E 才会开始 DialogueManager 对话
##   - 对话期间玩家无法移动（DialogueManager 会暂停场景树）
##
## 运行：godot --path .  （主场景），或 -- --capture3d 自动截图。

const DEMO_LINES: Array = [
	{"speaker": "化","text": "物，我们貌似被困在地球上了。","speed": 22.0,},
	{"speaker": "化","text": "而且我也记不清到底发生了什么...","speed": 22.0,},
	{"speaker": "化","text": "不过...我记得地球上还有其他学科。","speed": 22.0,},
	{"speaker": "化","text": "看能不能先找到他们吧，一起想办法。","speed": 22.0,"next":5},
]

## 会合之后再找她说话，说的就不一样了
const FOLLOWUP_LINES: Array = [
	{"speaker": "化", "text": "很奇怪，我们不能像之前那样轻松脱离地球的引力了。", "speed": 22.0,},
]

## 走近"地"自动触发的对话（占位台词，自己补）
const DI_LINES: Array = [
	{"speaker": "化", "text": "地？没想到这么快就碰到了。", "speed": 22.0,},
	{"speaker": "地", "text": "嗯？你们迷路了吗？", "speed": 22.0,},
	{"speaker": "物", "text": "算是吧。", "speed": 22.0,},
	{"speaker": "物", "text": "我们都这么久不见，你居然也不惊讶。", "speed": 22.0,},
	{"speaker": "地", "text": "因为我知道你们会回来。", "speed": 22.0,},
	{"speaker": "物", "text": "你知道我们为什么会回到地球？", "speed": 22.0,},
	{"speaker": "地", "text": "嗯，当然。在此之前，你们先帮我渡过旁边这条河吧。", "speed": 22.0,},
	{"speaker": "化", "text": "行，那我们去找点石头来。", "speed": 22.0,},
]

## 走到离"地"这么近就自动触发剧情
const DI_TRIGGER_RADIUS := 3.0

## 结局对话（占位，自己补）：走近高塔、语转过身之后触发
## 语消失之后的旁白（没有 speaker，所以不显示发言人）
const ENDING_NARRATION: Array = [
	{"speaker": "", "text": "在很久很久以前。", "speed": 18.0},
	{"speaker": "", "text": "宇宙中存在着无限可能。", "speed": 18.0},
	{"speaker": "", "text": "物、化、地、生、数、语...", "speed": 18.0},
	{"speaker": "", "text": "他们都是这个世界的一部分。", "speed": 18.0},
	{"speaker": "", "text": "他们曾在地球上相遇，也曾一起见证过无数事物的诞生与变化。", "speed": 18.0},
	{"speaker": "", "text": "他们各有自己的领域，是独立的个体。", "speed": 18.0},
	{"speaker": "", "text": "物与他们曾经相识，却并不真正了解彼此。", "speed": 18.0},
	{"speaker": "", "text": "在物看来，他们不过是生活在同一个宇宙中的不同个体。", "speed": 18.0},
	{"speaker": "", "text": "各自做着自己的旅行，偶然在地球上相遇，随后分别。", "speed": 18.0},
	{"speaker": "", "text": "他们的相逢似乎可有可无，所以他们的离别倒也命中注定。", "speed": 18.0},
	{"speaker": "", "text": "但他从不知道，他们的命运从宇宙诞生那一刻开始，就从始至终串联在一起。", "speed": 18.0},
	{"speaker": "", "text": "世间万物，本就是他们彼此串联的共同反应。", "speed": 18.0},
	{"speaker": "", "text": "后来，宇宙走向了终点。", "speed": 18.0},
	{"speaker": "", "text": "曾经存在的一切归于寂静。", "speed": 18.0},
	{"speaker": "", "text": "而在彻底消失时，物的意识保留了一丝残响。", "speed": 18.0},
	{"speaker": "", "text": "于是，他做了一个走马灯般的梦。", "speed": 18.0},
	{"speaker": "", "text": "梦里，他重新回到了地球。", "speed": 18.0},
	{"speaker": "", "text": "梦里，他重新遇见了那些曾经的伙伴。", "speed": 18.0},
	{"speaker": "", "text": "只是这一次，物开始发现一些从前未曾留意过的事情。", "speed": 18.0},
	{"speaker": "", "text": "原来，山川并非只是山川，生命也并非独自生长。", "speed": 18.0},
	{"speaker": "", "text": "原来，物质变化与自然演替彼此交织。", "speed": 18.0},
	{"speaker": "", "text": "数字与规律也藏在万物运行的轨迹之中。", "speed": 18.0},
	{"speaker": "", "text": "那些他曾经认为孤立的事物，竟在不知不觉间串成了一张庞大的网。", "speed": 18.0},
	{"speaker": "", "text": "也许物之所以能在最后的最后再次梦见他们，也正是因为如此吧。", "speed": 18.0},
	{"speaker": "", "text": "而梦，也终于依依不舍地走到了尽头。", "speed": 18.0},
]	

const YU_LINES: Array = [
	{"speaker": "物","text": "语！","speed": 22.0,},
	{"speaker": "物","text": "这到底是怎么回事？","speed": 22.0,},
	{"speaker": "物","text": "刚刚我们遇到了地和生...还有数。","speed": 22.0,},
	{"speaker": "物","text": "但是...他们都消失了。","speed": 22.0,},
	{"speaker": "物","text": "就像什么都没发生一样。","speed": 22.0,},
	{"speaker": "语","text": "他们真的什么都没有留下吗？","speed": 22.0,},
	{"speaker": "物","text": "什么意思？","speed": 22.0,},
	{"speaker": "语","text": "别着急，你们这一路也看到了不少风景吧。","speed": 22.0,},
	{"speaker": "物","text": "嗯？","speed": 22.0,},
	{"speaker": "语","text": "还记得刚刚遇到的那条河吗？","speed": 22.0,},
	{"speaker": "语","text": "河流顺着河谷的地势流淌，却也在同时改变着河谷。","speed": 22.0,},
	{"speaker": "语","text": "泥沙或被侵蚀，化为其他物质。或被搬运，任由重力作用。","speed": 22.0,},
	{"speaker": "语","text": "生命也一样。植物的根系能固定土壤，微生物能分解遗骸。","speed": 22.0,},
	{"speaker": "语","text": "生物从大地中获取能量，又在生长中改变着大地。","speed": 22.0,},
	{"speaker": "语","text": "而河流有预定的轨迹，生命有自己的周期。","speed": 22.0,},
	{"speaker": "语","text": "无论是人类文明的万家灯火，还是大自然的物竞天择。","speed": 22.0,},
	{"speaker": "语","text": "背后也都离不开数学的逻辑。","speed": 22.0,},
	{"speaker": "语","text": "你们会发现，地球上的点点滴滴，几乎都有每个学科的影子。","speed": 22.0,},
	{"speaker": "语","text": "而它们一旦发生改变，未来便也会被每个学科所共同作用着。","speed": 22.0,},
	{"speaker": "语","text": "就这样一来一回，就形成了一个完美的闭环。","speed": 22.0,},
	{"speaker": "化","text": "难怪这一路上的事...我总觉得它们之间有某种联系。","speed": 22.0,},
	{"speaker": "语","text": "也许你们只是没有找到合适的词来形容。","speed": 22.0,},
	{"speaker": "语","text": "我倒是想起一个字。","speed": 22.0,},
	{"speaker": "物","text": "什么？","speed": 22.0,},
	{"speaker": "语","text": "串。","speed": 22.0,},
	{"speaker": "物","text": "…串？","speed": 22.0,},
	{"speaker": "语","text": "没错，你不觉得这个字很有意思吗？","speed": 22.0,},
	{"speaker": "语","text": "一颗颗珠子，各有各的颜色和形状。单独看它们毫无关联。","speed": 22.0,},
	{"speaker": "语","text": "可当一根线从中穿过，它们便有了联系，成了一串珠子。","speed": 22.0,},
	{"speaker": "语","text": "人们曾把自然划分成不同的领域，好让自己更容易认识它。","speed": 22.0,},
	{"speaker": "语","text": "可自然不会认这些界限。","speed": 22.0,},
	{"speaker": "语","text": "在它眼里，我们始终就像被丝线串成的一串手链，作为闭环，从未分离。","speed": 22.0,},
	{"speaker": "物","text": "？！我之前怎么一直没有意识到这个……","speed": 22.0,},
	{"speaker": "语","text": "没关系，现在也不算太迟。","speed": 22.0,},
	{"speaker": "语","text": "孺子可教。","speed": 22.0,},
	{"speaker": "语","text": "从前你看到一条河，或许只会觉得那只是一条河。","speed": 22.0,},
	{"speaker": "语","text": "现在，你会想到河水如何改变土地，土地又如何影响生物的繁衍。","speed": 22.0,},
	{"speaker": "语","text": "而人类又将在这条河流之上发展怎样的历史，发明怎样的语言。","speed": 22.0,},
	{"speaker": "语","text": "这根线不仅会把你我的命运连接起来。它还会把影响传递下去。","speed": 22.0,},
	{"speaker": "语","text": "《中庸》有言：万物并育而不相害，道并行而不相悖。","speed": 22.0,},
	{"speaker": "语","text": "世间万物各有其形，却没有谁能真正脱离其他事物而存在。","speed": 22.0,},
	{"speaker": "语","text": "我们学科也一样。","speed": 22.0,},
	{"speaker": "语","text": "我们都有自己的道路，却又能与其他交织并行。","speed": 22.0,},
	{"speaker": "语","text": "不必变成彼此，也不用失去自己，却能共同构成这个广阔的世界。","speed": 22.0,},
	{"speaker": "化","text": "等一下……","speed": 22.0,},
	{"speaker": "化","text": "语，你怎么知道我们刚刚的经历？","speed": 22.0,},
	{"speaker": "语","text": "......","speed": 22.0,},
	{"speaker": "化","text": "我现在感觉有点奇怪…","speed": 22.0,},
	{"speaker": "化","text": "我们刚刚遇见地、生和数，都是在很短的时间里。","speed": 22.0,},
	{"speaker": "化","text": "可每次和他们分别，我又觉得那已经过去了很久。","speed": 22.0,},
	{"speaker": "化","text": "现在想想，我越来越觉得...","speed": 22.0,},
	{"speaker": "化","text": "这像一个梦。","speed": 22.0,},
	{"speaker": "化","text": "或者更像是有人把一段记忆翻新，把曾经支离破碎的片段又拼凑了起来。","speed": 22.0,},
	{"speaker": "语","text": "你们猜测的没错。","speed": 22.0,},
	{"speaker": "语","text": "这正是由你们的记忆所产生的...可以说是梦境。","speed": 22.0,
		"choices": [
			{"text": "「什么？」", "next": 55},
			{"text": "「那我们怎样才能醒来？」", "next": 55},
		],
	},
	{"speaker": "语","text": "放心，你们马上就要梦醒了。","speed": 22.0,},
	{"speaker": "化","text": "什么意思？","speed": 22.0,},
	{"speaker": "语","text": "……很久以前，人类曾经提出过许多关于宇宙终局的猜想。比如宇宙热寂，真空衰变。","speed": 22.0,},
	{"speaker": "语","text": "这些猜想至今都没有告诉人类宇宙最终会走向何方。但对我们而言，那个终点已经到来了。","speed": 22.0,},
	{"speaker": "语","text": "其实上次你们离开地球后不久，太阳系就走到了尽头，而再后来…宇宙也迎来了湮灭。","speed": 22.0,},
	{"speaker": "语","text": "至于我们...或许是因为意识体的特殊性，仍有一丝残存的意志停留在你们的记忆中。","speed": 22.0,},
	{"speaker": "语","text": "可能你们意识的存活时间会更长一点，不过现在也差不多了。","speed": 22.0,},
	{"speaker": "物","text": "...原来我们已经走到尽头了吗？","speed": 22.0,},
	{"speaker": "化","text": "难怪，我现在的感觉很不真实。","speed": 22.0,},
	{"speaker": "语","text": "人类有个说法叫“走马灯”，或许也类似吧。","speed": 22.0,},
	{"speaker": "语","text": "你们也见过无数星云的聚散，恒星的熄灭...相信你们早已知晓了死亡的意义。","speed": 22.0,},
	{"speaker": "语","text": "不过也别担心，虽然万物都有终结的那天。","speed": 22.0,},
	{"speaker": "语","text": "但是我们串在一起的命运却会始终不变。","speed": 22.0,},
	{"speaker": "语","text": "而且在东方文学中，死亡，只是这一世的终结。","speed": 22.0,},
	{"speaker": "语","text": "可若还有下一世，下下一世呢？","speed": 22.0,},
	{"speaker": "语","text": "数曾经跟我说，数字可以呈现我们相遇的概率，却无法衡量相遇的分量。","speed": 22.0,},
	{"speaker": "语","text": "所以我们又何必执于结果。","speed": 22.0,},
	{"speaker": "语","text": "我们随世界的诞生而诞生。","speed": 22.0,},
	{"speaker": "语","text": "世界因我们的交织而精彩。","speed": 22.0,},
	{"speaker": "语","text": "万物曾在这绽放过，幸福过。","speed": 22.0,},
	{"speaker": "语","text": "或许这就是“串”的意义吧？","speed": 22.0,},
	{"speaker": "物","text": "我终于开始理解生所说的，这是一个很精彩的世界了。","speed": 22.0,},
	{"speaker": "化","text": "可惜我们没有多少时间来体会了。","speed": 22.0,},
	{"speaker": "语","text": "是啊。","speed": 22.0,},
	{"speaker": "语","text": "不过，如果还能有下一个宇宙的话...","speed": 22.0,},
	{"speaker": "语","text": "那愿我们所有人都能重新被命运串在一起吧。","speed": 22.0,},
]

## 走到离高塔/语这么近就开始"转身"演出
const YU_TRIGGER_RADIUS := 5.0

## 地消失之后再找化说话（占位，自己补）
const POST_QUEST_HUA_LINES: Array = [
	{"speaker": "化", "text": "地到底是怎么消失的？这一切真是越来越怪了。", "speed": 22.0},
]

## 走近"生"自动触发的对话															生
const SHENG_LINES: Array = [
	{"speaker": "生", "text": "你们也来这乘凉吗？", "speed": 22.0},
	{"speaker": "物", "text": "生，你居然也在这里。", "speed": 22.0},
	{"speaker": "物", "text": "也对，你一般跟地都是一起的。", "speed": 22.0},
	{"speaker": "物", "text": "不对，你知道地去哪了吗？", "speed": 22.0},
	{"speaker": "生", "text": "地吗？我不知道哦。", "speed": 22.0},
	{"speaker": "生", "text": "我也喜欢自己到处走走，毕竟这个世界太精彩了。", "speed": 22.0},
	{"speaker": "生", "text": "可惜每次在这儿，我都得经历很多次生离死别。", "speed": 22.0},
	{"speaker": "化", "text": "这哪里有生离死别？", "speed": 22.0},
	{"speaker": "生", "text": "比如...你看这儿树荫那么浓密，下面的花花草草常年晒不到阳光，很容易成片枯萎的。", "speed": 22.0},
	{"speaker": "物", "text": "为什么晒不到阳光就会枯萎？", "speed": 22.0},
	{"speaker": "生", "text": "绿色植物们都只有获得阳光才能进行光合作用。", "speed": 22.0},
	{"speaker": "生", "text": "光合作用会利用阳光，把二氧化碳和水转换为有机物，为生长提供养分。", "speed": 22.0},
	{"speaker": "物", "text": "转换？化学反应？", "speed": 22.0},
	{"speaker": "生", "text": "对啊，生命的体内一直都在发生各种化学变化哦。", "speed": 22.0},
	{"speaker": "化", "text": "就没有办法让它们重新获得阳光吗？", "speed": 22.0},
	{"speaker": "生", "text": "如果...你想把大树们的枝叶剪掉，同样也会伤害它们。", "speed": 22.0},
	{"speaker": "生", "text": "所以没有两全其美的办法哦。", "speed": 22.0},
	{"speaker": "生", "text": "这就是大自然的生存法则呢。", "speed": 22.0},
	{"speaker": "生", "text": "你们觉得它们可怜的话，也可以送些水过来哦。", "speed": 22.0},
	{"speaker": "生", "text": "毕竟上面的树叶同样也会截留雨水，留给它们的水就更少了。", "speed": 22.0},
	{"speaker": "生","text": "我想想...语之前跟我说，你们这叫‘人皆有不忍人之心’吧？","speed": 22.0,
		"choices": [
			{"text": "「完全听不懂。」", "next": 21},
			{"text": "「有点耳熟。」", "next": 22},
		],
	},
	{"speaker": "生", "text": "哎？应该是说你们很心软啦。", "speed": 22.0,"next": 23},
	{"speaker": "生", "text": "语分享的那些故事可有意思了。", "speed": 22.0,},
	{"speaker": "化", "text": "那我们就去湖边找点水吧。", "speed": 22.0,},
]

## 生的关卡：去湖边捧水，带回树下放下，两次之后触发对话
const WATER_TREE := Vector3(40.0, 0.0, -150.0)
## 生消失、物和化聊完之后，再找化说话（占位，自己补）
const POST_SHENG_HUA_LINES: Array = [
	{"speaker": "化", "text": "我有预感，这一切都很不对劲...", "speed": 22.0},
]

## 生消失 1 秒后，物和化的对话（占位，自己补）
## 走近"数"自动触发的对话（占位，自己补）
## 数关卡：解密结束后的对话（占位，自己补）
const SHU_DONE_LINES: Array = [
	{"speaker": "数", "text": "不错，看来你们已经学会了。", "speed": 22.0},
	{"speaker": "数", "text": "当你每下一步棋，不仅仅只意味着你当下的选择。", "speed": 22.0},
	{"speaker": "数", "text": "更是会全盘影响着后面整个游戏的计划。", "speed": 22.0},
	{"speaker": "数", "text": "每一颗棋子都不是孤立的。", "speed": 22.0},
	{"speaker": "数", "text": "前因连着后果。", "speed": 22.0},
	{"speaker": "数", "text": "而整个游戏的胜利，背后是每个步骤的共同作用。", "speed": 22.0},
	{"speaker": "化", "text": "我怎么感觉这番话有点耳熟呢？", "speed": 22.0},
	{"speaker": "数", "text": "没什么可意外的，毕竟真理是唯一的。", "speed": 22.0},
	{"speaker": "数", "text": "去找语吧，他就在前面那座高塔下。", "speed": 22.0},
	{"speaker": "数", "text": "然后，你们就知道怎么离开这了。", "speed": 22.0},
	{"speaker": "数", "text": "对了，物。", "speed": 22.0},
	{"speaker": "数","text": "五子棋好玩吗？","speed": 22.0,
		"choices": [
			{"text": "「嗯，很有趣味。」", "next": 12},
			{"text": "「一般般。」", "next": 13},
		],
	},
	{"speaker": "数", "text": "是吧，这个世界还有很多东西，都很有趣味。", "speed": 22.0, "next": 14},
	{"speaker": "数", "text": "那可能是你还没有汲取到它的精髓。", "speed": 22.0},
	{"speaker": "数", "text": "快走吧，以后还可以慢慢学。", "speed": 22.0},
]

const SHU_LINES: Array = [
	{"speaker": "数", "text": "物，化。", "speed": 22.0},
	{"speaker": "物", "text": "...你真的是数吗？", "speed": 22.0},
	{"speaker": "数", "text": "嗯，我知道你们都遭遇了什么。", "speed": 22.0},
	{"speaker": "数", "text": "有兴趣玩个游戏吗？", "speed": 22.0},
	{"speaker": "数", "text": "我可以帮你们离开这里。", "speed": 22.0},
	{"speaker": "化", "text": "什么游戏？", "speed": 22.0},
	{"speaker": "数", "text": "中国民间有一个娱乐项目。", "speed": 22.0},
	{"speaker": "数", "text": "叫五子棋。", "speed": 22.0},
	{"speaker": "数", "text": "语之前教我的，我想你们应该也会喜欢。", "speed": 22.0},
	{"speaker": "数", "text": "不过，我可以先教你们一个简单版的，也就是‘井字棋’。", "speed": 22.0},
	{"speaker": "数", "text": "规则是在这九个格子中来回放置黑白棋子。", "speed": 22.0},
	{"speaker": "数", "text": "当有一方能成功用3个棋子连成一条线时，游戏便结束。", "speed": 22.0},
]

const SHENG_GONE_LINES: Array = [
	{"speaker": "物", "text": "这...这究竟是怎么回事？", "speed": 22.0},
	{"speaker": "化", "text": "生也突然原地消失了...", "speed": 22.0},
	{"speaker": "物", "text": "我们看到的...不会都是假的吧。", "speed": 22.0},
	{"speaker": "化", "text": "不好说，不过既然生也要我们往前走，那我们就按她说的做吧。", "speed": 22.0},
]

const WATER_DONE_LINES: Array = [
	{"speaker": "生", "text": "虽然它们此时此刻得以喘息。", "speed": 22.0},
	{"speaker": "生", "text": "不过嘛，不久后还是会枯萎的。", "speed": 22.0},
	{"speaker": "生","text": "万物的死亡都只是时间问题。","speed": 22.0,
		"choices": [
			{"text": "「死亡吗...不过我们也没机会体验吧。」", "next":3},
			{"text": "「那你也会吗？」", "next": 4},
		],
	},
	{"speaker": "生", "text": "应该吧，毕竟我们只是意识体嘛。", "speed": 22.0,"next":5},
	{"speaker": "生", "text": "不知道，或许哪天地球毁灭了，就可能了吧。", "speed": 22.0},
	{"speaker": "生", "text": "时间也不早了，我得去下一个地方玩了。", "speed": 22.0},
	{"speaker": "生", "text": "你们可以去看看前面那座废墟哦，可能是人类的古迹呢~", "speed": 22.0},
	{"speaker": "生", "text": "祝你们在地球玩得开心哦。", "speed": 22.0},
	{"speaker": "物", "text": "等等！我还有件很重要的事...", "speed": 22.0},
]

const SPAWN_POINT := Vector3(80, 0, -140)
## 可活动范围：空气墙在 ±158，出生/死后重生都夹在这个范围里，不会落在墙外
const PLAY_LIMIT := 155.0
# NPC 位置在 main_3d.tscn 里摆（拖动 NPC 节点即可），不再写死坐标
const BGM_STREAM := preload("res://assets/audio/bgm.mp3")
## 跟语开始对话时切换的 BGM（循环）
const ENDING_BGM := preload("res://assets/audio/诞生.mp3")

## 开头睁眼后的两句占位独白，可直接改这里。
const INTRO_MONOLOGUE_LINES: Array = [
	{"speaker": "物", "text": "这里是...地球吗？", "speed": 14.0},
	{"speaker": "物", "text": "我刚刚不是还在太空中吗？", "speed": 14.0},
	{"speaker": "物", "text": "等等，化呢？", "speed": 14.0},
]

@onready var _world: GameWorld = $World
@onready var _player: Player3D = $Player
@onready var _npc: Npc3D = $NPC
@onready var _npc_di: Npc3D = $NPC_Di
@onready var _npc_yu: Npc3D = $NPC_Yu
@onready var _npc_sheng: Npc3D = $NPC_Sheng
@onready var _npc_shu: Npc3D = $NPC_Shu
@onready var _camera_rig: Node3D = $CameraRig
@onready var _camera: Camera3D = $CameraRig/Camera3D
@onready var _prompt: PanelContainer = $HUD/Prompt
@onready var _hud_hint: Label = $HUD/Hint

const TTT_RUINS_SCRIPT := preload("res://demo3d/ttt_ruins_board.gd")

var _ruins_ttt
var _ttt_mode := false
@onready var _objective: Label = $HUD/Objective

var _music: AudioStreamPlayer
var _dialogue_cam: Camera3D
var _npc_ap: AnimationPlayer
var _npc_model: Node3D
var _player_model: Node3D
var _active_lines: Array = []
var _active_npc: Npc3D
var _yu_started := false
var _di_done := false
var _stone_quest_done := false
var _sheng_done := false
var _shu_done := false
var _shu_met := false
var _ttt_auto_done := false
var _ttt_find_yu_triggered := false
var _intro_monologue := false
var _shu_near := false
var _shu_prompt_on := false
var _cam_target := Vector3.ZERO
## 目标文字的手动覆盖（关卡想自己写目标时用）
var _objective_override := ""
## 调试：F3 显示玩家坐标，方便报位置
var _debug_label: Label
## 化在场景里的初始位置（F1 跳回起点时用）
var _hua_home := Vector3.ZERO
## 取水关卡状态
var _water_active := false
var _ruins_goal := false
var _show_yu_distance := false
## 结局旁白阶段：镜头固定在高空，不再自动对准说话人
var _ending_birdseye := false
var _water_count := 0
var _water_ball: Node3D
var _water_prompt: RichTextLabel
var _water_panel: PanelContainer
## 重生点：每聊完一个 NPC 就刷新到他那，掉下去回来不会跑很远
var _respawn_point: Vector3 = SPAWN_POINT
var _cam_from := Vector3.ZERO
var _ending_pending := false
var _active_npc_ap: AnimationPlayer
var _active_npc_model: Node3D
var _active_npc_label: Node3D
var _npc_di_model: Node3D
var _npc_sheng_model: Node3D
var _npc_shu_model: Node3D
## 剧情阶段：必须按顺序推进，没完成前一个就不会触发后面的
enum Stage { FIND_HUA, FIND_DI, FIND_YU, ENDING }
var _stage: int = Stage.FIND_HUA

## 没命中关键字时，每句台词默认播的轻动作（不想有就设成空字符串）
const DEFAULT_TALK_ANIM := "sway"

## 台词关键字 → NPC 动作（台词里也可以直接写 "anim": "nod" 精确指定）
const ANIM_BY_TEXT := [
	{"keys": ["不知道", "为什么","记不清", "不清楚"], "anim": "shake"},
	{"keys": ["嗯","好", "是","只能"], "anim": "nod"},
	{"keys": ["啊", "哦", "等等","太"], "anim": "jump"},
	{"keys": ["再见", "怎么","这"], "anim": "wave"},
	{"keys": ["放心", "一", "吗"], "anim": "poke"},
	{"keys": ["可", "我们", "只"], "anim": "sway"},
]

const MOUSE_SENSITIVITY := 0.0024
const MIN_DISTANCE := 3.0
const MAX_DISTANCE := 9.0
const SHOULDER_OFFSET := 0.55
const MIN_PITCH := deg_to_rad(-72.0)
const MAX_PITCH := deg_to_rad(18.0)

var _in_range := false
var _prompt_tween: Tween

var _initial_yaw := 0.0
var _yaw := deg_to_rad(-52.0)
var _pitch := deg_to_rad(-9.0)
var _distance := 5.6
var _current_distance := 5.6
var _mouse_was_captured := false


func _clamp_playable(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, -PLAY_LIMIT, PLAY_LIMIT), p.y, clampf(p.z, -PLAY_LIMIT, PLAY_LIMIT))


func _ready() -> void:
	_register_interact_action()
	_register_ttt_action()
	_setup_music()
	_npc.proximity_changed.connect(_on_npc_proximity_changed)
	DialogueManager.dialogue_started.connect(_on_dialogue_started)
	DialogueManager.dialogue_finished.connect(_on_dialogue_finished)
	_set_di_visible(false)   # 还没到她的剧情点，先别出现
	DialogueManager.line_changed.connect(_on_line_changed)
	_setup_debug_label()
	_setup_water_prompt()
	if _npc != null:
		_hua_home = _npc.global_position
	_setup_dialogue_camera()

	_prompt.hide()
	_prompt.modulate.a = 0.0

	var spawn_pos := _clamp_playable(SPAWN_POINT)
	_player.global_position = Vector3(
		spawn_pos.x,
		_world.get_spawn_height(spawn_pos.x, spawn_pos.z),
		spawn_pos.z
	)

	# NPC 的位置直接在场景里摆（拖动 NPC 节点就行），这里只把 y 吸附到地形
	_npc.global_position = Vector3(
		_npc.global_position.x,
		_world.get_height(_npc.global_position.x, _npc.global_position.z),
		_npc.global_position.z
	)

	var to_npc := _npc.global_position - _player.global_position
	_initial_yaw = atan2(-to_npc.x, -to_npc.z)
	_yaw = _initial_yaw
	_player.rotation.y = _initial_yaw
	_npc.rotation.y = atan2(
		_player.global_position.x - _npc.global_position.x,
		_player.global_position.z - _npc.global_position.z
	)

	_camera_rig.global_position = _player.global_position + Vector3(0, 1.55, 0)
	_update_camera(0.0, true)
	_player.camera_yaw = _yaw
	_set_mouse_captured(true)
	_update_objective()
	_build_ruins_ttt()

	if "--capture3d" in OS.get_cmdline_user_args():
		_capture_flow.call_deferred()


func _process(delta: float) -> void:
	if _ttt_mode:
		return
	_player.camera_yaw = _yaw
	_update_camera(delta)
	_update_objective()

	_try_start_di_dialogue()
	_try_start_sheng_dialogue()
	_try_start_shu_dialogue()
	_update_shu_prompt()
	_force_hide_hint()
	_update_water_quest()
	_update_ttt_prompt()
	_try_start_yu_cutscene()
	# 对话相机每帧都对准说话人，避免 tween 抢跑导致拍到后脑勺
	if _dialogue_cam != null and _dialogue_cam.current and _cam_target != Vector3.ZERO:
		_dialogue_cam.global_position = _dialogue_cam.global_position.lerp(
			_cam_from, 1.0 - exp(-12.0 * delta))
		_dialogue_cam.look_at(_cam_target, Vector3.UP)

	var p := _player.global_position
	if _debug_label != null and _debug_label.visible:
		_debug_label.text = "坐标  X %.1f   Y %.1f   Z %.1f" % [p.x, p.y, p.z]
	# 地图边界：不是销毁点，而是把人推回墙内
	var limit := 156.0
	if absf(p.x) > limit or absf(p.z) > limit:
		var back := Vector3(clampf(p.x, -limit, limit), p.y, clampf(p.z, -limit, limit))
		_player.global_position = back
		_player.velocity = Vector3.ZERO
	# 只有真的掉到虚空里才重生
	if p.y < -20.0:
		_respawn()


func _unhandled_input(event: InputEvent) -> void:
	if _ttt_mode:
		if event.is_action_pressed("ui_cancel"):
			# 对弈中途不允许退出，只能分出胜负后自动结束
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ttt_pick"):
			if _ruins_ttt:
				_ruins_ttt.try_interact()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("interact"):
			# 棋局里 E 不再转发给主场景，避免触发对话/暂停
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("ttt_start") and _ruins_ttt != null \
			and _ttt_auto_done and _stage != Stage.FIND_YU and not _ruins_goal \
			and not _in_range and not _shu_near \
			and _ruins_ttt.can_start() and not DialogueManager.is_busy():
		_ruins_ttt.start_board()
		get_viewport().set_input_as_handled()
		return

	# 跳关快捷键：Ctrl + 1~8（F1~F8 会和 Godot 调试器的快捷键冲突）
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).ctrl_pressed:
		match (event as InputEventKey).keycode:
			KEY_1:
				_debug_jump(1)
				return
			KEY_2:
				_debug_jump(2)
				return
			KEY_3:
				_debug_jump(3)
				return
			KEY_4:
				_debug_jump(4)
				return
			KEY_5:
				_debug_jump(5)
				return
			KEY_6:
				_debug_jump(6)
				return
			KEY_7:
				_debug_jump(7)
				return
			KEY_8:
				_debug_jump(8)
				return
			KEY_9:
				_debug_jump(9)
				return
			KEY_0:
				finish_shu_level()
				return
	# Q：湖边取水 / 树下放下水
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_Q:
		_water_interact()
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_F3:
		if _debug_label != null:
			_debug_label.visible = not _debug_label.visible
		return
	if event is InputEventMouseMotion and _look_enabled():
		_yaw -= event.relative.x * MOUSE_SENSITIVITY
		_pitch = clampf(
			_pitch - event.relative.y * MOUSE_SENSITIVITY, MIN_PITCH, MAX_PITCH
		)
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton and event.pressed and _look_enabled():
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = clampf(_distance - 0.5, MIN_DISTANCE, MAX_DISTANCE)
			get_viewport().set_input_as_handled()
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = clampf(_distance + 0.5, MIN_DISTANCE, MAX_DISTANCE)
			get_viewport().set_input_as_handled()
			return

	# 网页版：浏览器要求先有一次点击手势才允许锁定鼠标
	if OS.has_feature("web") and event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT \
			and not DialogueManager.is_busy() and not _look_enabled():
		_set_mouse_captured(true)
		get_viewport().set_input_as_handled()
		return

	# Esc 释放 / 重新捕获鼠标，方便点选项或切出窗口
	if event.is_action_pressed("ui_cancel") and not DialogueManager.is_busy():
		_set_mouse_captured(not _look_enabled())
		get_viewport().set_input_as_handled()
		return

	if not event.is_action_pressed("interact"):
		return
	if DialogueManager.is_busy():
		return
	# 已经和数聊过、并且站在数旁边：按 E 播「解密结束」的对话
	if _shu_met and _shu_near:
		finish_shu_level()
		get_viewport().set_input_as_handled()
		return
	if not _in_range:
		return
	_start_dialogue()
	get_viewport().set_input_as_handled()


# --------------------------------------------------------------------------
# 交互与对话
# --------------------------------------------------------------------------

func _register_interact_action() -> void:
	if not InputMap.has_action("interact"):
		InputMap.add_action("interact")
	if not InputMap.action_get_events("interact").is_empty():
		return

	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	InputMap.action_add_event("interact", key)

	# 手柄 X / 方块键，避免和对话推进用的 A 冲突
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_X
	InputMap.action_add_event("interact", pad)


func _register_ttt_action() -> void:
	if not InputMap.has_action("ttt_start"):
		InputMap.add_action("ttt_start")
	if InputMap.action_get_events("ttt_start").is_empty():
		var key := InputEventKey.new()
		key.physical_keycode = KEY_F
		InputMap.action_add_event("ttt_start", key)
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_Y
		InputMap.action_add_event("ttt_start", pad)

	if not InputMap.has_action("ttt_pick"):
		InputMap.add_action("ttt_pick")
	if InputMap.action_get_events("ttt_pick").is_empty():
		var pick_key := InputEventKey.new()
		pick_key.physical_keycode = KEY_Q
		InputMap.action_add_event("ttt_pick", pick_key)
		var pick_pad := InputEventJoypadButton.new()
		pick_pad.button_index = JOY_BUTTON_X
		InputMap.action_add_event("ttt_pick", pick_pad)


func _build_ruins_ttt() -> void:
	var board = TTT_RUINS_SCRIPT.new()
	board.name = "RuinsTTT"
	board.main = self
	add_child(board)
	_ruins_ttt = board
	_ruins_ttt.finished.connect(_on_ttt_board_finished)


func _on_ttt_board_finished(_result: String) -> void:
	if _ruins_ttt != null and _ruins_ttt.active:
		_ruins_ttt.exit_board()
	# 对局结束回到废墟后，直接走原有的「数让我们去找语」剧情。
	if not _ttt_find_yu_triggered and _stage != Stage.FIND_YU:
		_ttt_find_yu_triggered = true
		call_deferred("_start_ttt_find_yu_dialogue")


func _start_ttt_find_yu_dialogue() -> void:
	await get_tree().create_timer(0.22, true).timeout
	if DialogueManager.is_busy():
		return
	if _stage == Stage.FIND_YU:
		return
	finish_shu_level()


func _setup_music() -> void:
	# 开头场景已经播放主 BGM 时，直接复用它，做到无缝续播。
	var existing := get_tree().get_first_node_in_group("bgm_player") as AudioStreamPlayer
	if existing != null:
		_music = existing
		_music.volume_db = -13.0
		_music.process_mode = Node.PROCESS_MODE_ALWAYS
		if not _music.playing:
			_music.play()
		return

	var stream: AudioStream = BGM_STREAM
	if stream is AudioStreamMP3:
		stream.loop = true

	_music = AudioStreamPlayer.new()
	_music.name = "BGM"
	_music.stream = stream
	_music.volume_db = -13.0
	_music.process_mode = Node.PROCESS_MODE_ALWAYS
	_music.add_to_group("bgm_player")
	add_child(_music)
	_music.play()


## 切到结局 BGM（循环播放），带 1 秒淡出淡入
func _switch_to_ending_bgm() -> void:
	# 先把场上其它 BGM 播放器全部停掉，只留结局这一条
	for n in get_tree().get_nodes_in_group("bgm_player"):
		var ap := n as AudioStreamPlayer
		if ap != null and ap != _music:
			ap.stop()
	if _music == null:
		return
	if _music.stream == ENDING_BGM and _music.playing:
		return
	# 淡出当前
	var out := _music.create_tween()
	out.tween_property(_music, "volume_db", -40.0, 0.8)
	await out.finished
	var stream: AudioStream = ENDING_BGM
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	_music.stream = stream
	_music.play()
	var back := _music.create_tween()
	back.tween_property(_music, "volume_db", -10.0, 1.0)
	print("BGM: 切换到 诞生.mp3（循环）")


func _set_music_level(db: float) -> void:
	if _music == null:
		return
	var tween := _music.create_tween()
	tween.tween_property(_music, "volume_db", db, 0.5)


func _on_npc_proximity_changed(in_range: bool) -> void:
	_in_range = in_range
	if DialogueManager.is_busy():
		return
	_show_prompt(in_range)


## 按 E 和化说话（会合前/后是两套词）
func _start_dialogue() -> void:
	# 开场白 -> 会合后的闲聊 -> 地消失后的追问
	if _ruins_goal:
		_start_dialogue_with(_npc, POST_SHENG_HUA_LINES)
	elif _stone_quest_done:
		_start_dialogue_with(_npc, POST_QUEST_HUA_LINES)
	elif _stage == Stage.FIND_HUA:
		_start_dialogue_with(_npc, DEMO_LINES)
	else:
		_start_dialogue_with(_npc, FOLLOWUP_LINES)


## 地的登场/隐藏：没到剧情点时连碰撞一起关掉，玩家不会撞到空气
func _set_di_visible(v: bool) -> void:
	if _npc_di == null:
		return
	_npc_di.visible = v
	_npc_di.collision_layer = 2 if v else 0
	_npc_di.set_physics_process(v)


## 让某个角色转向某个目标（玩家模型朝 -Z，NPC 模型朝 +Z）
func _face_toward(node: Node3D, target: Node3D) -> void:
	if node == null or target == null:
		return
	var d := target.global_position - node.global_position
	d.y = 0.0
	if d.length_squared() < 0.001:
		return
	if node == _player:
		node.rotation.y = atan2(-d.x, -d.z)
	else:
		node.rotation.y = atan2(d.x, d.z)


## 对话时把化挪到物的侧前方（和物并排面对另一个 NPC），别站在背后
func _place_hua_beside_player(other: Node3D) -> void:
	if _npc == null or _player == null or other == null:
		return
	if not _npc.visible:
		return
	var to_other := other.global_position - _player.global_position
	to_other.y = 0.0
	if to_other.length_squared() < 0.01:
		return
	var dir := to_other.normalized()
	var side := dir.cross(Vector3.UP).normalized()
	var spot := _player.global_position + side * 2.5 + dir * 0.2
	if _world != null:
		spot.y = _world.get_visual_height(spot.x, spot.z)
	_npc.velocity = Vector3.ZERO
	_npc.global_position = spot
	_npc.rotation.y = atan2(dir.x, dir.z)
	_play_actor_anim(_npc, "idle", 0.2)


## 走近"生"自动触发剧情（地消失之后才会发生）
func _try_start_sheng_dialogue() -> void:
	if not _stone_quest_done or _sheng_done or _npc_sheng == null:
		return
	if DialogueManager.is_busy():
		return
	var d := Vector2(
		_npc_sheng.global_position.x - _player.global_position.x,
		_npc_sheng.global_position.z - _player.global_position.z
	).length()
	if d <= 5.0:
		_sheng_done = true
		_start_dialogue_with(_npc_sheng, SHENG_LINES)


## 走近"数"自动触发剧情（生关卡之后才会发生）
## 数关卡解密完成后调用这里：播「解密结束」对话 -> 目标变「寻找语」
func _on_shu_talked() -> void:
	_shu_met = true
	if not _ttt_auto_done:
		_ttt_auto_done = true
		call_deferred("_auto_start_ttt")


## 第一次和数说完话：等对话框淡出、场景树恢复后，直接进入黑白棋。
func _auto_start_ttt() -> void:
	await get_tree().create_timer(0.12, true).timeout
	if _ruins_ttt != null and not _ruins_ttt.active and not _ttt_mode:
		_ruins_ttt.start_board()


func finish_shu_level() -> void:
	if DialogueManager.is_busy():
		return
	_start_dialogue_with(_npc_shu, SHU_DONE_LINES)
	DialogueManager.dialogue_finished.connect(_on_shu_level_done, CONNECT_ONE_SHOT)


func _on_shu_level_done() -> void:
	_stage = Stage.FIND_YU
	_objective_override = "目标：寻找语"
	_show_yu_distance = true
	_hud_hint.hide()


## 和数聊完之后，站到数旁边就提示「按 E」
## 右上角提示框彻底关掉（关卡脚本会自己往里写文字）
func _force_hide_hint() -> void:
	if _hud_hint != null and _hud_hint.visible:
		_hud_hint.hide()


func _update_ttt_prompt() -> void:
	if _ruins_ttt == null or _ttt_mode or DialogueManager.is_busy():
		return
	# 已经和数对弈过，且不靠近化/数时，才提示 F 重开棋局。
	# 靠近化时优先显示化/数自己的交谈提示，不能被棋局提示覆盖。
	if not _ttt_auto_done or _in_range or _shu_near:
		return
	# 数剧情已经走完（目标变成寻找语）之后，不再提示对弈
	if _stage == Stage.FIND_YU or _ruins_goal:
		return
	if not _ruins_ttt.can_start():
		return
	var label := _prompt.get_node_or_null("Margin/Label") as RichTextLabel
	if label != null:
		label.text = "[center]按 [color=#f4d47c][b]F[/b][/color] 与数对弈[/center]"
	_show_prompt(true)


func _update_shu_prompt() -> void:
	_shu_near = false
	if _npc_shu == null or not _shu_met or _objective_override == "目标：寻找语":
		if _shu_prompt_on:
			_shu_prompt_on = false
			_set_shu_prompt(false)
		return
	var d := Vector2(
		_npc_shu.global_position.x - _player.global_position.x,
		_npc_shu.global_position.z - _player.global_position.z
	).length()
	_shu_near = d <= 4.0 and not DialogueManager.is_busy()
	if _shu_near != _shu_prompt_on:
		_shu_prompt_on = _shu_near
		_set_shu_prompt(_shu_near)


func _set_shu_prompt(show_it: bool) -> void:
	var label := _prompt.get_node_or_null("Margin/Label") as RichTextLabel
	if label != null:
		if show_it:
			label.text = "[center]按 [color=#f4d47c][b]E[/b][/color] 与数交谈[/center]"
		else:
			label.text = "[center]按 [color=#f4d47c][b]E[/b][/color] 与化交谈[/center]"
	_show_prompt(show_it)


func _try_start_shu_dialogue() -> void:
	if not _ruins_goal or _shu_done or _npc_shu == null:
		return
	if DialogueManager.is_busy():
		return
	var d := Vector2(
		_npc_shu.global_position.x - _player.global_position.x,
		_npc_shu.global_position.z - _player.global_position.z
	).length()
	if d <= 5.0:
		_shu_done = true
		_start_dialogue_with(_npc_shu, SHU_LINES)
		DialogueManager.dialogue_finished.connect(_on_shu_talked, CONNECT_ONE_SHOT)


## 走近高塔：语先背对着，转身之后才开始说话
func _try_start_yu_cutscene() -> void:
	if _stage != Stage.FIND_YU or _yu_started or DialogueManager.is_busy() or _npc_yu == null:
		return
	var d := Vector2(
		_npc_yu.global_position.x - _player.global_position.x,
		_npc_yu.global_position.z - _player.global_position.z
	).length()
	if d <= YU_TRIGGER_RADIUS:
		_play_yu_turnaround()


## 结局收尾：画面慢慢变黑，然后自动关掉游戏
func _fade_out_and_quit() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 200
	add_child(layer)
	var rect := ColorRect.new()
	rect.color = Color(0, 0, 0, 0)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rect)
	var tw := create_tween()
	tw.tween_property(rect, "color:a", 1.0, 3.5).set_trans(Tween.TRANS_SINE)
	await tw.finished
	await get_tree().create_timer(1.2).timeout
	get_tree().quit()


func _play_yu_turnaround() -> void:
	_yu_started = true
	_switch_to_ending_bgm()
	_player.set_movement_enabled(false)
	_player.velocity = Vector3.ZERO
	_hud_hint.hide()

	# 语的模型朝 +Z；先记住她原本面向塔（背对玩家），再转 180° 面向玩家
	var to_player := _player.global_position - _npc_yu.global_position
	to_player.y = 0.0
	var target_yaw := _npc_yu.rotation.y
	if to_player.length_squared() > 0.01:
		target_yaw = atan2(to_player.x, to_player.z)
	var tw := create_tween()
	tw.tween_property(_npc_yu, "rotation:y", target_yaw, 0.9) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	# 转身之后再停顿一下，更有仪式感
	await get_tree().create_timer(0.25).timeout

	_hud_hint.show()
	_start_dialogue_with(_npc_yu, YU_LINES)


## 走到"地"旁边自动触发：只有「找到化」完成之后才会发生
func _try_start_di_dialogue() -> void:
	if _di_done or _stage != Stage.FIND_DI or DialogueManager.is_busy() or _npc_di == null:
		return
	var d := Vector2(
		_npc_di.global_position.x - _player.global_position.x,
		_npc_di.global_position.z - _player.global_position.z
	).length()
	if d <= DI_TRIGGER_RADIUS:
		_di_done = true
		_start_dialogue_with(_npc_di, DI_LINES)


## 通用：跟指定 NPC 开始一段对话
func play_intro_monologue() -> void:
	if DialogueManager.is_busy():
		return
	_intro_monologue = true
	_player.set_movement_enabled(false)
	_hud_hint.hide()
	_show_prompt(false, true)
	_mouse_was_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	_set_mouse_captured(false)
	DialogueManager.start_dialogue(INTRO_MONOLOGUE_LINES, true)


func _start_dialogue_with(npc: Npc3D, lines: Array) -> void:
	if npc == null or lines.is_empty() or DialogueManager.is_busy():
		return
	_active_npc = npc
	_active_lines = lines
	_active_npc_ap = npc.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_active_npc_model = npc.get_node_or_null("Model") as Node3D
	_active_npc_label = npc.get_node_or_null("NameLabel") as Node3D

	# 三人对话：化站到物旁边（不是跟在后面），所有人的动画都保持运行
	if npc != _npc:
		_place_hua_beside_player(npc)
	for who in [_player, _npc, _npc_di]:
		var wap := _actor_anim_player(who)
		if wap != null:
			wap.process_mode = Node.PROCESS_MODE_ALWAYS

	_player.set_movement_enabled(false)
	var to_npc := npc.global_position - _player.global_position
	to_npc.y = 0.0
	if to_npc.length_squared() > 0.001:
		_player.rotation.y = atan2(-to_npc.x, -to_npc.z)
	_hud_hint.hide()
	_show_prompt(false, true)

	_mouse_was_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	_set_mouse_captured(false)

	# 对话期间树会被暂停：NPC 和对话相机必须能在暂停里继续动
	npc.process_mode = Node.PROCESS_MODE_ALWAYS
	if _active_npc_label != null:
		_active_npc_label.visible = false

	if _dialogue_cam != null:
		# 第一句直接把机位摆好，否则会从原点飞过来
		_frame_speaker(str(_active_lines[0].get("speaker", "")), true)
		_dialogue_cam.current = true

	DialogueManager.start_dialogue(_active_lines, true)


## 石头关卡完成（过河 + 对话结束）-> 进入「找到语」
func _on_stone_quest_finished() -> void:
	_stage = Stage.FIND_YU
	_stone_quest_done = true
	_objective_override = "目标：沿着湖往前走"
	_hud_hint.hide()


## 调试坐标显示（F3 开关）
## 物和化聊完之后：目标改成前往废墟，化之后会换新台词
func _on_after_sheng_dialogue() -> void:
	_ruins_goal = true
	_stage = Stage.ENDING
	_objective_override = "目标：前往废墟"
	_hud_hint.hide()


## 生：原地跳两下 -> 消失 -> 1 秒后物和化说话
func _sheng_depart() -> void:
	var yu := _npc_sheng
	if yu == null:
		return
	_player.set_movement_enabled(false)
	# 跳两下：直接播模型自带的 jump 动作
	var ap := yu.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null and ap.has_animation("jump"):
		ap.process_mode = Node.PROCESS_MODE_ALWAYS
		var ja := ap.get_animation("jump")
		if ja != null:
			ja.loop_mode = Animation.LOOP_NONE
		# 连续跳两下：第一下跳到中途就重播第二下，中间不留停顿
		var jl: float = maxf(ja.length, 0.4) if ja != null else 1.0
		ap.play("jump", 0.05)
		await get_tree().create_timer(jl * 0.55).timeout
		ap.play("jump", 0.02)
		await get_tree().create_timer(jl * 0.55).timeout
	else:
		# 没有动作就退回上下位移
		for i in 2:
			var jump := create_tween()
			jump.tween_property(yu, "global_position:y", yu.global_position.y + 0.9, 0.2)
			jump.tween_property(yu, "global_position:y", yu.global_position.y, 0.2)
			await jump.finished
	# 淡出
	var meshes := yu.find_children("*", "MeshInstance3D", true, false)
	if not meshes.is_empty():
		var fade := create_tween().set_parallel(true)
		for m in meshes:
			var mi := m as MeshInstance3D
			if mi != null:
				fade.tween_property(mi, "transparency", 1.0, 0.9)
		await fade.finished
	yu.visible = false

	var label := yu.get_node_or_null("NameLabel") as Node3D
	if label != null:
		label.visible = false
	# 1 秒后物和化说话
	await get_tree().create_timer(0.5).timeout
	_player.set_movement_enabled(true)
	_start_dialogue_with(_npc, SHENG_GONE_LINES)
	DialogueManager.dialogue_finished.connect(_on_after_sheng_dialogue, CONNECT_ONE_SHOT)


## 取水关卡：湖边 Q 捧水 → 树下 Q 放下 → 两次后对话
func _update_water_quest() -> void:
	if not _water_active or DialogueManager.is_busy() or _player == null:
		_set_water_prompt("")
		return
	if _water_ball != null:
		_water_ball.global_position = _player.global_position + Vector3(0, 2.6, 0)
		if _near_water_tree():
			_set_water_prompt("按 [color=#f4d47c][b]Q[/b][/color] 放下")
		else:
			_set_water_prompt("回到树下")
		return
	var wl: float = _world.get_water_level(_player.global_position.x, _player.global_position.z)
	if wl > -9000.0 and absf(_player.global_position.y - wl) < 3.0:
		_set_water_prompt("按 [color=#f4d47c][b]Q[/b][/color] 取水")
	else:
		_set_water_prompt("去湖边取水（%d/2）" % _water_count)


## 树就在"生"旁边，用她的位置当放下点
func _near_water_tree() -> bool:
	var anchor: Vector3 = _npc_sheng.global_position if _npc_sheng != null else WATER_TREE
	return Vector2(anchor.x - _player.global_position.x, anchor.z - _player.global_position.z).length() < 5.0


func _set_water_prompt(text: String) -> void:
	if _water_panel == null:
		return
	if text.is_empty():
		_water_panel.visible = false
		return
	if _water_prompt != null:
		_water_prompt.text = "[center]" + text + "[/center]"
	_show_prompt(false, true)   # 关掉主提示，避免两个框叠在一起
	_water_panel.visible = true


func _water_interact() -> void:
	if not _water_active or DialogueManager.is_busy() or _player == null:
		return
	if _water_ball != null:
		if _near_water_tree():
			_drop_water()
		return
	var wl: float = _world.get_water_level(_player.global_position.x, _player.global_position.z)
	if wl > -9000.0 and absf(_player.global_position.y - wl) < 3.0:
		var ball := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.45
		sm.height = 0.9
		ball.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.45, 0.75, 0.95, 0.75)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.emission_enabled = true
		mat.emission = Color(0.2, 0.45, 0.7)
		mat.emission_energy_multiplier = 0.4
		ball.material_override = mat
		add_child(ball)
		_water_ball = ball
		print("取水：捧起一坨水")


func _refresh_water_objective() -> void:
	_objective_override = "目标：去湖边取水（%d/2）" % _water_count
	_update_objective()


func _drop_water() -> void:
	var ball := _water_ball
	_water_ball = null
	if ball == null:
		return
	_water_count += 1
	_refresh_water_objective()
	var ground: float = _world.get_visual_height(ball.global_position.x, ball.global_position.z)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(ball, "global_position:y", ground + 0.2, 2.2)
	tw.tween_property(ball, "scale", Vector3(0.05, 0.05, 0.05), 2.6)
	await tw.finished
	if is_instance_valid(ball):
		ball.queue_free()
	print("取水：放下第 %d 坨" % _water_count)
	if _water_count >= 2 and not DialogueManager.is_busy():
		_water_active = false
		_set_water_prompt("")
		_start_dialogue_with(_npc_sheng, WATER_DONE_LINES)


## 调试跳关：每次先整体重置，再跳到指定关卡
## F1 起点 / F2 找地 / F4 石头关卡 / F5 过河完成 / F6 生 / F7 高塔
func _debug_jump(n: int) -> void:
	var quest := get_node_or_null("StoneQuest")
	if DialogueManager.is_busy():
		DialogueManager.stop_dialogue()
	if quest != null and quest.has_method("reset_quest"):
		quest.call("reset_quest")
	_stage = Stage.FIND_HUA
	_stone_quest_done = false
	_di_done = false
	_sheng_done = false
	_yu_started = false
	_objective_override = ""
	_set_di_visible(false)
	if _npc != null:
		_npc.visible = true
		_npc.start_following(null)

	match n:
		1:
			_player.global_position = _clamp_playable(SPAWN_POINT) + Vector3(0, 2.0, 0)
			if _npc != null:
				_npc.global_position = _hua_home
				_npc.start_following(null)
			_hud_hint.text = "DEBUG 起点"
		2:
			_stage = Stage.FIND_DI
			_set_di_visible(true)
			_player.global_position = Vector3(62.0, _world.get_spawn_height(62.0, -128.0) + 0.6, -128.0)
			_hud_hint.text = "DEBUG 找地"
		3:
			# 跳过数的关卡：目标直接到"寻找语"，人站到语附近
			_stone_quest_done = true
			_ruins_goal = true
			_shu_done = true
			_shu_met = true
			_water_count = 2
			_water_active = false
			_stage = Stage.FIND_YU
			_objective_override = "目标：寻找语"
			_show_yu_distance = true
			if _npc_sheng != null:
				_npc_sheng.visible = false
			if _npc_shu != null:
				_npc_shu.visible = false
			if _npc_yu != null:
				var yp := _npc_yu.global_position
				var yx := yp.x + 8.0
				var yz := yp.z + 10.0
				_player.global_position = Vector3(yx, _world.get_spawn_height(yx, yz) + 0.6, yz)
		4:
			_stage = Stage.FIND_DI
			_set_di_visible(true)
			if quest != null and quest.has_method("begin"):
				quest.call("begin")
			_player.global_position = Vector3(62.0, _world.get_spawn_height(62.0, -128.0) + 0.6, -128.0)
			_hud_hint.text = "DEBUG 石头关卡"
		5:
			_stone_quest_done = true
			_stage = Stage.FIND_YU
			_objective_override = "目标：沿着湖往前走"
			_hud_hint.text = "目标：沿着湖往前走"
		6:
			_stone_quest_done = true
			_stage = Stage.FIND_YU
			_objective_override = "目标：沿着湖往前走"
			_hud_hint.text = "DEBUG 生"
			# 直接传到"生"旁边 2.5 米，不管她在场景里被拖到哪
			if _npc_sheng != null:
				var sp := _npc_sheng.global_position
				var sx := sp.x + 2.5
				var sz := sp.z + 2.0
				_player.global_position = Vector3(sx, _world.get_spawn_height(sx, sz) + 0.6, sz)
				if _npc != null:
					_npc.global_position = Vector3(sp.x - 2.0, _world.get_visual_height(sp.x - 2.0, sp.z + 2.0), sp.z + 2.0)
					_npc.start_following(_player)
		7:
			_player.global_position = Vector3(89.0, _world.get_spawn_height(89.0, 50.0) + 0.6, 50.0)
			_hud_hint.text = "DEBUG 高塔/语"
		9:
			# 生的一切都结束（当她已经离开），直接站到数旁边
			_stone_quest_done = true
			_ruins_goal = true
			_water_count = 2
			_water_active = false
			_sheng_done = true
			_stage = Stage.ENDING
			_objective_override = "目标：前往废墟"
			_hud_hint.text = "DEBUG 数"
			if _npc_sheng != null:
				_npc_sheng.visible = false
				var l9 := _npc_sheng.get_node_or_null("NameLabel") as Node3D
				if l9 != null:
					l9.visible = false
			if _npc_shu != null:
				var np := _npc_shu.global_position
				var nx := np.x + 2.5
				var nz := np.z + 2.0
				_player.global_position = Vector3(nx, _world.get_spawn_height(nx, nz) + 0.6, nz)
		8:
			# 跳过生关卡：当作她已经离开，目标直接到"前往废墟"，人站在她的位置
			_stone_quest_done = true
			_ruins_goal = true
			_water_count = 2
			_water_active = false
			_stage = Stage.ENDING
			_objective_override = "目标：前往废墟"
			_hud_hint.text = "目标：前往废墟"
			if _npc_sheng != null:
				var sp2 := _npc_sheng.global_position
				_npc_sheng.visible = false
				var label8 := _npc_sheng.get_node_or_null("NameLabel") as Node3D
				if label8 != null:
					label8.visible = false
				_player.global_position = Vector3(sp2.x, _world.get_spawn_height(sp2.x, sp2.z) + 0.6, sp2.z)
	# 除了 F1，都把化放到物旁边并让她跟随；地和生的站位也一并摆好
	if n != 1 and _player != null:
		var side := _player.global_transform.basis.x.normalized()
		if _npc != null:
			var hua_pos := _player.global_position + side * 2.2
			hua_pos.y = _world.get_visual_height(hua_pos.x, hua_pos.z)
			_npc.global_position = hua_pos
			_npc.visible = true
			_npc.start_following(_player)
		if _npc_di != null and _npc_di.visible:
			var di_pos := _player.global_position + side * -2.2 + _player.global_position.direction_to(_npc_di.global_position) * 1.5
			di_pos.y = _world.get_visual_height(di_pos.x, di_pos.z)
			_npc_di.global_position = di_pos
	if _player != null:
		_player.velocity = Vector3.ZERO
		_update_camera(0.0, true)
	print("DEBUG 跳关 -> ", n)


## 取水关卡的提示（半透明小字）
func _setup_water_prompt() -> void:
	var hud := get_node_or_null("HUD")
	if hud == null:
		return
	var src := hud.get_node_or_null("Prompt") as PanelContainer
	if src == null:
		return
	var panel := src.duplicate() as PanelContainer
	panel.name = "WaterPrompt"
	panel.visible = false
	panel.offset_top = -196.0
	panel.offset_bottom = -160.0
	hud.add_child(panel)
	_water_panel = panel
	_water_prompt = panel.get_node_or_null("Margin/Label") as RichTextLabel


func _setup_debug_label() -> void:
	_debug_label = Label.new()
	_debug_label.position = Vector2(20, 130)
	_debug_label.add_theme_font_size_override("font_size", 18)
	_debug_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.55))
	_debug_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_debug_label.add_theme_constant_override("outline_size", 4)
	_debug_label.visible = false
	var hud := get_node_or_null("HUD")
	if hud != null:
		hud.add_child(_debug_label)


func _on_dialogue_started() -> void:
	_show_prompt(false, true)
	# 结局旁白阶段保持 BGM 原音量，不压低
	if not _ending_birdseye:
		_set_music_level(-21.0)


func _on_dialogue_finished() -> void:
	# 结局俯瞰阶段：不恢复镜头、不改变音量，保持俯瞰直到黑屏退出
	if _ending_birdseye:
		return
	if _intro_monologue:
		_intro_monologue = false
		_set_music_level(-13.0)
		_player.set_movement_enabled(true)
		if _mouse_was_captured:
			_set_mouse_captured(true)
		_hud_hint.show()
		_update_objective()
		return

	_set_music_level(-13.0)
	_player.set_movement_enabled(true)

	# 收尾：把正在说话的那个 NPC 恢复原样
	if _active_npc != null:
		_active_npc.process_mode = Node.PROCESS_MODE_INHERIT
		if _active_npc_label != null:
			_active_npc_label.visible = true
		_set_actor_visible(_active_npc_model, true)
		if _active_npc_ap != null:
			_active_npc_ap.play("idle")

	# 聊完谁，就把重生点刷新到谁旁边
	if _active_npc != null and _active_npc != _player:
		_respawn_point = _clamp_playable(_active_npc.global_position)

	# 按剧情顺序推进，一次只前进一格
	if _active_npc == _npc and _stage == Stage.FIND_HUA:
		_stage = Stage.FIND_DI
		_npc.start_following(_player)
		_set_di_visible(true)   # 会合之后"地"才登场
		_hud_hint.text = "目标：沿着河流往前走"
	elif _active_npc == _npc_di and _stage == Stage.FIND_DI:
		# 地要过河：先去找石头，过完河才继续
		var quest := get_node_or_null("StoneQuest")
		if quest != null and quest.has_method("begin"):
			if not quest.quest_finished.is_connected(_on_stone_quest_finished):
				quest.quest_finished.connect(_on_stone_quest_finished)
			quest.call("begin")
			_hud_hint.text = "目标：帮地找石头过河"
		else:
			_stage = Stage.FIND_YU
			_hud_hint.text = "目标：找到语"
	elif _active_npc == _npc_sheng:
		if _water_count >= 2:
			_sheng_depart()
		else:
			_water_active = true
			_objective_override = "目标：去湖边取水（0/2）"
			_hud_hint.text = "目标：帮生取水"
	elif _active_npc == _npc_yu and _stage == Stage.FIND_YU:
		_stage = Stage.ENDING
		_ending_pending = true
		_hud_hint.text = "结局"

	_set_actor_visible(_player_model, true)
	_set_actor_visible(_npc_model, true)
	_set_actor_visible(_npc_di_model, true)
	_set_actor_visible(_npc_sheng_model, true)
	_set_actor_visible(_npc_shu_model, true)
	for who in [_player, _npc, _npc_di]:
		var wap := _actor_anim_player(who)
		if wap != null:
			wap.process_mode = Node.PROCESS_MODE_INHERIT
	_update_camera(0.0, true)
	_camera.current = true
	_camera.make_current()
	if _mouse_was_captured:
		_set_mouse_captured(true)
	_hud_hint.show()
	if _in_range:
		_show_prompt(true)

	# 结局演出：她说完最后一句才开始
	if _ending_pending:
		_ending_pending = false
		_play_ending_cutscene()


# --------------------------------------------------------------------------
# 对话运镜 + 人物动作：谁说话，镜头就对谁的脸
# --------------------------------------------------------------------------

func _setup_dialogue_camera() -> void:
	_npc_ap = _npc.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_npc_model = _npc.get_node_or_null("Model") as Node3D
	_npc_di_model = _npc_di.get_node_or_null("Model") as Node3D
	_npc_sheng_model = _npc_sheng.get_node_or_null("Model") as Node3D
	_npc_shu_model = _npc_shu.get_node_or_null("Model") as Node3D
	_player_model = _player.get_node_or_null("ModelPivot") as Node3D
	if _npc_ap != null:
		_npc_ap.animation_finished.connect(_on_npc_anim_finished)
	_dialogue_cam = get_node_or_null("DialogueCamera") as Camera3D
	if _dialogue_cam == null:
		_dialogue_cam = Camera3D.new()
		_dialogue_cam.name = "DialogueCamera"
		_dialogue_cam.fov = 43.0
		_dialogue_cam.near = 0.05
		add_child(_dialogue_cam)
	_dialogue_cam.process_mode = Node.PROCESS_MODE_ALWAYS


func _set_actor_visible(node: Node3D, visible_state: bool) -> void:
	if node != null:
		node.visible = visible_state


## 说话人名字 → 场景里的角色节点
func _speaker_actor(speaker: String) -> Node3D:
	var s := speaker.strip_edges()
	if s.is_empty():
		return _active_npc if _active_npc != null else _npc
	if _npc != null and s == String(_npc.display_name):
		return _npc
	if _npc_di != null and s == String(_npc_di.display_name):
		return _npc_di
	if _npc_sheng != null and s == String(_npc_sheng.display_name):
		return _npc_sheng
	if _npc_shu != null and s == String(_npc_shu.display_name):
		return _npc_shu
	# 主角的各种叫法（这个游戏里主角叫"物"）
	for key in ["物", "林克", "主角", "玩家", "我", "你"]:
		if s == key or s.contains(key):
			return _player
	# 认不出来的名字：当成当前对话的 NPC
	return _active_npc if _active_npc != null else _npc


## 角色的"脸"位置（NPC 是 Q 版大头，眼睛约 0.92m；玩家是个球，取中心 0.88m）
## 取某个角色的模型节点（用来临时隐藏）
func _actor_model(actor: Node3D) -> Node3D:
	if actor == null:
		return null
	if actor == _player:
		return _player_model
	if actor == _npc:
		return _npc_model
	if actor == _npc_di:
		return _npc_di_model
	if actor == _npc_sheng:
		return _npc_sheng_model
	if actor == _npc_shu:
		return _npc_shu_model
	return actor.get_node_or_null("Model") as Node3D


## 某个点是否挡在"镜头 -> 说话人"这条线上（水平距离小于 r 就算挡）
func _point_on_camera_ray(p: Vector3, cam: Vector3, target: Vector3, r: float) -> bool:
	var a := Vector2(cam.x, cam.z)
	var b := Vector2(target.x, target.z)
	var q := Vector2(p.x, p.z)
	var ab := b - a
	var len2 := ab.length_squared()
	if len2 < 0.0001:
		return a.distance_to(q) < r
	var t := clampf((q - a).dot(ab) / len2, 0.0, 1.0)
	return (a + ab * t).distance_to(q) < r


func _face_point(actor: Node3D) -> Vector3:
	if actor == null:
		return Vector3.ZERO
	var h := 0.88 if actor == _player else 0.92
	return actor.global_position + Vector3(0, h, 0)


## 过肩机位：站在听者肩后，对着说话人的脸
func _frame_speaker(speaker: String, instant := false) -> void:
	# 结局旁白阶段：镜头固定在高空俯瞰，不要再拉回角色脸部
	if _ending_birdseye:
		return
	if _dialogue_cam == null:
		return
	var actor := _speaker_actor(speaker)
	var is_player := actor == _player
	# 说话人先转向听者，镜头才能拍到正脸（化跟随的时候朝向是走路方向，不转的话只能拍到侧脸）
	if actor != null and not is_player:
		var to_listener := _player.global_position - actor.global_position
		to_listener.y = 0.0
		if to_listener.length_squared() > 0.001:
			actor.rotation.y = atan2(to_listener.x, to_listener.z)
	var other: Node3D = _player if not is_player else (_active_npc if _active_npc != null else _npc)
	var look_at := _face_point(actor)
	var other_face := _face_point(other)

	var dir := look_at - other_face
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		dir = Vector3(0, 0, 1)
	dir = dir.normalized()
	var side := dir.cross(Vector3.UP).normalized()
	var back := -dir

	# 机位：永远站在"说话人正前方"——先算出他脸朝哪，再顺着这个方向往后退
	var fwd := Vector3.FORWARD
	if actor == _player:
		fwd = -actor.global_transform.basis.z      # 玩家模型朝 -Z
	else:
		fwd = actor.global_transform.basis.z       # NPC 模型朝 +Z
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		fwd = (other_face - look_at).normalized()
	fwd = fwd.normalized()
	# 镜头永远卡在说话人和听者之间，距离取间距的 55%（2~4.2 米）
	var gap := Vector2(look_at.x - other_face.x, look_at.z - other_face.z).length()
	var dist := clampf(gap * 0.55, 3, 4.2)
	var from := look_at + fwd * dist + Vector3(0, 0.30, 0)
	# 如果这个机位钻进别人脑袋里，就绕着说话人转一点，直到不挡为止
	# 机位永远在说话人正前方，不做任何绕行/侧偏
	from = look_at + fwd * dist + Vector3(0, 0.30, 0)
	# 只留说话的人：其他角色（物/化/地）在这句台词期间全部隐藏
	for who in [_player, _npc, _npc_di, _npc_sheng, _npc_shu]:
		if who == null:
			continue
		var wm := _actor_model(who)
		if wm == null:
			continue
		_set_actor_visible(wm, who == actor)
	_cam_target = look_at
	# 别钻到地下：用视觉地形高度（悬空草地的碰撞面比视觉低，用 get_height 会钻进地里）
	if _world != null:
		var gh: float = _world.get_visual_height(from.x, from.z)
		from.y = maxf(from.y, gh + 0.6)

	_cam_from = from
	_cam_target = look_at
	_dialogue_cam.current = true
	_dialogue_cam.global_position = from
	_dialogue_cam.look_at(look_at, Vector3.UP)


func _anim_for_text(text: String) -> String:
	for entry in ANIM_BY_TEXT:
		for key in entry["keys"]:
			if text.contains(str(key)):
				return str(entry["anim"])
	return ""


## 取某个角色的 AnimationPlayer（玩家在 ModelPivot 里，NPC 在各自的 glb 里）
func _actor_anim_player(actor: Node3D) -> AnimationPlayer:
	if actor == null:
		return null
	return actor.find_child("AnimationPlayer", true, false) as AnimationPlayer


## 让指定角色播某个动作；顺手把它的动画设成"暂停也继续跑"，对话中不会僵住
func _play_actor_anim(actor: Node3D, anim: String, blend := 0.2) -> void:
	if actor == null or anim.is_empty():
		return
	var ap := _actor_anim_player(actor)
	if ap == null or not ap.has_animation(anim):
		return
	ap.process_mode = Node.PROCESS_MODE_ALWAYS
	ap.speed_scale = 1.0
	ap.play(anim, blend)


func _play_npc_anim(anim: String) -> void:
	_play_actor_anim(_active_npc if _active_npc != null else _npc, anim, 0.15)


func _on_npc_anim_finished(anim_name: StringName) -> void:
	# 任何一次性动作播完都回到 idle（循环动画不会触发这个信号）
	var ap := _active_npc_ap if _active_npc_ap != null else _npc_ap
	if ap != null and anim_name != &"idle":
		ap.play("idle", 0.25)


func _on_line_changed(index: int) -> void:
	if index < 0 or index >= _active_lines.size():
		return
	var line: Dictionary = _active_lines[index]
	var speaker := str(line.get("speaker", ""))
	var actor := _speaker_actor(speaker)
	_frame_speaker(speaker)

	# 说话人：台词写的 anim > 关键词匹配 > 默认轻动作
	var anim := str(line.get("anim", ""))
	if anim.is_empty():
		anim = _anim_for_text(str(line.get("text", "")))
	if anim.is_empty():
		anim = DEFAULT_TALK_ANIM
	_play_actor_anim(actor, anim, 0.15)

	# 站在旁边的角色统一面向当前对话的 NPC，别侧着身子
	if _active_npc != null:
		for who in [_player, _npc, _npc_di]:
			# 说话人自己要面向听者（镜头才拍得到脸），其余的人面向当前 NPC
			if who != null and who != _active_npc and who != actor:
				_face_toward(who, _active_npc)

	# 另外两个（物 / 化 / 地）也别僵着，保持轻动作
	for other in [_player, _npc, _npc_di]:
		if other == null or other == actor:
			continue
		var oap := _actor_anim_player(other)
		if oap == null:
			continue
		var idle_anim := DEFAULT_TALK_ANIM if oap.has_animation(DEFAULT_TALK_ANIM) else "idle"
		if not oap.is_playing() or oap.current_animation != idle_anim:
			_play_actor_anim(other, idle_anim, 0.25)


func _update_objective() -> void:
	if _objective == null:
		return
	if DialogueManager.is_busy():
		return
	# 手动指定的目标优先，不然关卡还在 active 状态时会一直显示 "找大石头"
	if not _objective_override.is_empty():
		if _show_yu_distance and _npc_yu != null:
			var dyu := Vector2(
				_npc_yu.global_position.x - _player.global_position.x,
				_npc_yu.global_position.z - _player.global_position.z
			).length()
			_objective.text = "目标：寻找语   %d m" % roundi(dyu)
		else:
			_objective.text = _objective_override
		return
	var q := get_node_or_null("StoneQuest")
	if q != null and q.has_method("is_active") and q.call("is_active"):
		return
	match _stage:
		Stage.FIND_HUA:
			var distance := Vector2(
				_npc.global_position.x - _player.global_position.x,
				_npc.global_position.z - _player.global_position.z
			).length()
			_objective.text = "目标：找到化   %d m" % roundi(distance)
		Stage.FIND_DI:
			_objective.text = "目标：沿着河流往前走"
		Stage.FIND_YU:
			var dy := Vector2(
				_npc_yu.global_position.x - _player.global_position.x,
				_npc_yu.global_position.z - _player.global_position.z
			).length()
			_objective.text = "目标：找到语   %d m" % roundi(dy)
		Stage.ENDING:
			_objective.text = "目标：xxxx（结局待补）"


func _respawn() -> void:
	_player.velocity = Vector3.ZERO
	var spawn_pos := _clamp_playable(_respawn_point)
	_player.global_position = Vector3(
		spawn_pos.x,
		_world.get_spawn_height(spawn_pos.x, spawn_pos.z) + 0.2,
		spawn_pos.z
	)
	_player.rotation.y = _initial_yaw
	_player.camera_yaw = _initial_yaw
	_yaw = _initial_yaw
	_update_camera(0.0, true)


func _show_prompt(visible: bool, instant := false) -> void:
	if _prompt_tween and _prompt_tween.is_valid():
		_prompt_tween.kill()

	if visible:
		_prompt.show()
		_prompt_tween = create_tween()
		_prompt_tween.tween_property(_prompt, "modulate:a", 1.0, 0.18)
		return

	if instant:
		_prompt.modulate.a = 0.0
		_prompt.hide()
		return

	_prompt_tween = create_tween()
	_prompt_tween.tween_property(_prompt, "modulate:a", 0.0, 0.12)
	_prompt_tween.tween_callback(_prompt.hide)


# --------------------------------------------------------------------------
# 第三人称自由视角
# --------------------------------------------------------------------------

func _update_camera(delta: float, instant := false) -> void:
	_camera_rig.global_position = _player.global_position + Vector3(0, 1.55, 0)
	_camera_rig.rotation = Vector3(_pitch, _yaw, 0.0)

	var target_distance := _distance
	if not instant:
		var from := _camera_rig.global_position
		var to := _camera_rig.global_transform * Vector3(
			SHOULDER_OFFSET, 0, _distance
		)
		var query := PhysicsRayQueryParameters3D.create(
			from, to, 3, [_player.get_rid()]
		)
		query.collide_with_areas = false
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			target_distance = clampf(
				from.distance_to(hit["position"]) - 0.25, 0.8, _distance
			)

	if instant:
		_current_distance = target_distance
	else:
		_current_distance = lerpf(
			_current_distance, target_distance, 1.0 - exp(-14.0 * delta)
		)
	# 防钻地：镜头如果跑到地形/河岸里面，就把距离往回缩，直到高过地面
	var cam_local := Vector3(SHOULDER_OFFSET, 0, _current_distance)
	if _world != null:
		var guard := 0
		while guard < 10:
			var wpos: Vector3 = _camera_rig.global_transform * cam_local
			if wpos.y >= _world.get_height(wpos.x, wpos.z) + 0.45 or cam_local.z <= 0.8:
				break
			cam_local.z = maxf(0.8, cam_local.z - 0.45)
			guard += 1
	_camera.position = cam_local


func _look_enabled() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _can_use_mouse() -> bool:
	return DisplayServer.get_name() != "headless"


func _set_mouse_captured(capture: bool) -> void:
	if not _can_use_mouse():
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE


# --------------------------------------------------------------------------
# 截图流程
# --------------------------------------------------------------------------

func _capture_flow() -> void:
	await get_tree().create_timer(1.2).timeout
	await _take_screenshot("res://preview_3d_start.png")

	# 传送到 NPC 面前，拍提示与对话（正常游玩需要自己走过去）
	var near := _npc.global_position + Vector3(-2.6, 0, 1.2)
	_player.global_position = Vector3(
		near.x,
		_world.get_spawn_height(near.x, near.z),
		near.z
	)
	var to_npc := _npc.global_position - _player.global_position
	var facing_yaw := atan2(-to_npc.x, -to_npc.z)
	_player.rotation.y = facing_yaw
	# 镜头稍微侧一点，避免玩家的大头正好挡住 NPC
	_yaw = facing_yaw + deg_to_rad(28.0)
	_distance = 5.2
	await get_tree().create_timer(0.8).timeout
	await _take_screenshot("res://preview_3d_prompt.png")

	await _press_interact()
	await get_tree().create_timer(0.9).timeout
	await _take_screenshot("res://preview_3d_dialogue.png")

	await _skip_to(2)
	DialogueManager.advance()
	await get_tree().create_timer(0.6).timeout
	await _take_screenshot("res://preview_3d_choices.png")

	get_tree().quit()


func _press_interact() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.pressed = true
	Input.parse_input_event(event)
	await get_tree().create_timer(0.12, true).timeout

	var release := InputEventKey.new()
	release.physical_keycode = KEY_E
	release.pressed = false
	Input.parse_input_event(release)


func _skip_to(target_index: int) -> void:
	var guard := 0
	while DialogueManager.current_index < target_index and guard < 40:
		guard += 1
		DialogueManager.advance()
		await get_tree().create_timer(0.06, true).timeout


func _take_screenshot(path: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var err := image.save_png(path)
	print("screenshot -> ", path, " (error ", err, ")")


# --------------------------------------------------------------------------
# 结局演出（总长约 15 秒）：招手 → 转身背对 → 往前走 10 秒 → 镜头目送 → 淡出消失
# --------------------------------------------------------------------------

## 把对话相机搬到指定位置并对准某点
func _move_dialogue_cam(from: Vector3, look: Vector3, dur := 0.45) -> void:
	if _dialogue_cam == null:
		return
	_cam_target = look
	_cam_from = from
	_cam_target = look
	_dialogue_cam.current = true
	_dialogue_cam.global_position = from
	_dialogue_cam.look_at(look, Vector3.UP)
	if dur > 0.01:
		await get_tree().create_timer(dur).timeout


func _play_ending_cutscene() -> void:
	var yu := _npc_yu
	if yu == null:
		return
	_player.set_movement_enabled(false)
	_player.velocity = Vector3.ZERO
	_hud_hint.hide()
	_show_prompt(false, true)
	# 结局演出时把玩家模型藏起来，不然那个大球会挡在镜头前面
	_set_actor_visible(_player_model, false)
	# 关掉 NPC 的"自动面向玩家"，否则她一边走一边回头，看起来像倒退走
	yu.set_process(false)

	var to_player := _player.global_position - yu.global_position
	to_player.y = 0.0
	if to_player.length_squared() < 0.01:
		to_player = Vector3(0, 0, -1)
	to_player = to_player.normalized()
	var away := -to_player

	# 1) 招手（正面），2 秒
	var face := _face_point(yu)
	_play_actor_anim(yu, "wave", 0.2)
	_move_dialogue_cam(face + to_player * 4.2 + Vector3(0, 0.6, 0), face, 0.5)
	await get_tree().create_timer(2.0).timeout

	# 2) 转身，把后背留给他们，0.8 秒
	var away_yaw := atan2(away.x, away.z)
	var tw := create_tween()
	tw.tween_property(yu, "rotation:y", away_yaw, 0.8).set_trans(Tween.TRANS_SINE)
	await tw.finished

	# 3) 往前走 10 秒（关掉物理，手动贴地，速度约 1.4 m/s）
	_play_actor_anim(yu, "walk", 0.25)
	yu.set_physics_process(false)
	var start := yu.global_position
	var dest := start + away * 14.0
	var walk_tw := create_tween()
	walk_tw.tween_method(func(t: float) -> void:
		var p := start.lerp(dest, t)
		if _world != null:
			p.y = _world.get_visual_height(p.x, p.z)
		yu.global_position = p
	, 0.0, 1.0, 10.0)

	# 4) 1.2 秒后切到物和化目送（约 4 秒）
	await get_tree().create_timer(1.2).timeout
	var mid := _player.global_position + Vector3(0, 0.95, 0)
	if _npc != null and _npc.visible and _npc.global_position.distance_to(_player.global_position) < 10.0:
		mid = (mid + _npc.global_position + Vector3(0, 0.95, 0)) * 0.5
	_move_dialogue_cam(mid + to_player * 5.8 + Vector3(0, 0.4, 0), mid, 0.35)
	await get_tree().create_timer(4.0).timeout

	# 5) 镜头回到她的背影，还有一段路要走
	var face5 := _face_point(yu)
	_move_dialogue_cam(face5 + to_player * 7.0 + Vector3(0, 0.5, 0), face5, 0.35)
	await get_tree().create_timer(4.6).timeout

	# 6) 淡出 2.3 秒
	var meshes := yu.find_children("*", "MeshInstance3D", true, false)
	var fade := create_tween().set_parallel(true)
	for m in meshes:
		var mi := m as MeshInstance3D
		if mi != null:
			fade.tween_property(mi, "transparency", 1.0, 2.3)
	var label := yu.get_node_or_null("NameLabel") as Node3D
	if label != null:
		fade.tween_property(label, "transparency", 1.0, 1.6)
	await fade.finished
	yu.visible = false

	# 语消失之后：镜头给化 → 化抬头 → 看太阳 → 缓缓升空 → 固定俯瞰，不再回到角色身上
	await get_tree().create_timer(0.8).timeout
	var hua_face := _face_point(_npc) if _npc != null else _face_point(_player)
	if _npc != null:
		var side_dir := Vector3(0.6, 0.0, 0.8).normalized()
		_move_dialogue_cam(hua_face + side_dir * 3.4 + Vector3(0, 0.35, 0), hua_face, 0.6)
		# 化缓缓抬头，镜头一直对着他的脸
		var model := _npc.get_node_or_null("Model") as Node3D
		if model != null:
			var t0 := 0.0
			while t0 < 2.6:
				t0 += get_process_delta_time()
				var k := clampf(t0 / 2.6, 0.0, 1.0)
				model.rotation.x = lerpf(0.0, -0.30, ease(k, 0.5))
				_cam_target = model.global_transform * Vector3(0.0, 1.05, 0.0)
				await get_tree().process_frame
		else:
			await get_tree().create_timer(2.6).timeout

	# 镜头转向太阳
	var sun_dir := Vector3(0.45, 0.62, 0.64).normalized()
	_move_dialogue_cam(hua_face + sun_dir * 2.0 + Vector3(0, 1.2, 0), hua_face + sun_dir * 260.0, 1.6)
	await get_tree().create_timer(2.2).timeout

	# 镜头缓缓上升（位置和目标一起插值），升到高空后固定，不再回到角色
	_ending_birdseye = true
	var start_pos := _dialogue_cam.global_position
	var start_target := _cam_target
	var end_pos := Vector3(30.0, 135.0, 55.0)
	var end_target := Vector3(0.0, 0.0, -70.0)
	var rise_t := 0.0
	while rise_t < 7.0:
		rise_t += get_process_delta_time()
		var k2 := clampf(rise_t / 7.0, 0.0, 1.0)
		var e2 := ease(k2, 0.35)
		_dialogue_cam.global_position = start_pos.lerp(end_pos, e2)
		_cam_from = _dialogue_cam.global_position
		_cam_target = start_target.lerp(end_target, e2)
		await get_tree().process_frame

	# 旁白（没有发言人）—— 镜头固定不动
	if _npc != null:
		_start_dialogue_with(_npc, ENDING_NARRATION)
		await DialogueManager.dialogue_finished

	# 旁白结束后：画面慢慢变黑，自动关闭游戏
	await _fade_out_and_quit()
