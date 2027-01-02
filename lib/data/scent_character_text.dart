import '../core/i18n.dart';
import 'diary_place.dart';
import 'models.dart';
import 'notes.dart';
import 'scent_character.dart';

/// 한국어 · 영어 · 일본어 문구 한 벌.
typedef L3 = (String ko, String en, String ja);

String trOf(L3 text) => tr(text.$1, text.$2, text.$3);

const kCharacterNames = <ScentCharacter, L3>{
  ScentCharacter.blanket: ('이불 속 단골손님', 'The Blanket Regular', 'ふとんの中の常連さん'),
  ScentCharacter.scarf: ('걸어 다니는 목도리', 'The Walking Scarf', '歩くマフラー'),
  ScentCharacter.nightExplorer: ('밤 11시의 향 탐험가', 'The 11 P.M. Explorer', '夜11時の香り探検家'),
  ScentCharacter.coat: ('주머니 많은 코트', 'The Coat of Many Pockets', 'ポケットだらけのコート'),
  ScentCharacter.whiteTee: ('갓 마른 흰 티셔츠', 'The Fresh White Tee', '洗いたての白Tシャツ'),
  ScentCharacter.lemon: ('약속 10분 전 레몬', 'The Last-Minute Lemon', '約束10分前のレモン'),
  ScentCharacter.wanderer: ('창문 여는 산책가', 'The Open-Window Wanderer', '窓を開けるお散歩好き'),
  ScentCharacter.playlist: ('움직이는 플레이리스트', 'The Human Playlist', '動くプレイリスト'),
};

/// 캐릭터를 소개하는 두 줄. 같은 캐릭터를 다시 만날 때마다 다음 문장으로 넘어갑니다.
const kCharacterSayings = <ScentCharacter, List<L3>>{
  ScentCharacter.blanket: [
    (
      '새 향수를 사도 결국 그 병이에요.\n이불도 향도 내 것이 최고니까요.',
      'New bottles come and go.\nIt’s always this one, under this blanket.',
      '新しい香水を買っても、結局あの1本。\nふとんも香りも、自分のがいちばん。',
    ),
    (
      '약속이 취소되면 살짝 웃어요.\n늘 쓰던 향을 한 번 더 뿌리고요.',
      'Plans got canceled? A tiny smile,\nthen one more spray of the usual.',
      '約束がなくなると、ちょっとうれしい。\nいつもの香りをもうひと吹き。',
    ),
    (
      '베개도 이 향을 외웠어요.\n이제 없으면 베개가 먼저 찾아요.',
      'Even the pillow knows this scent.\nIt starts asking when it’s gone.',
      'まくらがもう香りを覚えました。\nないと先に探しはじめます。',
    ),
  ],
  ScentCharacter.scarf: [
    (
      '문이 열리기도 전에 누군지 알아요.\n향이 먼저 도착해 손을 흔들거든요.',
      'People know who it is before the door opens.\nThe scent gets there first and waves.',
      'ドアが開く前に、だれだか分かります。\n香りが先に着いて手を振るので。',
    ),
    (
      '헤어진 뒤에도 향은 조금 남아요.\n다들 난로 곁에 있다 온 줄 알아요.',
      'After goodbye, the scent stays a little.\nEveryone swears there was a fireplace.',
      '別れたあとも、香りが少し残ります。\nみんな暖炉のそばにいた気分です。',
    ),
    (
      '만나면 다들 반 걸음씩 다가와요.\n추워서라고 하지만 향 때문이에요.',
      'Friends always lean in half a step.\nThey blame the cold. It’s the scent.',
      '会うとみんな半歩近づいてきます。\n寒いからと言うけれど、香りのせい。',
    ),
  ],
  ScentCharacter.nightExplorer: [
    (
      '누웠다가 다시 일어나요.\n오늘 밤 향을 아직 못 골랐거든요.',
      'Lies down, then gets up again.\nTonight’s scent isn’t chosen yet.',
      '横になって、また起き上がります。\n今夜の香りがまだ決まっていないので。',
    ),
    (
      '“하나만 더 맡고 자야지.”\n그 말을 세 번째 하는 중이에요.',
      '“Just one more sniff, then bed.”\nThat was the third time.',
      '「あと1本だけ試したら寝よう」\nそう言うのは、もう3回目です。',
    ),
    (
      '꿈보다 향을 먼저 골라요.\n어떤 밤은 숲, 어떤 밤은 코코아예요.',
      'Picks a scent before picking a dream.\nSome nights a forest, some nights cocoa.',
      '夢より先に香りを選びます。\n森の夜もあれば、ココアの夜も。',
    ),
  ],
  ScentCharacter.coat: [
    (
      '만날 때마다 다른 향이 나와요.\n다음 주머니는 본인도 몰라요.',
      'A different scent every time you meet.\nThe next pocket is a surprise to all.',
      '会うたびに違う香りが出てきます。\n次のポケットは本人も知りません。',
    ),
    (
      '“그 향 뭐예요?”의 답이 매번 달라요.\n거짓말이 아니라 주머니가 많아서예요.',
      '“What are you wearing?” has many answers.\nNo lies here. Just a lot of pockets.',
      '「何の香り？」の答えが毎回違います。\nうそではなく、ポケットが多いだけ。',
    ),
    (
      '겨울 모임엔 꼭 불러야 해요.\n주머니마다 다른 온기가 들어 있어요.',
      'Always invite this one to winter parties.\nEvery pocket holds a new kind of warm.',
      '冬の集まりには必ず呼びたい人。\nポケットごとに違うぬくもりです。',
    ),
  ],
  ScentCharacter.whiteTee: [
    (
      '샤워 뒤엔 무조건 그 향.\n고민이 없어 하루가 3분 길어요.',
      'After a shower, always that one.\nNo decisions, three extra minutes a day.',
      'シャワーのあとは、必ずあの香り。\n迷わないから1日が3分長い。',
    ),
    (
      '특별히 꾸민 건 없다는데\n다들 뭐 썼냐고 물어봐요.',
      '“I didn’t do anything special.”\nEveryone still asks what it is.',
      '「特別なことはしてないよ」\nそれでもみんなに聞かれます。',
    ),
    (
      '옷장도 향수장도 단정해요.\n비결은 같은 걸 또 사는 거예요.',
      'Tidy closet, tidy scent shelf.\nThe secret: buying the same one again.',
      'クローゼットも香水棚もすっきり。\n秘訣は同じものをまた買うこと。',
    ),
  ],
  ScentCharacter.lemon: [
    (
      '머리는 덜 말라도 향은 완벽해요.\n첫인상은 늘 같은 병이 맡아요.',
      'Hair still damp, scent already perfect.\nOne bottle handles every first impression.',
      '髪は半乾きでも、香りは完ぺき。\n第一印象はいつも同じ1本の担当です。',
    ),
    (
      '신발을 신으며 두 번 뿌려요.\n엘리베이터가 오기 전에 끝나요.',
      'Two sprays while putting on shoes.\nDone before the elevator comes.',
      '靴をはきながら2プッシュ。\nエレベーターが来る前に終わります。',
    ),
    (
      '“거의 다 왔어!”는 아직 현관이에요.\n향은 벌써 도착한 것 같지만요.',
      '“Almost there!” means still at the door.\nThe scent, though, is on its way.',
      '「もうすぐ着く！」は、まだ玄関です。\n香りはもう着いていそうですが。',
    ),
  ],
  ScentCharacter.wanderer: [
    (
      '어제는 풀잎, 오늘은 무화과.\n집에서도 매일 다른 동네를 걸어요.',
      'Yesterday grass, today fig.\nA new neighborhood daily, without leaving home.',
      'きのうは若葉、きょうはいちじく。\n家にいても毎日違う町を歩きます。',
    ),
    (
      '창문을 열고 향을 하나 골라요.\n그걸로 오늘의 산책은 끝이에요.',
      'Opens a window, picks a scent.\nThat counts as today’s walk.',
      '窓を開けて、香りをひとつ選ぶ。\nこれで今日の散歩はおしまい。',
    ),
    (
      '지도는 없고 시향지만 많아요.\n길을 잃어도 기분은 좋아요.',
      'No map, just a pile of scent strips.\nGetting lost still feels nice.',
      '地図はないのに試香紙はたくさん。\n道に迷っても気分は上々です。',
    ),
  ],
  ScentCharacter.playlist: [
    (
      '약속마다 선곡이 달라요.\n“오늘은 무슨 향?”이 첫인사예요.',
      'A new track for every plan.\n“What’s today’s scent?” is how friends say hi.',
      '約束ごとに選曲が変わります。\n「今日は何の香り？」があいさつ代わり。',
    ),
    (
      '같은 향으로 두 번 만나면\n그날은 앙코르예요.',
      'If you meet the same scent twice,\nthat’s an encore.',
      '同じ香りに2回会えたら、\nその日はアンコールです。',
    ),
    (
      '옷보다 향을 먼저 골라요.\n그날의 첫 곡이니까요.',
      'Picks the scent before the outfit.\nIt’s the first track of the day.',
      '服より先に香りを選びます。\n1日の1曲目ですから。',
    ),
  ],
};

