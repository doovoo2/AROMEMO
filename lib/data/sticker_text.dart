import 'scent_character_text.dart' show L3;
import 'stickers.dart';

/// 스티커북 문구(한국어·영어·일본어).
///
/// 이름은 그림 아래 두 줄까지, [line]은 손글씨 두 줄입니다. 손글씨 글꼴에 없는 기호('…')는 쓰지 않습니다.
typedef StickerCopy = ({L3 name, L3 how, L3 line});

/// 묶음 이름과 한 줄 소개.
const kStickerGroupTexts = <StickerGroup, (L3, L3)>{
  StickerGroup.diary: (
    ('일기장', 'Diary', '日記帳'),
    ('기록을 남기는 재미', 'The joy of keeping logs', '記録を残す楽しさ'),
  ),
  StickerGroup.weather: (
    ('날씨', 'Weather', '天気'),
    ('하늘 따라 바뀌는 향', 'Scents that follow the sky', '空と一緒に変わる香り'),
  ),
  StickerGroup.places: (
    ('장소', 'Places', '場所'),
    ('발길 따라 남는 향', 'Scents left along the way', '歩いた先に残る香り'),
  ),
  StickerGroup.style: (
    ('스타일', 'Style', 'スタイル'),
    ('입고, 꾸미고, 뿌리고', 'Dress up, then spray', '着て、整えて、香らせて'),
  ),
  StickerGroup.explore: (
    ('탐험', 'Explore', '探検'),
    ('새로운 향을 만나는 일', 'Meeting new scents', '新しい香りに出会うこと'),
  ),
  StickerGroup.layering: (
    ('레이어링', 'Layering', 'レイヤリング'),
    ('두 향이 만나면', 'When two scents meet', 'ふたつの香りが出会うと'),
  ),
  StickerGroup.club: (
    ('PRO 클럽', 'PRO Club', 'PROクラブ'),
    ('PRO와 함께하는 재미', 'More fun with PRO', 'PROだけのお楽しみ'),
  ),
  StickerGroup.hidden: (
    ('숨은 스티커', 'Hidden stickers', '隠しステッカー'),
    ('찾기 전에는 비밀이에요', 'A secret until you find them', '見つけるまでは秘密です'),
  ),
};

const kStickerTitleTexts = <StickerTitle, L3>{
  StickerTitle.lover: ('향기 애호가', 'Scent Lover', '香りの愛好家'),
  StickerTitle.collector: ('향기 수집가', 'Scent Collector', '香りのコレクター'),
  StickerTitle.maestro: ('향기 거장', 'Scent Maestro', '香りの巨匠'),
  StickerTitle.legend: ('전설의 코', 'The Legendary Nose', '伝説の鼻'),
  StickerTitle.diaryRookie: ('향기 새내기', 'Scent Rookie', '香りの新人'),
  StickerTitle.diaryKeeper: ('향기 기록가', 'Scent Keeper', '香りの記録家'),
  StickerTitle.diaryAuthor: ('향기 작가', 'Scent Author', '香りの作家'),
  StickerTitle.umbrellaNose: ('우산 챙기는 코', 'Umbrella-Ready Nose', '傘を忘れない鼻'),
  StickerTitle.weatherNose: ('날씨 읽는 코', 'Weather-Reading Nose', '天気を読む鼻'),
  StickerTitle.cloudFriend: ('구름과 친한 코', 'Friend of the Clouds', '雲と仲良しの鼻'),
  StickerTitle.stroller: ('동네 향기 산책가', 'Neighborhood Stroller', 'ご近所散歩家'),
  StickerTitle.traveler: ('향기 여행자', 'Scent Traveler', '香りの旅人'),
  StickerTitle.mapmaker: ('향기 지도 제작자', 'Scent Mapmaker', '香りの地図職人'),
  StickerTitle.mirrorMinutes: ('거울 앞 5분', 'Five-Minute Mirror', '鏡の前の5分'),
  StickerTitle.closetCurator: ('옷장 큐레이터', 'Closet Curator', '服の目利き'),
  StickerTitle.runwayStar: ('런웨이 주인공', 'Star of the Runway', 'ランウェイの主役'),
  StickerTitle.curiousNose: ('호기심 많은 코', 'Curious Nose', '好奇心旺盛な鼻'),
  StickerTitle.explorer: ('향기 탐험가', 'Scent Explorer', '香りの探検家'),
  StickerTitle.noteDoctor: ('노트 박사', 'Doctor of Notes', 'ノート博士'),
  StickerTitle.apprentice: ('수습 조향사', 'Apprentice Perfumer', '見習い調香師'),
  StickerTitle.backstreet: ('골목 조향사', 'Backstreet Perfumer', '路地裏の調香師'),
  StickerTitle.master: ('마스터 조향사', 'Master Perfumer', 'マスター調香師'),
  StickerTitle.clubMember: ('클럽 멤버', 'Club Member', 'クラブメンバー'),
  StickerTitle.clubRegular: ('클럽 단골', 'Club Regular', 'クラブの常連'),
  StickerTitle.clubHonorary: ('클럽 명예회원', 'Honorary Member', 'クラブ名誉会員'),
};