/// 성격 소개(PRO).
const kCharacterTraits = <ScentCharacter, List<L3>>{
  ScentCharacter.blanket: [
    (
      '한번 마음에 들면 오래 가요. 사람도 향도 천천히 고르고 오래 곁에 둬요.',
      'Once you like something, you stay. People and scents both: slow to choose, long to keep.',
      '一度気に入ると長いタイプ。人も香りも、ゆっくり選んで長くそばに置きます。',
    ),
    (
      '새로운 걸 싫어하는 게 아니에요. 이미 좋은 걸 찾았을 뿐이에요.',
      'You don’t dislike new things. You just already found the good one.',
      '新しいものが苦手なのではなく、もういいものを見つけただけ。',
    ),
    (
      '기운이 빠진 날엔 이불 속 30분이면 다시 충전돼요.',
      'On a low day, thirty minutes under a blanket brings you back.',
      '元気がない日は、ふとんで30分あれば\u200B充電できます。',
    ),
  ],
  ScentCharacter.scarf: [
    (
      '먼저 인사하고 오래 듣는 편이에요. 같이 있으면 말이 줄어도 어색하지 않아요.',
      'You say hi first and listen longest. Silence next to you is never awkward.',
      '先にあいさつして、長く話を聞く人。黙っていても気まずくなりません。',
    ),
    (
      '“이 향 맡으면 네 생각이 나”라는 말을 들어 봤을 거예요.',
      'Someone has probably told you a scent reminds them of you.',
      '「この香りであなたを思い出す」と言われたことが\u200Bあるはず。',
    ),
    (
      '약속 장소는 남에게 맡겨도 향만은 양보하지 않아요.',
      'You’ll let others pick the place, but never the perfume.',
      'お店選びは任せても、香りだけは\u200Bゆずりません。',
    ),
  ],
  ScentCharacter.nightExplorer: [
    (
      '낮에는 조용한데 밤이 되면 호기심이 깨어나요.',
      'Quiet by day. Curiosity clocks in at night.',
      '昼は静かなのに、夜になると好奇心が目を覚まします。',
    ),
    (
      '‘하나만 더’가 입버릇이에요. 책도 영상도 향도 그래요.',
      '“Just one more” is your motto for books, videos and perfume.',
      '口ぐせは「あとひとつだけ」。本も動画も香りもそう。',
    ),
    ('혼자 있는 시간을 제일 재미있게 쓰는 사람이에요.', 'Nobody has more fun alone than you.', 'ひとりの時間をいちばん楽しく使える人です。'),
  ],
  ScentCharacter.coat: [
    (
      '모임마다 조금씩 다른 모습이 나와요. 전부 진짜 당신이에요.',
      'A slightly different you shows up at every gathering. All of them are real.',
      '集まりごとに少しずつ違う顔が出ます。どれも本物です。',
    ),
    (
      '친구의 고민마다 어울리는 향을 하나씩 꺼내줘요.',
      'You have a scent ready for every friend’s problem.',
      '友だちの悩みに合う香りを、ひとつずつ\u200B取り出してくれます。',
    ),
    (
      '가방이 왜 무겁냐고 물으면 대답이 길어져요.',
      'Ask why your bag is so heavy and the answer takes a while.',
      'かばんが重い理由を聞かれると、答えが長くなります。',
    ),
  ],
  ScentCharacter.whiteTee: [
    (
      '복잡한 일은 단순하게 만들고, 단순한 일은 오래 해요.',
      'You make complicated things simple and keep simple things going.',
      'ややこしいことは単純に、単純なことは長く続けます。',
    ),
    (
      '꾸민 티가 안 나는데 정돈돼 보여요. 제일 어려운 걸 해내는 중이에요.',
      'Effortless but put together. That’s the hard part, and you do it.',
      'がんばって見えないのに整っている。いちばん難しいことが\u200Bできています。',
    ),
    (
      '아침 순서가 정해져 있어요. 하나라도 빠지면 하루가 간지러워요.',
      'Your morning has a set order. Skip a step and the whole day itches.',
      '朝の順番が決まっていて、ひとつ抜けると1日むずむずします。',
    ),
  ],
  ScentCharacter.lemon: [
    (
      '시작이 빠르고 끝도 깔끔해요. 인사도 결정도 시원해요.',
      'Quick to start, clean to finish. Hellos and decisions both come easy.',
      '始まりが早くて、終わりもすっきり。あいさつも決断もさわやかです。',
    ),
    (
      '늦을 것 같아도 향은 절대 건너뛰지 않아요.',
      'Even when running late, you never skip the scent.',
      '遅れそうでも、香りだけは絶対に省きません。',
    ),
    (
      '처음 만난 사람이 ‘밝은 사람’으로 기억해요.',
      'People you’ve just met remember you as the bright one.',
      '初対面の人には「明るい人」として覚えられます。',
    ),
  ],
  ScentCharacter.wanderer: [
    (
      '계획보다 기분을 따라가요. 그런데 이상하게 늘 좋은 데 도착해요.',
      'You follow moods, not plans, and somehow always end up somewhere nice.',
      '計画より\u200B気分についていきます。なのに、いつもいい場所に着きます。',
    ),
    (
      '작은 변화를 잘 알아채요. 바람이 바뀌면 제일 먼저 알아요.',
      'You notice small changes. When the wind turns, you know first.',
      '小さな変化によく気づく人。風が変わると最初に分かります。',
    ),
    (
      '혼자 걷는 걸 좋아하지만, 돌아오면 할 이야기가 많아요.',
      'You like walking alone, and you come back with stories.',
      'ひとりで歩くのが好き。でも帰ると話したいことがたくさん。',
    ),
  ],
  ScentCharacter.playlist: [
    ('어디에 가도 그 자리의 분위기를 금방 읽어요.', 'You read any room in seconds.', 'どこに行っても、その場の空気をすぐに読みます。'),
    (
      '추천을 받으면 바로 해 보고, 후기도 꼭 남겨요.',
      'Give you a tip and you’ll try it today, then report back.',
      'すすめられたらすぐ試して、感想も必ず伝えます。',
    ),
    (
      '지루한 건 못 참지만, 사람은 오래 만나요.',
      'You can’t stand boring, but you keep friends for years.',
      '退屈は苦手。でも、人とは長くつき合います。',
    ),
  ],
};

/// 잘 맞는 캐릭터와의 사이(PRO). 열쇠는 나의 캐릭터입니다.
const kCharacterMatchLines = <ScentCharacter, L3>{
  ScentCharacter.blanket: (
    '당신이 잠든 사이 새 향을 골라 놓는 친구예요. 아침엔 둘 다 만족해요.',
    'While you sleep, they pick out a new scent. By morning you’re both happy.',
    'あなたが眠るあいだに新しい香りを選んでくれる友だち。朝には2人とも満足です。',
  ),
  ScentCharacter.nightExplorer: (
    '끝없이 고르는 당신에게 “그게 제일 좋아”라고 말해 주는 친구예요.',
    'When you can’t stop choosing, they say “that one’s the best” and mean it.',
    '選びつづけるあなたに「それがいちばん」と言ってくれる友だちです。',
  ),
  ScentCharacter.scarf: (
    '같이 걸으면 겨울이 짧아져요. 목도리는 하나, 주머니는 여러 개니까요.',
    'Winter gets shorter when you walk together: one scarf, plenty of pockets.',
    '一緒に歩くと冬が短くなります。マフラーは1本、ポケットはたくさん。',
  ),
  ScentCharacter.coat: (
    '주머니를 다 뒤져도 없던 포근함을 늘 목에 두르고 와요.',
    'The one warmth you can’t find in any pocket, they wear around their neck.',
    'どのポケットにもなかったぬくもりを、いつも首に巻いて来てくれます。',
  ),
  ScentCharacter.whiteTee: (
    '당신이 고민 없이 나오면, 어디로 걸을지는 이 친구가 정해 줘요.',
    'You show up ready with no fuss. They decide where to walk.',
    'あなたが迷わず出てきたら、どこを歩くかはこの友だちが決めてくれます。',
  ),
  ScentCharacter.wanderer: (
    '온 동네를 돌고 와도 늘 같은 향으로 반겨 주는 친구예요.',
    'However far you wander, they welcome you back with the same scent.',
    '町をひとまわりして帰っても、いつもの香りで迎えてくれる友だちです。',
  ),
  ScentCharacter.lemon: (
    '당신은 시간을 맞추고, 이 친구는 분위기를 맞춰요.',
    'You keep the time. They set the mood.',
    'あなたは時間を合わせ、この友だちは空気を合わせます。',
  ),
  ScentCharacter.playlist: (
    '선곡이 아무리 바뀌어도 약속 시간은 이 친구가 지켜 줘요.',
    'However often you change the track, they keep you on schedule.',
    '選曲がどれだけ変わっても、約束の時間はこの友だちが守ってくれます。',
  ),
};