const kStickerTexts = <Sticker, StickerCopy>{
  // ── 일기장 ──
  Sticker.firstPage: (
    name: ('첫 장을 넘기다', 'Page One', '最初の1ページ'),
    how: ('첫 기록 남기기', 'Save your first log', '初めて記録する'),
    line: (
      '일기장이 생겼어요.\n향기가 나는 일기장.',
      'You have a diary now.\nOne that smells good.',
      '日記帳ができました。\nいい香りのする日記帳。',
    ),
  ),
  Sticker.photoProof: (
    name: ('오늘의 증거 사진', 'Photo Evidence', '今日の証拠写真'),
    how: ('사진 붙인 기록 5개', '5 logs with a photo', '写真つきの記録5件'),
    line: (
      '향은 안 찍혀도\n그날 기분은 찍혀요.',
      'Scent won’t show in photos,\nbut the mood does.',
      '香りは写らなくても、\nその日の気分は写ります。',
    ),
  ),
  Sticker.oneLiner: (
    name: ('한 줄 작가', 'One-Line Writer', '一行作家'),
    how: ('한 줄 메모 10번', '10 one-line memos', '一行メモ10回'),
    line: ('짧게 썼는데\n다 전해졌어요.', 'So few words,\nso much said.', '短く書いたのに、\nぜんぶ伝わりました。'),
  ),
  Sticker.sevenPages: (
    name: ('일곱 페이지', 'Seven Pages', '7ページ目'),
    how: ('기록 7개', '7 logs', '記録7件'),
    line: (
      '벌써 일곱 장째.\n이쯤이면 취미예요.',
      'Seven pages already.\nThat makes it a hobby.',
      'もう7ページ目。\nこれは立派な趣味です。',
    ),
  ),
  Sticker.moodCollector: (
    name: ('기분 수집가', 'Mood Collector', '気分コレクター'),
    how: ('기분 태그 7종류', '7 different mood tags', '気分タグ7種類'),
    line: (
      '어떤 기분이든\n향기가 옆에 있었어요.',
      'Whatever the mood,\na scent was there.',
      'どんな気分の日も、\n香りがそばにいました。',
    ),
  ),
  Sticker.dreamCode: (
    name: ('꿈속 드레스코드', 'Dream Dress Code', '夢のドレスコード'),
    how: ('잠들기 전에 7일 뿌리기', 'Spray before bed on 7 days', '寝る前に7日つける'),
    line: (
      '잠옷은 아무거나 입어도\n향수는 골라 뿌려요.',
      'Any pajamas will do.\nThe scent, you choose.',
      'パジャマは何でもいい。\n香りだけは選びます。',
    ),
  ),
  Sticker.weekPilgrim: (
    name: ('일주일 향수 순례', 'Seven-Day Tour', '1週間の香り巡り'),
    how: ('7일 매일 다른 향수', 'A different scent 7 days in a row', '7日間毎日\u200Bちがう香水'),
    line: (
      '일곱 날, 일곱 향.\n향수장이 뿌듯해해요.',
      'Seven days, seven scents.\nYour shelf is proud.',
      '7日で7つの香り。\n香水棚も誇らしげです。',
    ),
  ),
  Sticker.halfMonth: (
    name: ('보름의 성실함', 'Half-Month Habit', '半月の継続'),
    how: ('한 달에 15일 기록', 'Log on 15 days in one month', '1か月に15日記録'),
    line: (
      '성실하다는 말,\n향기로도 들리네요.',
      'Steady as the moon,\nand better smelling.',
      'まめな人だと、\n香りでわかります。',
    ),
  ),
  Sticker.hundredth: (
    name: ('백 번째 향기', 'The 100th Scent', '100回目の香り'),
    how: ('기록 100개', '100 logs', '記録100件'),
    line: (
      '백 번 뿌렸으니\n백 번의 하루가 남았어요.',
      'A hundred logs,\na hundred moments kept.',
      '100回分の一日が、\nここに残っています。',
    ),
  ),
  Sticker.photoStudio: (
    name: ('향기 사진관', 'Scent Studio', '香りの写真館'),
    how: ('사진 있는 기록 50개', '50 logs with photos', '写真つきの記録50件'),
    line: ('이 정도면\n개인전도 열겠어요.', 'Enough here\nfor a solo exhibition.', 'もう個展が\n開けそうです。'),
  ),
  Sticker.scentEssay: (
    name: ('향기 에세이', 'Scent Essay', '香りのエッセイ'),
    how: ('한 줄 메모 50번', '50 one-line memos', '一行メモ50回'),
    line: (
      '한 줄씩 모았더니\n책 한 권이 됐어요.',
      'One line at a time,\nit became a book.',
      '一行ずつ集めたら、\n一冊の本になりました。',
    ),
  ),
  Sticker.morningRitual: (
    name: ('아침의 의식', 'Morning Ritual', '朝の儀式'),
    how: ('출근 전에 30일 뿌리기', 'Spray before work on 30 days', '出勤前に30日つける'),
    line: ('문을 나서기 전\n마지막 한 번, 칙.', 'One last spritz\nbefore the door.', 'ドアを出る前に、\n最後のひと吹き。'),
  ),
  Sticker.fullPage: (
    name: ('꽉 찬 페이지', 'A Full Page', 'びっしりの1ページ'),
    how: ('사진·메모·태그 다 채운 기록 20개', '20 logs with a photo, a memo and tags', '写真・メモ・タグがそろった記録20件'),
    line: (
      '여백이 없어도\n하나도 안 답답해요.',
      'No blank space left,\nand it still breathes.',
      '余白がなくても、\nちっとも窮屈じゃない。',
    ),
  ),
  Sticker.fullMonth: (
    name: ('거의 매일, 향기', 'Nearly Every Day', 'ほとんど毎日、香り'),
    how: ('한 달에 25일 기록', 'Log on 25 days in one month', '1か月に25日記録'),
    line: ('달력에서\n좋은 냄새가 나요.', 'Your calendar\nsmells wonderful.', 'カレンダーから、\nいい香りがします。'),
  ),

  // ── 날씨 ──
  Sticker.spoonOfSun: (
    name: ('햇살 한 스푼', 'A Spoon of Sunshine', 'ひとさじの陽ざし'),
    how: ('맑은 날 7일 기록', 'Log on 7 clear days', '晴れた日に7日記録'),
    line: (
      '오늘 향수에는\n햇살이 조금 섞였어요.',
      'Today’s scent has\na little sun in it.',
      '今日の香水には、\n陽ざしが少し入っています。',
    ),
  ),
  Sticker.underUmbrella: (
    name: ('우산 속 향기', 'Under the Umbrella', '傘の中の香り'),
    how: ('비 오는 날 3일 기록', 'Log on 3 rainy days', '雨の日に3日記録'),
    line: ('우산 하나 크기의\n향기로운 방.', 'A scented room\nthe size of an umbrella.', '傘ひとつ分の、\n香りの部屋。'),
  ),
  Sticker.overClouds: (
    name: ('구름 위 산책', 'Walk on Clouds', '雲の上の散歩'),
    how: ('흐린 날 5일 기록', 'Log on 5 cloudy days', 'くもりの日に5日記録'),
    line: ('하늘은 흐려도\n향기는 맑음.', 'Cloudy sky,\nclear scent.', '空はくもりでも、\n香りは晴れ。'),
  ),
  Sticker.scentCoat: (
    name: ('향으로 입는 코트', 'A Coat of Scent', '香りのコート'),
    how: ('10도 아래에서 포근한 향 5일', 'A cozy scent on 5 days below 10°C', '10度未満の日に\nあたたかい香りを5日'),
    line: (
      '단추는 없지만\n제일 따뜻한 옷.',
      'No buttons, but\nthe warmest thing you own.',
      'ボタンはないけれど、\nいちばんあたたかい服。',
    ),
  ),
  Sticker.humanAircon: (
    name: ('인간 에어컨', 'Walking AC', '歩くエアコン'),
    how: ('28도 넘는 날 산뜻한 향 5일', 'A fresh scent on 5 days above 28°C', '28度を超える日に\nさわやかな香りを5日'),
    line: (
      '옆에 서 있으면\n시원하다는 소문.',
      'Rumor says it’s cooler\nstanding next to you.',
      '隣にいると涼しい、\nという噂です。',
    ),
  ),
  Sticker.weatherFairy: (
    name: ('날씨 요정', 'Weather Fairy', '天気の妖精'),
    how: ('다섯 가지 날씨 만나기', 'Log in 5 kinds of weather', '5種類の天気で記録'),
    line: (
      '하늘이 뭘 꺼내 입든\n맞춰 뿌릴 수 있어요.',
      'Whatever the sky wears,\nyou can match it.',
      '空が何を着ても、\n合わせられます。',
    ),
  ),
  Sticker.rainRegular: (
    name: ('비 오는 날의 단골', 'Rainy-Day Regular', '雨の日の常連'),
    how: ('비 오는 날에 10일 기록', 'Log on 10 rainy days', '雨の日に10日記録'),
    line: (
      '우산은 깜빡해도\n향수는 안 깜빡하는 사람.',
      'May forget the umbrella,\nnever the perfume.',
      '傘は忘れても、\n香水は忘れない人。',
    ),
  ),
  Sticker.anyWeather: (
    name: ('어떤 날씨에도 너', 'You in Any Weather', 'どんな天気でも君'),
    how: ('한 향수로 네 가지 날씨', 'One perfume in 4 kinds of weather', '同じ香水で4種類の天気'),
    line: (
      '비가 와도 해가 나도\n결국 이 병이네요.',
      'Rain or shine,\nit’s always this bottle.',
      '雨でも晴れでも、\n結局この1本。',
    ),
  ),
  Sticker.sunBank: (
    name: ('햇살 저금통', 'Sunshine Savings', '陽だまり貯金'),
    how: ('맑은 날 30일 기록', 'Log on 30 clear days', '晴れた日に30日記録'),
    line: (
      '흐린 날 꺼내 쓰려고\n모아 둔 햇살.',
      'Sunshine saved up\nfor cloudy days.',
      'くもりの日のために、\nためておいた陽ざし。',
    ),
  ),
  Sticker.rainSeat: (
    name: ('비의 지정석', 'Reserved for Rain', '雨の指定席'),
    how: ('같은 향수로 비 오는 날 5일', 'The same perfume on 5 rainy days', '同じ香水で雨の日を5日'),
    line: (
      '빗소리가 들리면\n이 병부터 찾아요.',
      'When it rains,\nyou reach for this one.',
      '雨音がすると、\nまずこの1本を探します。',
    ),
  ),
  Sticker.degreeTraveler: (
    name: ('기온 여행자', 'Temperature Traveler', '気温の旅人'),
    how: (
      '가장 추운 날과 더운 날의 차이 25도',
      '25°C between your coldest and hottest logs',
      'いちばん寒い日と暑い日の差が25度',
    ),
    line: ('겨울도 여름도\n향기로 건넜어요.', 'From winter to summer,\nby scent.', '冬も夏も、\n香りで渡りました。'),
  ),

  // ── 장소 ──
  Sticker.windowSeat: (
    name: ('창가 자리 단골', 'Window Seat Regular', '窓際の常連'),
    how: ('카페에서 5일 기록', 'Log at a cafe on 5 days', 'カフェで5日記録'),
    line: ('커피보다 먼저\n향기가 도착했어요.', 'Your scent arrived\nbefore the coffee.', 'コーヒーより先に、\n香りが届きました。'),
  ),
  Sticker.noAudience: (
    name: ('관객 없는 향기', 'No Audience Needed', '観客のいない香り'),
    how: ('집에서 10일 기록', 'Log at home on 10 days', '家で10日記録'),
    line: (
      '아무도 안 봐도 뿌려요.\n내가 좋으니까.',
      'Nobody’s around.\nYou still smell great.',
      '誰も見ていなくても、\n自分がうれしいから。',
    ),
  ),
  Sticker.mondayShield: (
    name: ('월요일의 방패', 'Monday Shield', '月曜日の盾'),
    how: ('회사·학교에서 10일 기록', 'Log at work or school on 10 days', '会社・学校で10日記録'),
    line: (
      '월요일은 못 막아도\n기분은 지켜 줘요.',
      'It can’t stop Monday.\nIt can save your mood.',
      '月曜日は防げなくても、\n気分は守れます。',
    ),
  ),
  Sticker.walkingScent: (
    name: ('산책하는 향기', 'Scent on a Walk', '散歩する香り'),
    how: ('공원에서 5일 기록', 'Log at a park on 5 days', '公園で5日記録'),
    line: ('나무들이\n한 번씩 돌아봤어요.', 'Even the trees\nturned to look.', '木々がそっと、\n振り返りました。'),
  ),
  Sticker.beforeDessert: (
    name: ('디저트보다 먼저', 'Before Dessert', 'デザートより先に'),
    how: ('레스토랑에서 5일 기록', 'Log at a restaurant on 5 days', 'レストランで5日記録'),
    line: ('오늘의 첫 코스는\n향수였어요.', 'Tonight’s first course\nwas perfume.', '今日のひと皿目は、\n香水でした。'),
  ),
  Sticker.withWaves: (
    name: ('파도와 섞인 향', 'Mixed with Waves', '波とまざる香り'),
    how: ('바다에서 3일 기록', 'Log at the beach on 3 days', '海で3日記録'),
    line: ('소금 한 꼬집이\n들어간 향.', 'Now with\na pinch of salt.', '塩をひとつまみ\n加えた香り。'),
  ),
  Sticker.besideArt: (
    name: ('작품 옆의 작품', 'Art Next to Art', '作品の隣の作品'),
    how: ('전시회나 공연장에서 3일 기록', 'Log at an exhibition or a show on 3 days', '展示会や劇場で3日記録'),
    line: (
      '오늘의 특별 전시.\n향수 뿌린 사람.',
      'Special exhibit today:\nsomeone who smells lovely.',
      '本日の特別展示。\nいい香りの人。',
    ),
  ),
  Sticker.insteadOfPassport: (
    name: ('여권 대신 향수', 'Passport of Scent', '香りのパスポート'),
    how: ('여행지에서 5일 기록', 'Log on 5 travel days', '旅先で5日記録'),
    line: ('이 향을 맡으면\n다시 거기로 가요.', 'One sniff and\nyou’re back there.', 'この香りをかぐと、\nまたあの場所へ。'),
  ),
  Sticker.everyStep: (
    name: ('발길 닿는 곳마다', 'Everywhere You Go', '行く先々で'),
    how: ('서로 다른 장소 10곳', 'Log at 10 different places', 'ちがう場所10か所'),
    line: (
      '지나간 자리마다\n향기가 한 방울씩.',
      'A drop of scent\neverywhere you’ve been.',
      '通った場所ごとに、\n香りをひとしずく。',
    ),
  ),
  Sticker.cityNight: (
    name: ('야경은 향기로', 'City Lights, City Scent', '夜景には香りを'),
    how: (
      '한강·야경이나 호텔에서 5일 기록',
      'Log by the river at night or at a hotel on 5 days',
      '夜景スポットやホテルで5日記録',
    ),
    line: (
      '도시가 반짝이는 동안\n향기도 반짝.',
      'The city sparkled,\nand so did your scent.',
      '街がきらめくあいだ、\n香りもきらり。',
    ),
  ),
  Sticker.wholeMap: (
    name: ('향기 지도 완성', 'Scent Map Complete', '香りの地図、完成'),
    how: ('서로 다른 장소 15곳', 'Log at 15 different places', 'ちがう場所15か所'),
    line: (
      '이 도시 구석구석에\n향기를 남겼어요.',
      'Every corner of town\nhas met your scent.',
      '街のすみずみに、\n香りを残しました。',
    ),
  ),
  Sticker.reservedSeat: (
    name: ('여기는 내 자리', 'My Usual Spot', 'ここは私の席'),
    how: ('집 밖의 한 장소에서 30일 기록', 'Log at one place outside home on 30 days', '家の外の同じ場所で30日記録'),
    line: ('의자가 먼저\n알아볼 것 같아요.', 'Even the chair\nknows you by now.', '椅子のほうが先に、\n気づいてくれそう。'),
  ),

  // ── 스타일 ──
  Sticker.commuteRunway: (
    name: ('출근길 런웨이', 'Commute Runway', '通勤ランウェイ'),
    how: ('출근룩 입고 5일 기록', 'Log in an office look on 5 days', '通勤コーデで5日記録'),
    line: ('사원증 대신\n향기를 목에 걸었어요.', 'Forget the badge.\nWear the scent.', '社員証のかわりに、\n香りを首もとに。'),
  ),
  Sticker.bestGuest: (
    name: ('오늘의 하객 1등', 'Best-Dressed Guest', '今日のベストゲスト'),
    how: ('하객룩 입고 3일 기록', 'Log in a wedding guest look on 3 days', 'お呼ばれコーデで3日記録'),
    line: (
      '축하하러 왔는데\n향기로 기억됐어요.',
      'Came to celebrate,\nremembered for the scent.',
      'お祝いに来たのに、\n香りで覚えられました。',
    ),
  ),
  Sticker.sneakers: (
    name: ('운동화가 제일 편해', 'Sneakers Forever', 'やっぱりスニーカー'),
    how: ('스트릿룩 입고 5일 기록', 'Log in a street look on 5 days', 'ストリート\u200Bコーデで5日記録'),
    line: ('편한 옷에도\n향기는 챙겨 입어요.', 'Dressed down,\nscented up.', '楽な服でも、\n香りはちゃんと着ます。'),
  ),
  Sticker.heartAlert: (
    name: ('심장 조심', 'Heart Alert', 'ときめき注意報'),
    how: ('데이트룩 입고 5일 기록', 'Log in a date look on 5 days', 'デート\u200Bコーデで5日記録'),
    line: (
      '가까이 오면\n향기가 먼저 인사해요.',
      'Come closer and\nthe scent says hi first.',
      '近づくと、香りが先に\nあいさつします。',
    ),
  ),
  Sticker.cottonCandy: (
    name: ('솜사탕 모드', 'Cotton Candy Mode', 'わたあめモード'),
    how: ('파스텔색 옷 입고 5일 기록', 'Log in pastel clothes on 5 days', 'パステルカラーの服で5日記録'),
    line: ('한입 베어 물면\n달 것 같은 날.', 'A day that looks\nlike it tastes sweet.', 'ひと口食べたら、\n甘そうな日。'),
  ),
  Sticker.snip: (
    name: ('싹둑, 새 기분', 'Snip, New Mood', 'ばっさり、新しい気分'),
    how: ('숏컷 하고 5일 기록', 'Log with short hair on 5 days', 'ショート\u200Bヘアで5日記録'),
    line: ('목덜미에\n향이 더 잘 머물러요.', 'More neck,\nmore room for scent.', '首すじに、\n香りがよく残ります。'),
  ),
  Sticker.curlsAlive: (
    name: ('컬이 살아 있다', 'Curls Alive', 'カールが生きてる'),
    how: ('펌 하고 5일 기록', 'Log with curly hair on 5 days', 'パーマヘアで5日記録'),
    line: (
      '고개를 돌릴 때마다\n향기가 통통.',
      'Every turn of the head\nbounces with scent.',
      '振り向くたびに、\n香りがはずみます。',
    ),
  ),
  Sticker.dyeFree: (
    name: ('염색은 자유', 'Any Color You Like', 'カラーは自由'),
    how: ('머리색 5가지로 기록', 'Log with 5 hair colors', '髪色5色で記録'),
    line: (
      '회사 규정 없음.\n여기서는 마음대로.',
      'No dress code here.\nAny color goes.',
      'ここには決まりなし。\n好きな色でどうぞ。',
    ),
  ),
  Sticker.wardrobe: (
    name: ('옷장 정복자', 'Wardrobe Conqueror', 'クローゼット制覇'),
    how: ('룩 종류 모두 입기', 'Log in every kind of look', 'コーデを全種類着て記録'),
    line: (
      '입을 옷이 없다는 말,\n이제 못 하겠어요.',
      '“Nothing to wear”\nno longer works.',
      '「着る服がない」は、\nもう言えません。',
    ),
  ),
  Sticker.salonVip: (
    name: ('미용실 VIP', 'Salon VIP', '美容室のVIP'),
    how: ('헤어 10가지 해 보기', 'Log with 10 hairstyles', 'ヘアスタイル10種類'),
    line: ('원장님이\n먼저 알아보겠어요.', 'Your stylist knows\nyour name by now.', '美容師さんにも、\n顔を覚えられました。'),
  ),
  Sticker.toneOnTone: (
    name: ('톤온톤 장인', 'Tone-on-Tone Master', 'トーンの達人'),
    how: ('옷 색과 향 맞추기 15번', 'Match outfit color and scent 15 times', '服の色と香りを15回合わせる'),
    line: (
      '분홍 옷에는 꽃향기.\n눈으로도 맡아져요.',
      'Florals with pink.\nYou can smell it by eye.',
      'ピンクの服には花の香り。\n目でも香ります。',
    ),
  ),
  Sticker.gymBuddy: (
    name: ('땀보다 향기', 'Scent Over Sweat', '汗より香り'),
    how: ('애슬레틱룩 입고 5일 기록', 'Log in an athletic look on 5 days', 'アクティブ\u200Bコーデで5日記録'),
    line: (
      '스트레칭은 5분,\n향수는 1초.',
      'Five minutes to stretch,\none second to spritz.',
      'ストレッチは5分、\n香水は1秒。',
    ),
  ),
  Sticker.twentyLooks: (
    name: ('스무 벌의 나', 'Twenty Outfits of Me', '20着の私'),
    how: ('서로 다른 옷 20벌로 기록', 'Log in 20 different outfits', 'ちがう服20着で記録'),
    line: (
      '같은 사람 맞아요.\n옷만 스무 번 바뀌었어요.',
      'Same person, promise.\nJust twenty outfits.',
      '同じ人です。\n服が20回変わっただけ。',
    ),
  ),
  Sticker.colorChip: (
    name: ('컬러칩 수집가', 'Color Chip Collector', 'カラーチップ収集家'),
    how: ('옷 색 10가지 모두 입고 기록', 'Log in all 10 clothing colors', '服の10色をぜんぶ着て記録'),
    line: ('무지개보다\n세 가지나 많아요.', 'That’s three more\nthan a rainbow.', '虹よりも、\n3色も多いんです。'),
  ),
  Sticker.glassesOn: (
    name: ('안경도 옷이에요', 'Dressed in Glasses', 'メガネも服のうち'),
    how: ('안경 네 가지를 쓰고 기록', 'Log in all 4 kinds of glasses', 'メガネ4種類で記録'),
    line: (
      '세상이 또렷해지니\n향기도 선명해요.',
      'The world got sharper,\nand so did the scent.',
      '世界がくっきり、\n香りもはっきり。',
    ),
  ),
  Sticker.inSeason: (
    name: ('제철 옷장', 'Dressed for the Season', '旬のクローゼット'),
    how: ('계절에 맞는 옷으로 50일 기록', 'Dress for the season on 50 days', '季節に合う服で50日記録'),
    line: ('과일도 옷도\n제철이 제일이에요.', 'Fruit and outfits\nare best in season.', '果物も服も、\n旬がいちばんです。'),
  ),

  // ── 탐험 ──
  Sticker.shelfOpen: (
    name: ('향수장 오픈', 'Shelf Now Open', '香水棚オープン'),
    how: ('향수 3개 담기', 'Add 3 perfumes', '香水を3本追加'),
    line: ('작은 가게처럼\n문을 열었어요.', 'Like a tiny shop,\nopen for business.', '小さなお店みたいに、\n開店しました。'),
  ),
  Sticker.tasteFairy: (
    name: ('맛보기 요정', 'Sample Fairy', 'お試しの妖精'),
    how: ('샘플 담기', 'Add a sample', 'サンプルを追加'),
    line: ('작은 병이\n큰 후회를 막아 줘요.', 'Small vials prevent\nbig regrets.', '小さな瓶が、\n大きな後悔を防ぎます。'),
  ),
  Sticker.fiveFingers: (
    name: ('다섯 손가락', 'High Five', '五本の指'),
    how: ('본품 5병 채우기', 'Add 5 full bottles', 'フルボトルを5本追加'),
    line: (
      '뭐가 제일 좋냐고는\n묻지 말아 주세요.',
      'Please don’t ask\nwhich one’s the favorite.',
      'どれがいちばんかは、\n聞かないでください。',
    ),
  ),
  Sticker.noseTour: (
    name: ('코끝 세계 일주', 'Around the World by Nose', '鼻先の世界一周'),
    how: ('노트 계열 10가지', '10 note families', 'ノートの系統10種類'),
    line: ('비행기 없이도\n꽤 멀리 갔어요.', 'No plane ticket,\nstill went far.', '飛行機なしで、\nずいぶん遠くまで。'),
  ),
  Sticker.signature: (
    name: ('나의 시그니처', 'My Signature', '私のシグネチャー'),
    how: ('같은 향수 30번', 'Wear one perfume 30 times', '同じ香水を30回'),
    line: (
      '이 향이 나면\n다들 당신을 떠올려요.',
      'People smell this\nand think of you.',
      'この香りがすると、\nみんなあなたを思い出します。',
    ),
  ),
  Sticker.brandWalk: (
    name: ('브랜드 산책', 'Brand Stroll', 'ブランド散歩'),
    how: ('브랜드 10곳', 'Wear 10 brands', '10のブランドで記録'),
    line: ('백화점 1층을\n한 바퀴 돈 기분.', 'Like a full lap of\nthe perfume floor.', 'デパートの1階を、\nひと回りした気分。'),
  ),
  Sticker.niceToMeetMe: (
    name: ('처음 뵙겠습니다, 나', 'Nice to Meet Me', 'はじめまして、私'),
    how: ('첫 향기 캐릭터 만나기', 'Meet your first Scent Character', '最初の香りキャラに会う'),
    line: (
      '한 달 치 향기가\n나를 소개해 줬어요.',
      'A month of scents\nintroduced you.',
      '1か月分の香りが、\n私を紹介してくれました。',
    ),
  ),
  Sticker.noteLibrary: (
    name: ('노트 사전', 'Note Dictionary', 'ノート辞典'),
    how: ('서로 다른 대표 노트 30가지', '30 different main notes', 'ちがう代表ノート30種類'),
    line: (
      '이제 향을 맡으면\n단어가 먼저 떠올라요.',
      'Now every scent\ncomes with a word.',
      '香りをかぐと、\n言葉が先に浮かびます。',
    ),
  ),
  Sticker.equalLove: (
    name: ('골고루 사랑', 'Equal Love', 'みんな平等'),
    how: ('향수 5개를 10번씩', '5 perfumes, 10 times each', '香水5本を10回ずつ'),
    line: (
      '편애 없이\n다섯 병 모두 주인공.',
      'No favorites here.\nAll five are stars.',
      'えこひいきなし。\n5本ともみんな主役。',
    ),
  ),
  Sticker.soulScent: (
    name: ('이 향이 곧 나', 'This Scent Is Me', 'この香りが私'),
    how: ('같은 향수 100번', 'Wear one perfume 100 times', '同じ香水を100回'),
    line: ('백 번을 뿌려도\n아직 설레요.', 'A hundred wears in,\nstill a flutter.', '100回つけても、\nまだときめきます。'),
  ),
  Sticker.lastDrop: (
    name: ('마지막 한 방울', 'The Last Drop', '最後のひとしずく'),
    how: ('한 병 다 쓰기(샘플도 돼요)', 'Finish a bottle (samples count)', '1本使いきる（サンプルもOK）'),
    line: (
      '바닥이 보일 만큼\n좋아했다는 뜻이에요.',
      'An empty bottle\nmeans it was loved.',
      '底が見えるのは、\n大好きだった証拠です。',
    ),
  ),

  // ── 레이어링 ──
  Sticker.onePlusOne: (
    name: ('1+1=향', '1 + 1 = Scent', '1+1=香り'),
    how: ('첫 레이어링', 'Layer for the first time', '初めてのレイヤリング'),
    line: ('둘이 만나\n셋이 되었어요.', 'Two met\nand became a third.', 'ふたつが出会って、\n3つ目が生まれました。'),
  ),
  Sticker.pushPull: (
    name: ('밀당의 향', 'Push and Pull', '駆け引きの香り'),
    how: ('포근한 향과 산뜻한 향 3번 섞기', 'Layer a cozy and a fresh scent 3 times', 'あたたかい香りとさわやかな香りを3回重ねる'),
    line: ('다가왔다가\n살짝 도망가는 향.', 'Comes close,\nthen slips away.', '近づいて、\nふっと離れる香り。'),
  ),
  Sticker.trio: (
    name: ('향기 트리오', 'Scent Trio', '香りのトリオ'),
    how: ('세 가지 향 한 번에, 3번', 'Layer 3 scents at once, 3 times', '3つの香りを一度に、3回'),
    line: ('셋이 합주하는데\n아무도 안 튀어요.', 'Three playing at once,\nall in tune.', '3人で合奏しても、\n誰も音を外しません。'),
  ),
  Sticker.flowerAndWood: (
    name: ('꽃과 나무 사이', 'Between Flower and Tree', '花と木のあいだ'),
    how: ('꽃향과 우디 3번 섞기', 'Layer floral and woody 3 times', 'フローラルとウッディを3回重ねる'),
    line: (
      '정원 벤치에\n오래 앉아 있던 향.',
      'Like sitting a while\non a garden bench.',
      '庭のベンチに、\n長く座っていた香り。',
    ),
  ),
  Sticker.secretRecipe: (
    name: ('비밀 레시피', 'Secret Recipe', '秘密のレシピ'),
    how: ('레이어링하고 약속 나가기 3번', 'Layer before meeting someone, 3 times', '重ねづけして約束へ、3回'),
    line: (
      '무슨 향수냐고 물으면\n웃기만 하세요.',
      'If they ask what it is,\njust smile.',
      '何の香水か聞かれたら、\n笑ってごまかして。',
    ),
  ),
  Sticker.rainMix: (
    name: ('빗소리 믹스', 'Rain Sound Mix', '雨音ミックス'),
    how: ('비 오는 날 3일 레이어링', 'Layer on 3 rainy days', '雨の日に3日レイヤリング'),
    line: ('빗소리까지 더하면\n한 겹 더.', 'Add the sound of rain:\none more layer.', '雨の音まで重ねて、\nもう一層。'),
  ),
  Sticker.roomPerfumer: (
    name: ('방구석 조향사', 'Bedroom Perfumer', 'おうち調香師'),
    how: ('집에서 5일 레이어링', 'Layer at home on 5 days', '家で5日レイヤリング'),
    line: ('실험실은\n이불 옆에 있어요.', 'The lab is\nright beside the bed.', '実験室は、\nベッドの横にあります。'),
  ),
  Sticker.recipeNote: (
    name: ('레시피 노트', 'Recipe Notebook', 'レシピノート'),
    how: ('내 조합 5개 저장', 'Save 5 combos', '組み合わせを5つ保存'),
    line: ('까먹기엔\n너무 잘 섞였어요.', 'Too good a mix\nto forget.', '忘れるには、\nもったいない出来です。'),
  ),
  Sticker.keepTesting: (
    name: ('실험은 계속된다', 'The Testing Goes On', '実験はつづく'),
    how: ('서로 다른 조합 10가지', '10 different mixes', 'ちがう組み合わせ10種類'),
    line: (
      '실패도 두 번 뿌리면\n취향이 돼요.',
      'Wear a mistake twice\nand it’s your style.',
      '失敗も2回つければ、\n好みになります。',
    ),
  ),
  Sticker.signatureBlend: (
    name: ('시그니처 블렌딩', 'Signature Blend', 'いつものブレンド'),
    how: ('같은 조합 10번', 'The same mix 10 times', '同じ組み合わせを10回'),
    line: ('세상에 한 사람만\n뿌리는 향.', 'A scent only\none person wears.', '世界でひとりだけが、\nつけている香り。'),
  ),
  Sticker.fourSeasonBlend: (
    name: ('사계절 블렌딩', 'Four-Season Blends', '四季のブレンド'),
    how: ('네 계절 모두 레이어링', 'Layer in all four seasons', '四季すべてでレイヤリング'),
    line: ('계절이 바뀌면\n레시피도 갈아입어요.', 'New season,\nnew recipe.', '季節が変わると、\nレシピも衣替え。'),
  ),
  Sticker.scentPalette: (
    name: ('향기 팔레트', 'Scent Palette', '香りのパレット'),
    how: ('레이어링에 노트 계열 10가지 쓰기', 'Use 10 note families in layering', 'レイヤリングでノート10系統を使う'),
    line: ('물감은 없지만\n색은 열 가지.', 'No paint at all,\nyet ten colors.', '絵の具はないけれど、\n色は10色。'),
  ),
  Sticker.labJournal: (
    name: ('조향 일지', 'Blending Journal', '調香日誌'),
    how: ('레이어링 기록 50개', '50 layered logs', 'レイヤリングの記録50件'),
    line: (
      '쉰 번 섞고도\n아직 궁금한 게 많아요.',
      'Fifty blends later,\nstill curious.',
      '50回重ねても、\nまだまだ気になります。',
    ),
  ),

  // ── PRO 클럽 ──
  Sticker.clubEntry: (
    name: ('향기 클럽 입장', 'Welcome to the Club', '香りクラブ入場'),
    how: ('PRO 시작하기', 'Start PRO', 'PROを始める'),
    line: (
      '어서 와요.\n제일 좋은 자리로 안내할게요.',
      'Come on in.\nThe best seat is yours.',
      'ようこそ。\nいちばんいい席へどうぞ。',
    ),
  ),
  Sticker.threeMonths: (
    name: ('석 달째 단골', 'Three-Month Regular', '3か月目の常連'),
    how: ('PRO와 함께 3개월', '3 months with PRO', 'PROと3か月'),
    line: ('말 안 해도\n늘 찾던 걸로 드릴게요.', 'The usual?\nComing right up.', '何も言わなくても、\n「いつもの」が出てきます。'),
  ),
  Sticker.fourSeasonsTogether: (
    name: ('사계절을 함께', 'Four Seasons Together', '四季をいっしょに'),
    how: ('PRO와 함께 1년\n(연간은 바로)', '1 year with PRO\n(annual: right away)', 'PROと1年\n（年額はすぐ）'),
    line: (
      '벚꽃부터 첫눈까지\n같이 맡아요.',
      'From blossoms to snow,\nwe’re in this together.',
      '桜から初雪まで、\nいっしょに。',
    ),
  ),
  Sticker.tenBottles: (
    name: ('열 병의 주인', 'Keeper of Ten', '10本の持ち主'),
    how: ('본품 10병', '10 full bottles', 'フルボトル10本'),
    line: (
      '아침마다 열 명이\n뽑아 달라고 해요.',
      'Every morning, all ten\nsay “pick me.”',
      '毎朝10本が、\n「選んで」と言います。',
    ),
  ),
  Sticker.sampleRich: (
    name: ('샘플 부자', 'Rich in Samples', 'サンプル長者'),
    how: ('샘플 15개', '15 samples', 'サンプル15本'),
    line: ('작은 병도\n모이면 재산이에요.', 'Small vials,\nserious fortune.', '小さな瓶も、\n集まれば財産です。'),
  ),
  Sticker.shelfTooSmall: (
    name: ('향수장이 좁아요', 'Need a Bigger Shelf', '香水棚が狭い'),
    how: ('모두 합쳐 50개', '50 perfumes in all', '全部で50本'),
    line: ('가구를 하나\n더 사야 할까요.', 'Maybe it’s time\nfor new furniture.', '家具をもうひとつ、\n買うべきでしょうか。'),
  ),
  Sticker.wiseNose: (
    name: ('현명한 코', 'Wise Nose', '賢い鼻'),
    how: ('“살까 말까” 결과 5개', '5 “Buy or skip?” results', '「買う？やめる？」の結果5件'),
    line: ('코가 먼저 말하고\n지갑은 나중에 열려요.', 'Nose first,\nwallet second.', 'まず鼻が話して、\n財布はそのあと。'),
  ),
  Sticker.walletKeeper: (
    name: ('지갑 지킴이', 'Wallet Guardian', '財布の番人'),
    how: ('“살까 말까” 결과 15개', '15 “Buy or skip?” results', '「買う？やめる？」の結果15件'),
    line: (
      '안 산 향수가\n제일 싼 향수예요.',
      'The cheapest perfume is\nthe one you skipped.',
      '買わなかった香水が、\nいちばん安い香水です。',
    ),
  ),
  Sticker.seasonReview: (
    name: ('계절의 결산', 'Season in Review', '季節の決算'),
    how: ('3개월 통계 보기', 'See your 3-month stats', '3か月の統計を見る'),
    line: (
      '숫자로 봐도\n향기로운 석 달.',
      'Three months that\nsmell good on paper too.',
      '数字で見ても、\nいい香りの3か月。',
    ),
  ),
  Sticker.threeFaces: (
    name: ('세 얼굴의 나', 'Three Faces of Me', '3つの顔の私'),
    how: ('지난 캐릭터 3가지 모으기', 'Collect 3 characters', 'キャラを3種類集める'),
    line: ('어느 쪽이 진짜냐면\n셋 다요.', 'Which one is real?\nAll three.', 'どれが本当かというと、\nぜんぶです。'),
  ),
  Sticker.likeMyMatch: (
    name: ('단짝 따라 하기', 'Copy My Best Match', '相棒のまねっこ'),
    how: ('잘 맞는 캐릭터처럼 3일', '3 days like your best match', '相性ぴったりのキャラのように3日'),
    line: ('닮아 가는 것도\n우정이에요.', 'Growing alike\nis friendship too.', '似ていくのも、\n友情です。'),
  ),
  Sticker.oppositeDay: (
    name: ('가끔은 반대로', 'Opposite Days', 'たまには反対'),
    how: ('상극 캐릭터처럼 3일', '3 days like your total opposite', '正反対のキャラのように3日'),
    line: ('해 보니까\n나쁘지 않았죠?', 'Not so bad,\nwas it?', 'やってみたら、\n悪くなかったでしょう？'),
  ),
  Sticker.brandWorldTour: (
    name: ('브랜드 세계 일주', 'Brand World Tour', 'ブランド世界一周'),
    how: ('브랜드 25곳', 'Wear 25 brands', '25のブランドで記録'),
    line: ('여권 도장 대신\n향기가 찍혔어요.', 'Scents instead of\npassport stamps.', 'スタンプのかわりに、\n香りが増えました。'),
  ),
  Sticker.twentyBottles: (
    name: ('스무 병의 서재', 'Library of Twenty', '20本の書斎'),
    how: ('본품 20병', '20 full bottles', 'フルボトル20本'),
    line: ('책 대신 향수를\n꽂아 두었어요.', 'Shelved like books,\nread by nose.', '本のかわりに、\n香水を並べました。'),
  ),

  // ── 숨은 스티커 ──
  Sticker.firstSnow: (
    name: ('첫눈 향기', 'Scent of Snow', '初雪の香り'),
    how: ('눈 오는 날 기록', 'Log on a snowy day', '雪の日に記録'),
    line: ('눈은 녹아도\n이 장은 남아요.', 'The snow melts.\nThis page stays.', '雪はとけても、\nこのページは残ります。'),
  ),
  Sticker.moonKnows: (
    name: ('달이 아는 향기', 'Only the Moon Knows', '月だけが知る香り'),
    how: ('자정 넘어 뿌리기', 'Spray after midnight', '真夜中すぎにつける'),
    line: (
      '이 시간에 뿌린 건\n달하고만 비밀이에요.',
      'What you sprayed tonight\nstays with the moon.',
      'この時間の香りは、\n月とだけの秘密です。',
    ),
  ),
  Sticker.newYear: (
    name: ('새해 첫 향', 'First Scent of the Year', '新年最初の香り'),
    how: ('1월 1일 기록', 'Log on January 1', '1月1日に記録'),
    line: ('올해도\n좋은 향만 나길.', 'May the whole year\nsmell this good.', '今年も、\nいい香りの一年に。'),
  ),
  Sticker.longTimeNoSee: (
    name: ('오랜만이야', 'Long Time No Smell', '久しぶり'),
    how: ('90일 만에 다시 꺼낸 향수', 'Wear a perfume after 90 days apart', '90日ぶりの香水'),
    line: (
      '구석에서 기다렸대요.\n많이 보고 싶었대요.',
      'It waited in the corner.\nIt missed you a lot.',
      '棚のすみで待っていました。\n会いたかったそうです。',
    ),
  ),
  Sticker.fourSeasonsOfMe: (
    name: ('사계절의 나', 'Me in Four Seasons', '四季の私'),
    how: ('봄·여름·가을·겨울 모두', 'Log in all four seasons', '春夏秋冬\u200Bすべてで記録'),
    line: (
      '계절은 네 번 바뀌었고\n향기는 더 많이.',
      'Four seasons passed.\nMore scents than that.',
      '季節は4回、\n香りはもっとたくさん。',
    ),
  ),
  Sticker.eightFaces: (
    name: ('여덟 얼굴의 나', 'Eight Faces of Me', '8つの顔の私'),
    how: ('향기 캐릭터 8가지 모두', 'Meet all 8 characters', '香りキャラ\u200B8種類すべて'),
    line: ('한 사람 안에\n여덟 명이 살아요.', 'Eight people live\nin one person.', 'ひとりの中に、\n8人が住んでいます。'),
  ),
  Sticker.yearOfScent: (
    name: ('일 년 치 향기', 'A Year of Scents', '1年分の香り'),
    how: ('기록 365개', '365 logs', '記録365件'),
    line: ('하루에 한 방울씩\n일 년을 적셨어요.', 'Drop by drop,\na whole year.', '1日にひとしずく、\n1年分になりました。'),
  ),
  Sticker.elevenEleven: (
    name: ('11시 11분', 'Eleven Eleven', '11時11分'),
    how: ('11시 11분에 기록', 'Log at 11:11', '11時11分に記録'),
    line: (
      '시계가 나란히 설 때\n소원 대신 향기를.',
      'The clock lined up,\nand you chose a scent.',
      '時計がそろった瞬間、\n願いごとより香りを。',
    ),
  ),
  Sticker.sameDayLastYear: (
    name: ('작년 오늘, 같은 향', 'Same Day, Last Year', '去年の今日と同じ香り'),
    how: ('1년 전 오늘의 향수를 다시 뿌리기', 'Wear what you wore a year ago today', '1年前の今日の香水をつける'),
    line: (
      '일 년을 돌아\n같은 향기 앞에 섰어요.',
      'A whole year around,\nback to this scent.',
      '1年まわって、\nまた同じ香りの前に。',
    ),
  ),
};