/// 상극 캐릭터와의 사이(PRO). 놀리되 나쁘게 말하지 않습니다.
const kCharacterOppositeLines = <ScentCharacter, L3>{
  ScentCharacter.blanket: (
    '당신이 이불을 덮을 때 이 친구는 신발을 신어요. 그래도 서로의 향은 궁금해해요.',
    'You pull up the blanket as they put on their shoes. Still curious about each other’s scent.',
    'あなたがふとんをかぶるころ、この人は靴をはきます。それでも香りはお互い気になるはず。',
  ),
  ScentCharacter.playlist: (
    '오늘의 향을 물으면 대답이 늘 “어제 그거”예요.',
    'Ask about today’s scent and the answer is always “same as yesterday.”',
    '今日の香りを聞くと、答えはいつも「きのうと同じ」。',
  ),
  ScentCharacter.scarf: (
    '당신은 문을 꼭 닫고, 이 친구는 창문을 활짝 열어요.',
    'You shut the door tight. They throw the windows open.',
    'あなたはドアをしっかり閉め、この人は窓を全開にします。',
  ),
  ScentCharacter.wanderer: (
    '창문을 열어 두면 목도리를 더 단단히 매고 들어와요.',
    'Leave a window open and they just wrap the scarf tighter.',
    '窓を開けておくと、マフラーをきつく巻いて入ってきます。',
  ),
  ScentCharacter.nightExplorer: (
    '당신이 향을 고르는 사이, 이 친구는 벌써 약속 장소에 도착했어요.',
    'While you’re still choosing a scent, they’ve already arrived.',
    'あなたが香りを選んでいるあいだに、この人はもう待ち合わせ場所に着いています。',
  ),
  ScentCharacter.lemon: (
    '10분 전에 전화하면 아직도 세 번째 향을 맡고 있어요.',
    'Call ten minutes before and they’re still on their third sniff.',
    '10分前に電話すると、まだ3本目の香りを試しています。',
  ),
  ScentCharacter.coat: (
    '주머니를 자랑했더니 “난 주머니 없는 게 좋아”라고 해요.',
    'You show off your pockets. They say, “I like it without.”',
    'ポケットを自慢したら「ポケットはないほうが好き」と言われました。',
  ),
  ScentCharacter.whiteTee: (
    '하나면 충분한 당신 앞에서 주머니 일곱 개를 꺼내 보여요.',
    'One is enough for you. They turn out seven pockets to show you.',
    'ひとつで十分なあなたの前で、ポケットを7つも広げて見せます。',
  ),
};

/// 바로 전 캐릭터와 견준 한 줄(PRO).
const L3 kChangeSame = (
  '또 같은 캐릭터예요. 이쯤 되면 본명이에요.',
  'Same character again. At this point it’s your real name.',
  'また同じキャラです。もう本名かもしれません。',
);
const L3 kChangeToWarm = (
  '창문을 닫고 담요를 꺼낸 달이었어요.',
  'You closed the window and got the blanket out.',
  '窓を閉めて、毛布を出した月でした。',
);
const L3 kChangeToFresh = (
  '담요를 개고 창문을 활짝 연 달이었어요.',
  'You folded the blanket and opened the window.',
  '毛布をたたんで、窓を開けた月でした。',
);
const L3 kChangeToRegular = (
  '여기저기 다니다 한 병에 자리를 잡았어요.',
  'After all that wandering, you settled on one bottle.',
  'あちこち回って、1本に落ち着きました。',
);
const L3 kChangeToExplorer = (
  '한 병만 고르더니 향수장을 다 열었어요.',
  'From one bottle to every door of the cabinet.',
  'いつもの1本から、香水棚をぜんぶ開けました。',
);
const L3 kChangeToMe = (
  '약속보다 나를 먼저 챙긴 달이었어요.',
  'This time, you came before the plans.',
  '約束より自分を大事にした月でした。',
);
const L3 kChangeToMeeting = (
  '혼자 즐기던 향을 밖으로 데리고 나갔어요.',
  'You took your private scent out to meet people.',
  'ひとりで楽しんでいた香りを、外へ連れ出しました。',
);

/// 소개 글의 그림을 고르는 노트 갈래.
enum CharacterNoteGroup {
  juicy,
  flower,
  leaf,
  wood,
  sweet,
  spice,
  soft;

  static CharacterNoteGroup of(NoteKind kind) => switch (kind) {
    NoteKind.citrus || NoteKind.fruity => juicy,
    NoteKind.floral => flower,
    NoteKind.green || NoteKind.herbal || NoteKind.aquatic => leaf,
    NoteKind.woody || NoteKind.smoky || NoteKind.leather => wood,
    NoteKind.sweet => sweet,
    NoteKind.amber || NoteKind.spicy => spice,
    NoteKind.musk || NoteKind.other => soft,
  };
}

/// 소개 글의 그림을 고르는 장소·때 갈래.
enum CharacterSpot {
  cafe,
  dining,
  culture,
  outdoors,
  work,
  home,
  wash,
  out,
  date;

  static CharacterSpot ofPlace(DiaryPlace place) => switch (place) {
    DiaryPlace.cafe => cafe,
    DiaryPlace.restaurant || DiaryPlace.hotel => dining,
    DiaryPlace.gallery || DiaryPlace.theater || DiaryPlace.bookstore => culture,
    DiaryPlace.park ||
    DiaryPlace.blossom ||
    DiaryPlace.sea ||
    DiaryPlace.hanRiver ||
    DiaryPlace.stadium => outdoors,
    DiaryPlace.office => work,
    DiaryPlace.myRoom || DiaryPlace.bedroom => home,
    DiaryPlace.bathroom || DiaryPlace.gym => wash,
    DiaryPlace.mall ||
    DiaryPlace.travel ||
    DiaryPlace.entrance ||
    DiaryPlace.dressRoom ||
    DiaryPlace.vanity => out,
  };

  static CharacterSpot ofOccasion(Occasion occasion) => switch (occasion) {
    Occasion.beforeWork => work,
    Occasion.goingOut => out,
    Occasion.afterShower || Occasion.afterWorkout => wash,
    Occasion.beforeDate => date,
    Occasion.bedtime || Occasion.custom => home,
  };
}

/// 자주 간 곳. '…자주 뿌리고 [카페에 자주 간] 당신은'.
const kCharacterPlaceClauses = <DiaryPlace, L3>{
  DiaryPlace.myRoom: ('집에 오래 머문', 'love a day at home', '家でゆっくり過ごす'),
  DiaryPlace.cafe: ('카페에 자주 간', 'keep turning up at cafés', 'カフェによく行く'),
  DiaryPlace.park: ('공원에 자주 간', 'keep going back to the park', '公園によく行く'),
  DiaryPlace.stadium: ('야구장에 자주 간', 'keep going to the ballpark', '野球場によく行く'),
  DiaryPlace.office: ('일터에서도 향을 챙긴', 'take it to work or school', '仕事や学校にも連れていく'),
  DiaryPlace.gallery: ('전시회에 자주 간', 'love a good exhibition', '展覧会によく行く'),
  DiaryPlace.restaurant: ('레스토랑에 자주 간', 'often eat out', 'レストランによく行く'),
  DiaryPlace.mall: ('쇼핑하러 자주 나선', 'often go shopping', '買い物によく出かける'),
  DiaryPlace.sea: ('바다에 자주 간', 'keep heading for the sea', '海によく行く'),
  DiaryPlace.bookstore: ('책 있는 곳에 자주 간', 'linger wherever there are books', '本のある場所によく行く'),
  DiaryPlace.blossom: ('벚꽃길을 자주 걸은', 'keep walking under cherry blossoms', '桜並木をよく歩く'),
  DiaryPlace.hanRiver: ('밤의 강변에 자주 간', 'love the riverside at night', '夜の川辺によく行く'),
  DiaryPlace.hotel: ('호텔 라운지에 자주 간', 'have a soft spot for hotel lounges', 'ホテルのラウンジによく行く'),
  DiaryPlace.travel: ('낯선 거리를 자주 걸은', 'love walking unfamiliar streets', '知らない街をよく歩く'),
  DiaryPlace.theater: ('공연장에 자주 간', 'love a night at the theater', '劇場によく行く'),
  DiaryPlace.bedroom: ('침실에 오래 머문', 'love a slow night in', '寝室でゆっくり過ごす'),
  DiaryPlace.bathroom: ('욕실에 오래 머문', 'love a long bath', 'お風呂の時間が好きな'),
  DiaryPlace.gym: ('운동하러 자주 간', 'keep showing up at the gym', 'ジムによく行く'),
  DiaryPlace.entrance: ('현관에서 향을 챙긴', 'spray on your way out', '玄関で香りをまとう'),
  DiaryPlace.dressRoom: ('옷과 향을 함께 고른', 'match your scent to your outfit', '服と香りを一緒に選ぶ'),
  DiaryPlace.vanity: ('거울 앞에서 향을 챙긴', 'spray in front of the mirror', '鏡の前で香りをまとう'),
};