/// 남성 아바타에는 없는 룩의 짝.
const kStickerMaleHow = <Sticker, L3>{
  Sticker.commuteRunway: (
    '비즈니스 캐주얼 입고 5일 기록',
    'Log in business casual on 5 days',
    'ビジネス\u200Bカジュアルで5日記録',
  ),
  Sticker.bestGuest: ('댄디룩 입고 3일 기록', 'Log in a dandy look on 3 days', 'ダンディ\u200Bコーデで3日記録'),
  Sticker.heartAlert: ('캐주얼룩 입고 5일 기록', 'Log in a casual look on 5 days', 'カジュアル\u200Bコーデで5日記録'),
};

/// 스티커를 눌렀을 때의 도움말(묶음 전체 → 스티커마다).
const kStickerGroupHints = <StickerGroup, L3>{
  StickerGroup.weather: (
    '위치를 허용하거나 도시를 골라 두면 기록에 날씨가 함께 남아요. 그런 기록만 세요.',
    'Allow location or pick a city, and the weather is saved with each log. Only those logs count.',
    '位置情報を許可するか都市を選ぶと、記録に天気が残ります。その記録だけを数えます。',
  ),
  StickerGroup.places: (
    '기록할 때 고른 장소 태그로 세요.',
    'Counted from the place tags you add to a log.',
    '記録につけた場所タグで数えます。',
  ),
  StickerGroup.style: (
    '아바타를 꾸민 다음 기록을 남기면 그 모습으로 세요.',
    'Style your avatar, then save a log. The look saved with it counts.',
    'アバターを着替えてから記録すると、そのコーデで数えます。',
  ),
};
const kStickerHints = <Sticker, L3>{
  Sticker.toneOnTone: (
    '분홍은 플로럴, 초록은 그린, 하늘색은 아쿠아, 노랑은 시트러스, 갈색은 우디처럼 색과 어울리는 노트가 든 향수를 뿌리면 돼요.',
    'Pink suits floral, sage suits herbal, sky blue suits aquatic, yellow suits citrus, and brown suits woody. Wear a perfume with a note that goes with the color.',
    'ピンクはフローラル、緑はグリーン、水色はアクア、黄色はシトラス、茶色はウッディのように、色に合うノートの香水をつけてください。',
  ),
  Sticker.dyeFree: (
    '지금까지 기록한 머리색의 가짓수를 세요.',
    'Counts how many different hair colors you’ve logged with.',
    '記録した髪色の種類を数えます。',
  ),
  Sticker.shelfOpen: (
    '내 컬렉션에 담은 향수를 세요. 샘플도 함께 세요.',
    'Counts the perfumes in your collection, samples included.',
    'マイコレクションの香水を数えます。サンプルも含みます。',
  ),
  Sticker.noseTour: (
    '기록한 향수의 대표 노트로 세요. 시트러스, 플로럴, 우디처럼 계열이 다르면 하나씩 늘어요.',
    'Counted from the main notes of perfumes you log: citrus, floral, woody and so on.',
    '記録した香水の代表ノートで数えます。シトラス、フローラル、ウッディなど、系統ごとに1つです。',
  ),
  Sticker.niceToMeetMe: (
    '첫 기록에서 30일이 지나고 기록이 15개가 되면 만나요.',
    'It arrives 30 days after your first log, once you have 15 logs.',
    '最初の記録から30日たち、記録が15件になると会えます。',
  ),
  Sticker.weekPilgrim: (
    '하루도 쉬지 않고 7일 동안, 날마다 다른 향수를 뿌리면 붙어요. 쉬었다면 다시 시작하면 돼요.',
    'Seven days in a row, a different perfume each day. Missed one? Just start again.',
    '7日間続けて、毎日ちがう香水をつけるともらえます。休んだら、また始めれば大丈夫です。',
  ),
  Sticker.secretRecipe: (
    '약속 전 기록이나 데이트·모임·기념일 태그를 단 기록을 세요.',
    'Counts logs saved before a date, or tagged with a date, get-together or anniversary.',
    'デート前の記録や、デート・集まり・記念日のタグをつけた記録を数えます。',
  ),
  Sticker.fourSeasonsTogether: (
    '연간 구독은 시작하면 바로 붙고, 월간 구독과 평생 소장은 1년이 되는 날 붙어요.',
    'With the annual plan you get it right away. With monthly or lifetime, on your first anniversary.',
    '年額プランは始めるとすぐ、月額プランと永久ライセンスは1年になる日にもらえます。',
  ),
  Sticker.wiseNose: (
    '“살까 말까” 결과를 열어 본 향수를 세요.',
    'Counts the perfumes whose “Buy or skip?” result you’ve opened.',
    '「買う？やめる？」の結果を開いた香水を数えます。',
  ),
  Sticker.walletKeeper: (
    '“살까 말까” 결과를 열어 본 향수를 세요.',
    'Counts the perfumes whose “Buy or skip?” result you’ve opened.',
    '「買う？やめる？」の結果を開いた香水を数えます。',
  ),
};

/// {c} 캐릭터 이름, {n} 노트 계열.
const L3 kHintLikeCharacter = (
  '지금은 ‘{c}’. {n} 노트가 든 향수를 뿌려 보세요.',
  'Right now that’s ‘{c}’. Wear a perfume with {n} notes.',
  '今は「{c}」。{n}のノートが入った香水をつけてみてください。',
);
const L3 kHintMeetFirst = (
  '첫 향기 캐릭터를 만난 다음부터 도전할 수 있어요.',
  'You can try this after meeting your first Scent Character.',
  '最初の香りキャラに会ってから挑戦できます。',
);