/// 장소를 적지 않았을 때: 자주 뿌린 때.
const kCharacterOccasionClauses = <Occasion, L3>{
  Occasion.beforeWork: ('출근길에 향을 챙긴', 'spray before work', '出勤前に香りをまとう'),
  Occasion.goingOut: ('나가는 길에 향을 챙긴', 'spray before heading out', '出かける前に香りをまとう'),
  Occasion.afterShower: ('샤워 뒤에 향을 챙긴', 'spray right after a shower', 'シャワーのあとに香りをまとう'),
  Occasion.afterWorkout: ('운동 뒤에 향을 챙긴', 'spray after a workout', '運動のあとに香りをまとう'),
  Occasion.beforeDate: ('약속 전에 향을 챙긴', 'spray before meeting someone', '約束の前に香りをまとう'),
  Occasion.bedtime: ('잠들기 전에 향을 챙긴', 'spray before bed', '寝る前に香りをまとう'),
  Occasion.custom: ('틈날 때마다 향을 챙긴', 'spray whenever you like', '気が向くと香りをまとう'),
};

/// 소개 글의 그림. {n}은 노트 이름. 한국어·일본어는 '…하는' 꼴, 영어는 'the calm type who …' 뒤에 붙는 꼴입니다.
const kCharacterImages = <CharacterSpot, Map<CharacterNoteGroup, L3>>{
  CharacterSpot.cafe: {
    CharacterNoteGroup.juicy: ('톡 쏘는 {n} 에이드를 마시는', 'orders a fizzy {n} soda', 'しゅわしゅわの{n}ソーダを飲む'),
    CharacterNoteGroup.flower: (
      '꽃이 놓인 창가 자리를 먼저 찾는',
      'heads straight for the window seat with flowers',
      '花のある窓際の席をまっすぐ目指す',
    ),
    CharacterNoteGroup.leaf: (
      '얼음 소리 나는 아이스티를 마시는',
      'orders iced tea just to hear the ice',
      '氷の音がするアイスティーを飲む',
    ),
    CharacterNoteGroup.wood: (
      '구석 원목 테이블에서 진한 커피를 마시는',
      'drinks dark coffee at the corner table',
      'すみの木のテーブルで濃いコーヒーを飲む',
    ),
    CharacterNoteGroup.sweet: ('달콤한 {n} 라떼를 마시는', 'sips a sweet {n} latte', '甘い{n}ラテを飲む'),
    CharacterNoteGroup.spice: (
      '시나몬 가루를 한 번 더 뿌려 달라는',
      'asks for extra cinnamon on top',
      'シナモンを多めに頼む',
    ),
    CharacterNoteGroup.soft: (
      '우유 거품부터 천천히 떠먹는',
      'eats the milk foam first, slowly',
      'ミルクの泡からゆっくり味わう',
    ),
  },
  CharacterSpot.dining: {
    CharacterNoteGroup.juicy: ('메뉴판에서 디저트를 먼저 보는', 'reads the dessert menu first', 'メニューはデザートから見る'),
    CharacterNoteGroup.flower: (
      '사진이 잘 나오는 자리를 귀신같이 찾는',
      'always finds the most photogenic table',
      '写真映えする席をすぐ見つける',
    ),
    CharacterNoteGroup.leaf: (
      '진한 메뉴 사이에 샐러드를 꼭 끼우는',
      'sneaks a salad into every feast',
      'ごちそうの間にサラダをはさむ',
    ),
    CharacterNoteGroup.wood: (
      '스테이크 굽기를 정확히 말하는',
      'knows exactly how the steak should be done',
      'ステーキの焼き加減にこだわる',
    ),
    CharacterNoteGroup.sweet: (
      '밥은 남겨도 케이크는 안 남기는',
      'leaves dinner unfinished but never the cake',
      'ごはんは残してもケーキは残さない',
    ),
    CharacterNoteGroup.spice: (
      '처음 보는 향신료도 일단 시켜 보는',
      'orders the spice nobody has heard of',
      '知らないスパイスもまず頼んでみる',
    ),
    CharacterNoteGroup.soft: (
      '따뜻한 수프를 끝까지 비우는',
      'finishes the warm soup to the last spoon',
      'あたたかいスープを最後まで飲みきる',
    ),
  },
  CharacterSpot.culture: {
    CharacterNoteGroup.juicy: (
      '제목보다 색을 먼저 기억하는',
      'remembers the colors before the titles',
      '題名より先に色を覚える',
    ),
    CharacterNoteGroup.flower: (
      '마음에 든 장면 앞에서 오래 멈추는',
      'lingers over one favorite scene',
      '好きな場面の前で長く立ち止まる',
    ),
    CharacterNoteGroup.leaf: (
      '맨 뒷줄에서 조용히 고개를 끄덕이는',
      'nods quietly in the back row',
      'いちばん後ろで静かにうなずく',
    ),
    CharacterNoteGroup.wood: (
      '팸플릿을 버리지 못하고 모으는',
      'can’t throw away a single pamphlet',
      'パンフレットを捨てられない',
    ),
    CharacterNoteGroup.sweet: (
      '끝나고 먹을 디저트까지 정해 둔',
      'has already picked dessert for afterward',
      '帰りのデザートまで決めている',
    ),
    CharacterNoteGroup.spice: (
      '해설에 없는 뒷이야기를 아는',
      'knows the story behind the story',
      '解説にない裏話を知っている',
    ),
    CharacterNoteGroup.soft: ('소곤소곤 감상을 나누는', 'shares thoughts in a whisper', '小声で感想を分け合う'),
  },
  CharacterSpot.outdoors: {
    CharacterNoteGroup.juicy: (
      '돗자리보다 간식을 먼저 챙기는',
      'packs the snacks before the blanket',
      '敷物より先におやつを用意する',
    ),
    CharacterNoteGroup.flower: (
      '길가의 꽃 이름을 꼭 찾아보는',
      'looks up the name of every flower on the way',
      '道ばたの花の名前を必ず調べる',
    ),
    CharacterNoteGroup.leaf: (
      '바람 냄새만 맡아도 배터리가 차는',
      'recharges on fresh air alone',
      '風のにおいだけで充電できる',
    ),
    CharacterNoteGroup.wood: ('단골 벤치가 따로 있는', 'has a favorite bench', 'お気に入りのベンチがある'),
    CharacterNoteGroup.sweet: (
      '산책을 핑계로 붕어빵을 사는',
      'calls it a walk but comes back with pastries',
      '散歩と言いながらたい焼きを買う',
    ),
    CharacterNoteGroup.spice: (
      '해가 지면 더 신나는',
      'gets livelier once the sun goes down',
      '日が暮れるともっと元気になる',
    ),
    CharacterNoteGroup.soft: (
      '담요를 두 장 챙겨 한 장은 빌려주는',
      'brings two blankets so one can be lent',
      'ひざ掛けを2枚持って1枚は貸す',
    ),
  },
  CharacterSpot.work: {
    CharacterNoteGroup.juicy: (
      '월요일 아침에도 기지개부터 켜는',
      'stretches first, even on Monday',
      '月曜の朝もまず伸びをする',
    ),
    CharacterNoteGroup.flower: (
      '책상 위 꽃에 이름을 붙여 준',
      'has named the flowers on the desk',
      '机の花に名前をつけている',
    ),
    CharacterNoteGroup.leaf: (
      '할 일을 하나씩 지우는 맛에 사는',
      'lives for crossing things off the list',
      'やることを消す瞬間が好きな',
    ),
    CharacterNoteGroup.wood: (
      '긴 회의를 한마디로 정리하는',
      'wraps up a long meeting with one line',
      '長い会議をひと言でまとめる',
    ),
    CharacterNoteGroup.sweet: ('서랍에 간식을 숨겨 두는', 'hides snacks in the drawer', '引き出しにおやつを隠している'),
    CharacterNoteGroup.spice: (
      '마감이 다가오면 눈이 빛나는',
      'lights up when a deadline gets close',
      '締め切りが近づくと目が輝く',
    ),
    CharacterNoteGroup.soft: (
      '옆자리까지 편안하게 만드는',
      'makes the next desk feel calm too',
      'となりの席までほっとさせる',
    ),
  },
  CharacterSpot.home: {
    CharacterNoteGroup.juicy: ('냉장고에 과일부터 채워 두는', 'keeps the fridge full of fruit', '冷蔵庫に果物を欠かさない'),
    CharacterNoteGroup.flower: (
      '나만 보는 방에도 꽃을 꽂는',
      'puts flowers in a room no one else sees',
      '自分しか見ない部屋にも花を飾る',
    ),
    CharacterNoteGroup.leaf: ('창문부터 활짝 여는', 'opens every window first', 'まず窓を全部開ける'),
    CharacterNoteGroup.wood: ('조명 하나만 켜고 책을 읽는', 'reads under a single lamp', '明かりをひとつだけつけて本を読む'),
    CharacterNoteGroup.sweet: (
      '담요 속에서 {n} 아이스크림을 먹는',
      'eats {n} ice cream under a blanket',
      '毛布の中で{n}アイスを食べる',
    ),
    CharacterNoteGroup.spice: (
      '따끈한 차를 두 잔째 우리는',
      'is already on a second cup of hot tea',
      'あたたかいお茶を2杯は飲む',
    ),
    CharacterNoteGroup.soft: (
      '이불 밖은 위험하다고 믿는',
      'believes the world outside the blanket is risky',
      'ふとんの外は危険だと信じている',
    ),
  },
  CharacterSpot.wash: {
    CharacterNoteGroup.juicy: ('샤워할 때마다 콘서트를 여는', 'gives concerts in the shower', 'シャワー中にコンサートを開く'),
    CharacterNoteGroup.flower: ('수건까지 향으로 고르는', 'picks towels by scent', 'タオルまで香りで選ぶ'),
    CharacterNoteGroup.leaf: ('찬물 샤워도 웃으며 하는', 'smiles through a cold shower', '冷たいシャワーも笑って浴びる'),
    CharacterNoteGroup.wood: (
      '땀 흘린 뒤의 고요를 즐기는',
      'enjoys the quiet after a good sweat',
      '汗をかいたあとの静けさを楽しむ',
    ),
    CharacterNoteGroup.sweet: (
      '씻고 나면 바나나우유를 꼭 마시는',
      'rewards every shower with something sweet',
      '湯上がりのコーヒー牛乳を欠かさない',
    ),
    CharacterNoteGroup.spice: ('사우나에서 끝까지 버티는', 'is the last one out of the sauna', 'サウナで最後まで粘る'),
    CharacterNoteGroup.soft: (
      '갓 마른 수건에 얼굴을 묻는',
      'melts into a freshly dried towel',
      '乾きたてのタオルに顔をうずめる',
    ),
  },
  CharacterSpot.out: {
    CharacterNoteGroup.juicy: (
      '지도 없이 골목부터 들어가는',
      'walks into side streets without a map',
      '地図も見ずに路地へ入っていく',
    ),
    CharacterNoteGroup.flower: (
      '현관 거울에 세 번 인사하는',
      'says hi to the hallway mirror three times',
      '玄関の鏡に3回あいさつする',
    ),
    CharacterNoteGroup.leaf: ('신호등 앞도 산책으로 만드는', 'turns a red light into a stroll', '信号待ちまで散歩に変える'),
    CharacterNoteGroup.wood: (
      '가방은 가벼워도 향은 꼭 챙기는',
      'travels light but never without a scent',
      '荷物は軽くても香りは忘れない',
    ),
    CharacterNoteGroup.sweet: (
      '줄 서는 빵집을 모두 아는',
      'knows every bakery worth the line',
      '並ぶパン屋を全部知っている',
    ),
    CharacterNoteGroup.spice: (
      '계획에 없던 모퉁이에서 꼭 꺾는',
      'always takes the unplanned corner',
      '予定にない角を必ず曲がる',
    ),
    CharacterNoteGroup.soft: (
      '처음 보는 사람도 길을 묻게 되는',
      'strangers always ask for directions',
      '知らない人によく道を聞かれる',
    ),
  },
  CharacterSpot.date: {
    CharacterNoteGroup.juicy: (
      '약속 장소에서 먼저 손을 흔드는',
      'waves first from across the street',
      '待ち合わせで先に手を振る',
    ),
    CharacterNoteGroup.flower: (
      '첫인사가 오래 기억에 남는',
      'leaves a hello people remember',
      '最初のあいさつが記憶に残る',
    ),
    CharacterNoteGroup.leaf: (
      '어색한 침묵도 산뜻하게 넘기는',
      'makes even awkward silences feel breezy',
      '気まずい沈黙もさらりと流す',
    ),
    CharacterNoteGroup.wood: ('이야기를 들을 때 표정이 좋은', 'has a good listening face', '話を聞く顔がすてきな'),
    CharacterNoteGroup.sweet: (
      '헤어질 때 사탕 하나를 쥐여 주는',
      'slips you a candy when saying goodbye',
      '別れぎわに飴をひとつ渡す',
    ),
    CharacterNoteGroup.spice: (
      '대화에 꼭 반전을 하나 넣는',
      'adds one plot twist to every conversation',
      '会話に必ずオチをつける',
    ),
    CharacterNoteGroup.soft: (
      '말없이 어깨를 빌려주는',
      'lends a shoulder without being asked',
      'そっと肩を貸してくれる',
    ),
  },
};

/// 가장 자주 적은 기분으로 고르는 꾸밈말. '…하는 [잔잔한] 타입이에요.'
const kCharacterMoods = <String?, L3>{
  '설레임': ('매일이 조금 설레는', 'easily delighted', '毎日にときめく'),
  '행복함': ('웃음이 많은', 'cheerful', 'よく笑う'),
  '차분함': ('잔잔한', 'calm', 'おだやかな'),
  '상쾌함': ('산뜻한', 'breezy', 'さわやかな'),
  '자신감': ('당당한', 'confident', '堂々とした'),
  '힐링': ('잘 쉴 줄 아는', 'well-rested', '休み上手な'),
  '우울함': ('속이 깊은', 'thoughtful', '思慮深い'),
  '외로움': ('정이 많은', 'big-hearted', '情に厚い'),
  '피곤함': ('묵묵히 해내는', 'quietly tough', '黙々とやり遂げる'),
};
const L3 kCharacterSteadyMood = ('한결같은', 'steady', '一途な');
const L3 kCharacterCuriousMood = ('호기심 많은', 'curious', '好奇心いっぱいの');

/// 매주 한 줄(무료). {n}·{a}·{b}는 노트 이름, {d}는 개수, {t}는 온도.
const L3 kWeekOnce = (
  '이번 주는 딱 한 번 뿌렸어요.\n그래서 더 아껴 맡았겠네요.',
  'Just one spray day this week.\nThat makes it a special one.',
  '今週は1回だけ。\nそのぶん大事に香ったはず。',
);
const L3 kWeekSplit = (
  '평일은 {a} 향이 다 했어요.\n{b} 향은 주말에만 출근했고요.',
  'Weekdays belonged to {a}.\n{b} only came in on the weekend.',
  '平日は{a}の香りが大活躍。\n{b}は週末だけの出勤でした。',
);
const L3 kWeekStreak = (
  '{n} 향이 {d}일이나 나왔어요.\n이쯤 되면 개근상이에요.',
  '{n} showed up {d} days this week.\nPerfect attendance award.',
  '{n}の香りが{d}日も登場。\nもう皆勤賞です。',
);
const L3 kWeekFreezing = (
  '영하 {t}도에도 {n} 향이 있었어요.\n이쯤 되면 난방 기구예요.',
  'Minus {t}°C, and {n} was there.\nBasically a heater.',
  '氷点下{t}度でも{n}の香り。\nもう暖房器具です。',
);
const L3 kWeekHot = (
  '{t}도에도 {n} 향은 지치지 않았어요.\n선풍기보다 부지런했네요.',
  '{t}°C, and {n} never got tired.\nHarder working than the fan.',
  '{t}度でも{n}の香りは元気でした。\n扇風機より働き者です。',
);
const L3 kWeekRain = (
  '비 오는 날엔 {n} 향이었어요.\n우산보다 먼저 챙겼겠네요.',
  'Rainy days called for {n}.\nPacked before the umbrella, surely.',
  '雨の日は{n}の香り。\n傘より先に用意したはず。',
);
const L3 kWeekMany = (
  '일주일에 향을 {d}가지나 꺼냈어요.\n향수장이 쉴 틈이 없었네요.',
  '{d} different scents in a week.\nThe cabinet never got a break.',
  '1週間で{d}種類の香り。\n香水棚は休むひまなしです。',
);
const L3 kWeekPlain = (
  '{n} 향이 이번 주를 지켰어요.\n다음 주는 누구 차례일까요?',
  '{n} kept watch over this week.\nWhose turn is it next?',
  '{n}の香りが今週を守りました。\n来週はだれの番でしょう？',
);
