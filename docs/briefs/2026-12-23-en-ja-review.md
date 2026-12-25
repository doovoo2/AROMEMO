# 영어·일본어 검수 (2026-12-23, Opus)

앱 화면과 스토어 문구는 `fix/en-ja-copy` 브랜치에서 바로 고쳤습니다(고친 내용은 그 커밋의 diff). 다시 들어오지 않게 `test/i18n_wording_test.dart`가 지킵니다.
이 문서에는 **고치지 않고 남긴 것**만 적습니다.

## 1. 웹 페이지(개인정보처리방침·이용약관·계정 삭제 안내·첫 페이지)

**12-25: 아래 80건을 저장소의 페이지에 모두 반영했습니다. 인터넷에는 아직 올리지 않았습니다(배포는 사용자 승인 뒤, 시행일도 그날로 바꿈).**

- 1번(환불 기한)은 "둘 다 지켜야 한다"가 맞습니다. 법제처 해석 14-0404(2014-07-24): 3개월과 30일 "중 어느 하나라도 경과하면 청약철회등이 불가능"(https://law.go.kr/expcInfoP.do?expcSeq=314906). 한국어는 법 조문 그대로 두고 영어·일본어의 "또는"을 고쳤습니다.
- 한국어도 바뀐 곳: 직접 고른 도시의 좌표가 날씨 API로 가는 것, 계정 삭제 때 카카오 회원 식별자를 보내는 것, 제3자 제공의 "법령에 따라 제공해야 하는 경우" 예외(일본어에만 있던 것을 세 언어에 같게).
- 고친 뒤 세 언어를 처음부터 다시 견줘 17건을 더 고쳤습니다(카카오 회원 식별자를 "보관하지 않는다"고 적은 곳, 영어 약관의 환불 예외·면책 범위, 일본어 외부 전송 표의 빠진 항목 등). 위치 권한도 도시도 고르지 않으면 기본 도시(서울)의 좌표가 날씨 API로 간다는 설명도 세 언어에 넣었습니다.
- 다시 틀어지지 않게 `test/hosting_pages_test.dart`가 지킵니다.

처음 기록(12-23): 공개된 법률 문서라 이번에는 손대지 않았습니다. 고치려면 한국어 원문과 하나씩 맞춘 뒤, 배포 승인을 따로 받습니다.
모두 80건이고, 대부분은 한국어에 있는 조건이나 문장이 번역에서 빠졌거나 표현이 어색한 것입니다. 아래 6가지가 먼저입니다.

| 먼저 볼 것 | 어디 | 내용 |
| --- | --- | --- |
| 1 | 이용약관 4조 | 환불 요청 기한. 한국어는 "3개월 이내, … 30일 이내"를 쉼표로 이었는데 영어·일본어는 "또는"으로 옮겨, 하나만 지켜도 되는 것으로 읽힘. 어느 쪽이 맞는지 전자상거래법 제17조 제3항으로 확인한 뒤 세 언어를 같게 맞출 것 |
| 2 | 이용약관 6조(영어) | 서비스 변경·종료를 미리 알린다는 약속이 영어에서는 "가능하면(Where reasonably practicable)"으로 약해짐 |
| 3 | 이용약관 7조(영어·일본어) | 기록 손실 책임을 지지 않는 조건 "이용자의 귀책 사유로"가 빠지거나 넓어짐 |
| 4 | 개인정보처리방침(한국어·영어) | 도시를 직접 고르면 그 도시의 좌표가 날씨 API로 간다는 설명이 없음(일본어에는 있음) |
| 5 | 개인정보처리방침(일본어) | "파기 절차 및 방법" 절이 없음 |
| 6 | 계정 삭제 안내(일본어) | "아래 이메일로 요청"이 "아래 이메일 주소에서 요청"으로 읽힘 |

원문·제안·이유 전체 목록(이유는 검수 도구가 영어로 적은 그대로):

### 개인정보처리방침 (41건)

| 언어 | 종류 | 지금 | 제안 | 이유 |
| --- | --- | --- | --- | --- |
| 영어 | 뜻 차이 | Approximate latitude and longitude rounded to two decimal places (~1 km) sent directly from your device over HTTPS to api.openweathermap.org to retrieve local weather for recommendations. | Approximate latitude and longitude rounded to two decimal places (~1 km), or the coordinates of the city you selected manually, sent directly from your device over HTTPS to api.openweathermap.org to retrieve weather for recommendations. | Same difference: only the Japanese page says the coordinates of a manually selected city are sent. |
| 영어 | 뜻 차이 | For signed-in accounts, deletion is requested from RevenueCat upon account deletion (processed asynchronously; backups expire under RevenueCat's policy). | Retained until the service agreement with RevenueCat ends or, for signed-in accounts, until deletion is requested from RevenueCat upon account deletion (processed asynchronously; backups expire under RevenueCat's policy). | Condition missing: '위탁 계약 종료 시 또는 로그인 계정의 경우 계정 삭제 시 삭제 요청'. |
| 영어 | 뜻 차이 | On-Device Records: Diary entries, photos, collections, layering records, avatar data, and settings are not transmitted to external servers and are stored only on your device, so deleting your account does not erase them. | (add an item to section 5) Deletion Method: Information in electronic form is deleted using technical methods that make it unrecoverable. | Sentence missing from section 5: '파기 방법: 전자적 파일 형태의 정보는 복구할 수 없는 기술적 방법으로 삭제합니다'. |
| 영어 | 뜻 차이 | Device model, OS information, App version, Firebase Installation ID, and error stack location. | Device model, OS information, App version, installation ID, and the location of the error (stack trace). | Korean says '설치 ID(설치 식별자), 오류 발생 위치(스택 트레이스)' and uses 'Firebase 설치 ID' only for Remote Config; English names a different identifier here. 'error stack location' is also not natural English. |
| 영어 | 뜻 차이 | (for example, 5 years for contract, withdrawal, and payment records and 3 years for consumer complaint and dispute records under Korean e-commerce law) | (for example, 5 years for contract, order-cancellation, and payment/supply records and 3 years for consumer complaint and dispute records under Korean e-commerce law) | minor: '공급' (supply) missing: '계약·청약철회 및 대금결제·공급 기록 5년'. English section 1 has 'payment/supply'. |
| 영어 | 뜻 차이 | (for example, 3 years for consumer dispute records) | (for example, 3 years for consumer complaint or dispute records) | minor: complaints missing: '소비자 불만 또는 분쟁 처리 기록 3년'. |
| 영어 | 뜻 차이 | When you choose to grant approximate location permission (Android ACCESS_COARSE_LOCATION) for weather-based recommendations, coordinates rounded to two decimal places (~1 km) are sent directly from your device to OpenWeather (Openweather Ltd, United Kingdom) at api.openweathermap.org. | Only when you grant approximate location permission (Android ACCESS_COARSE_LOCATION) for weather-based recommendations are your approximate coordinates, rounded to two decimal places (~1 km), sent directly from your device to OpenWeather (Openweather Ltd, United Kingdom) at api.openweathermap.org. | minor: 'only' is lost: '허용한 경우에 한하여'. Japanese has '場合に限り'. |
| 영어 | 뜻 차이 | Payment instrument information for in-app purchases is handled directly by Google Play or the applicable app store and is never received by the Operator. | If you allow approximate location for weather recommendations, your device sends weather requests directly to OpenWeather (Openweather Ltd, United Kingdom, https://openweather.co.uk/privacy-policy). Payment instrument information for in-app purchases is handled directly by Google Play or the applicable app store and is never received by the Operator. | minor: sentence missing in section 3: '날씨 추천에 대략적 위치 권한을 허용한 경우에는 이용자 기기에서 OpenWeather … 로 직접 날씨 요청을 보냅니다'. The fact is stated in sections 2 and 4-6. |
| 영어 | 뜻 차이 | Do not use LINE Login (use guest mode or another provider) or delete your account in Settings. | Do not use LINE Login (use guest mode or another provider) or delete your account in Settings. Only sign-in with a LINE account will be unavailable. | minor: effect of refusing is missing: '거부 시 LINE 계정 로그인만 제한됩니다'. |
| 영어 | 뜻 차이 | Decline or revoke location permission in your device settings and select a city manually in the App. | Decline or revoke location permission in your device settings. You can still use all features, including weather recommendations, by selecting a city manually in the App. | minor: effect of refusing is missing: '거부하더라도 … 날씨 추천을 포함한 모든 기능을 이용할 수 있습니다'. |
| 일본어 | 뜻 차이 | 10. 安全管理措置 | （10. の前に節を追加）個人情報の消去手続きおよび方法 — アカウント削除時: アプリ内で、またはメールでのご依頼によりアカウントを削除すると、Firebase Authenticationのアカウント記録を運用システムから直ちに削除し（Googleのバックアップからは、Googleのデータ削除ポリシーに従い一定期間内に完全に削除されます）、Kakaoの連携解除、Naverの連携解除（トークン失効）、LINEの連携権限取消、Googleの連携解除を行います。また、RevenueCatへ当該アカウントの顧客記録の削除を要請します（RevenueCatにて非同期で削除処理されます。アプリストアの定期購入は解約されません）。端末内のデータ: 日記・写真・コレクション・レイヤリング記録・アバター・設定は端末内のみに保存されるため、アカウントを削除しても消去されません。アプリ内で個別に削除するか、アプリを削除することで消去できます（利用者がご自身で作成したバックアップファイルを除きます）。消去方法: 電子ファイル形式の情報は、復元できない技術的方法で削除します。 | Korean section 6 '개인정보의 파기 절차 및 방법' has no Japanese counterpart (English has it as section 5). Not stated anywhere on the Japanese privacy page: '앱 스토어 구독은 해지되지 않습니다', '계정 삭제 시 함께 삭제되지 않습니다' (device data), '복구할 수 없는 기술적 방법으로 삭제합니다'. The first two are on the Japanese delete-account page. |
| 일본어 | 뜻 차이 | 本アプリ」）の提供に必要な最小限の情報のみを取り扱います。 | 本アプリ」）の提供に必要な最小限の情報のみを取り扱い、利用目的を達成した場合または保有期間が満了した場合は遅滞なく消去します。 | Duty missing: '목적 달성 또는 보유 기간 만료 시 지체 없이 파기합니다'. English has it. |
| 일본어 | 뜻 차이 | 運営者は、法令に基づく場合を除き、利用者の個人情報を第三者へ提供または販売しません。 | 運営者は、利用者の個人情報を第三者へ提供または販売しません。 | Added exception 'except where based on law'; Korean has none: '운영자는 이용자의 개인정보를 제3자에게 제공하거나 판매하지 않습니다'. The Japanese summary has no exception either. May be deliberate (usual Japanese policy wording); if so, add it to the other places too. |
| 일본어 | 뜻 차이 | アカウント識別子（Googleログイン時はメールアドレス・表示名・プロフィール写真URLを含む）、Firebase Remote Config用のFirebaseインストールIDおよびアプリ・端末の基本情報、アクセスログ、任意で有効化したエラー報告。 | （6-1に行を追加）拒否方法: ログインせずにゲストとして利用するか、アプリの設定でアカウントの削除およびエラー報告のオフを選択できます。アプリ起動時のRemote Configへの接続を含むすべての送信を希望しない場合は、アプリの利用を中止し削除できます（この場合、天気の自動取得・アカウント連携など一部の機能は利用できません）。 | Opt-out method and its effect are missing for Google in 6-1, though 6-2 and 6-3 have them. Korean 5-1 '거부 방법 및 영향: 로그인하지 않고 게스트로 이용하거나 … 앱 이용을 중단하고 앱을 삭제할 수 있으며, 이 경우 날씨 자동 조회·계정 연동 등 일부 기능을 이용할 수 없습니다'. English 4-1 has it. |
| 일본어 | 뜻 차이 | 同意が必要な地域（欧州経済領域・英国・スイス等）では、広告リクエスト前にGoogleの同意管理ツール（UMP）により同意を確認します。 | 同意が必要な地域（欧州経済領域・英国・スイス等）では、広告リクエスト前にGoogleの同意管理ツール（UMP）により同意を取得します。 | '同意を確認' is only checking consent; Korean says consent is obtained: '동의 도구(UMP)를 통해 동의를 받습니다'. |
| 일본어 | 뜻 차이 | 課金機能が有効なビルドにおいてアプリ起動時（無料利用者を含む）・購入・復元・アカウント削除時にHTTPS/TLSで送信され、PRO利用権確認、購入処理・復元およびアカウント削除時の顧客記録削除に利用されます。 | 課金機能が有効なビルドにおいてアプリ起動時（無料利用者を含む）・購入・復元・アカウント削除時にHTTPS/TLSで送信され、PRO利用権確認、購入処理・復元およびアカウント削除時の顧客記録削除に利用されます。保有期間は、委託契約の終了時まで、またはログインアカウントの場合はアカウント削除時に削除を要請するまでです（バックアップはRevenueCatのポリシーに従い一定期間内に削除されます）。 | Retention missing in 6-2: '위탁 계약 종료 시 또는 … 계정 삭제 시 삭제 요청(… 백업은 RevenueCat 정책에 따라 일정 기간 내 삭제)'. Section 1 covers account deletion but not the end of the contract or the backups. |
| 일본어 | 뜻 차이 | 端末モデル、OS情報、アプリバージョン、インストールID（インストール識別子）、エラー発生箇所。 | 端末モデル、OS情報、アプリバージョン、インストールID（インストール識別子）、エラー発生箇所（スタックトレース）。 | minor: '(스택 트레이스)' missing. |
| 일본어 | 뜻 차이 | アプリの削除または端末の初期化により端末から消去されます（利用者がご自身で作成したバックアップファイルを除きます）。 | 運営者はこの情報を保有しません。アプリの削除または端末の初期化により端末から消去されます（利用者がご自身で作成したバックアップファイルを除きます）。 | Sentence missing: '운영자는 이 정보를 보유하지 않습니다'. English has it. |
| 일본어 | 뜻 차이 | 例：契約・決済記録5年、苦情・紛争処理記録3年 | 例：契約・申込み撤回および代金決済・供給に関する記録5年、紛争処理記録3年 | Record types missing from the 5-year group: '계약·청약철회 및 대금결제·공급 기록 5년, 분쟁 처리 기록 3년'. |
| 일본어 | 뜻 차이 | また、アプリ内課金の決済手段情報はGoogle Play等のアプリストアが直接処理し、運営者は受け取りません。 | 天気に基づくおすすめのためにおおよその位置情報を許可した場合は、利用者の端末からOpenWeather（Openweather Ltd、英国、https://openweather.co.uk/privacy-policy）へ直接リクエストを送信します。また、アプリ内課金の決済手段情報はGoogle Play等のアプリストアが直接処理し、運営者は受け取りません。 | minor: same OpenWeather sentence missing in section 4. The fact is stated in sections 3, 6-3 and 9. |
| 일본어 | 뜻 차이 | アプリ内課金およびPRO利用権管理: PRO利用権の有無の確認、課金処理、購入の復元、返金・紛争対応およびアカウント削除時の顧客記録削除のため。 | アプリ内課金およびPRO利用権管理: PRO利用権の有無の確認、課金処理、購入の復元、返金に関するお問い合わせへの対応およびアカウント削除時の顧客記録削除のため。 | minor: purpose widened to disputes ('紛争対応'); Korean: '구매 복원 및 환불 문의 대응'. |
| 일본어 | 뜻 차이 | お問い合わせメール: アカウント削除の本人確認、返金・紛争処理およびお問い合わせへの回答のため。 | お問い合わせメール: アカウント削除のご依頼の確認、返金・紛争処理およびお問い合わせへの回答のため。 | minor: purpose narrowed to identity checks; Korean: '계정 삭제 요청 확인'. |
| 일본어 | 뜻 차이 | 法令やアプリ機能の変更に伴い本ポリシーを改定する場合は、改定内容および施行日を本ページに掲載してお知らせします。 | 法令・方針またはアプリ機能の変更に伴い本ポリシーを改定する場合は、改定内容および施行日を本ページに掲載してお知らせします。 | minor: '정책' missing: '법령·정책 또는 앱 기능의 변경으로'. |
| 한국어 | 뜻 차이 | 소수 둘째 자리(약 1km)로 반올림한 대략적 위도·경도 좌표(운영자 서버를 거치지 않고 기기에서 api.openweathermap.org로 직접 전송) | 소수 둘째 자리(약 1km)로 반올림한 대략적 위도·경도 좌표, 도시를 직접 선택한 경우에는 선택한 도시의 좌표(운영자 서버를 거치지 않고 기기에서 api.openweathermap.org로 직접 전송) | Only the Japanese page (section 9, destination 4) says '手動で都市を選択した場合は選択した都市の座標' is sent. Korean and English never mention it. The app code does send the chosen city's coordinates (lib/data/weather_fetcher_stub.dart). |
| 한국어 | 뜻 차이 | 카카오 액세스 토큰, 네이버 접근 토큰, LINE ID 토큰(계정 삭제 시 LINE 액세스 토큰) | 카카오 액세스 토큰(연결 끊기 시 카카오 회원 식별자), 네이버 접근 토큰, LINE ID 토큰(계정 삭제 시 LINE 액세스 토큰) | English 4-4 ('and user ID on account unlink') and Japanese 6-4 ('連携解除時は会員識別子') say the member ID is sent to Kakao when unlinking; the Korean page never says so. The server code does send it (functions/src/social.ts, unlinkKakao). The separate Kakao/NAVER sections themselves are deliberate (domestic companies for Korea). |
| 일본어 | 틀림 | 対象地域の無料利用者のみ表示されます | 対象地域の無料利用者にのみ表示されます | Particle に missing; as written the users are what is displayed. |
| 영어 | 어색함 | 3. Third-Party Provision, Sale, and Service Providers | 3. Disclosure to Third Parties, Sale, and Service Providers | 'Third-Party Provision' is a literal rendering of 제3자 제공; English policies say 'disclosure to' or 'sharing with' third parties. |
| 영어 | 어색함 | Payment, contract, and withdrawal records are retained as Google Play order records in accordance with applicable e-commerce law and accessed by the Operator via Google Play Console for the periods required by applicable law | Payment, contract, and order-cancellation (statutory withdrawal) records are retained as Google Play order records in accordance with applicable e-commerce law and accessed by the Operator via Google Play Console for the periods required by applicable law | Beside 'payment', a bare 'withdrawal records' reads as withdrawing money; Korean: '청약철회 기록'. The same phrase is in section 5. |
| 영어 | 어색함 | are stored only on your device and are not sent to the operator's servers. | are stored only on your device and are not sent to the Operator's servers. | The defined term is 'Operator' (capital) everywhere else, including later in this summary; 'The operator does not collect…' two lines below has the same problem. |
| 일본어 | 어색함 | 利用者が設定 → エラー報告を送信をオンにした場合のみ送信され、いつでもオフに戻せます。 | 利用者が「設定 → エラー報告を送信」をオンにした場合のみ送信され、いつでもオフに戻せます。 | 'を送信をオン' reads as a doubled-を mistake; on the page the label is set off only by italics (<em>). Put it in 「」, as the app does for 「購入を復元」. |
| 일본어 | 어색함 | また、設定 → エラー報告を送信のオフ切替、 | また、「設定 → エラー報告を送信」のオフへの切り替え、 | Label runs into the sentence without 「」; 'オフ切替' is clipped. |
| 일본어 | 어색함 | 子どもとして扱うよう求める設定をGoogleにあわせて送信します | 子どもとして扱うよう求める設定もあわせてGoogleに送信します | 'Googleにあわせて' reads as 'in line with Google'; Korean: 'Google에 함께 전달합니다'. |
| 일본어 | 어색함 | （広告SDKが収集する情報は第9項をご覧ください） | （広告SDKが収集する情報は8. をご覧ください） | Korean points to '10번' (자동 수집 장치), which is Japanese section 8, and the Japanese summary also points to 8. '第9項' is the external-transmission section (it repeats the same list, so not a dead reference) and is the only reference written '第…項'. |
| 일본어 | 어색함 | Google広告SDKの直接収集は8. 、端末からOpenWeatherへの直接リクエストは3. をご覧ください | Google広告SDKの直接収集は「8.」、端末からOpenWeatherへの直接リクエストは「3.」をご覧ください | '8. 、' leaves a period directly followed by a comma. |
| 일본어 | 어색함 | 位置情報権限許可時に端末から直接送信（運営者非経由） | 位置情報の権限を許可した場合に端末から直接送信（運営者のサーバーは経由しません） | '運営者非経由' is not a natural Japanese compound; the body text already says '運営者サーバーを経由せず'. |
| 일본어 | 어색함 | Kakaoログインの検証およびアカウント削除時の連携解除のためのみに送信し、運営者サーバーには保存しません。 | Kakaoログインの検証およびアカウント削除時の連携解除のためにのみ送信し、運営者サーバーには保存しません。 | 'のためのみに' is nonstandard; section 9 of the same page has the correct 'のためにのみ'. |
| 일본어 | 어색함 | Naverログインの検証およびアカウント削除時の連携解除（トークン失効）のためのみに送信し、運営者サーバーには保存しません。 | Naverログインの検証およびアカウント削除時の連携解除（トークン失効）のためにのみ送信し、運営者サーバーには保存しません。 | 'のためのみに' is nonstandard; use 'のためにのみ'. |
| 일본어 | 어색함 | 天気おすすめ機能でおおよその位置情報を許可した場合 | 天気に基づくおすすめ機能でおおよその位置情報を許可した場合 | '天気おすすめ' as a bare compound is unnatural (reads as recommending weather); other sentences use '天気に基づく香水おすすめ'. |
| 일본어 | 어색함 | 天気おすすめ機能での直接送信 | 天気に基づくおすすめ機能での直接送信 | Same: '天気おすすめ機能'. |
| 일본어 | 어색함 | アプリ内で都市を手動選択して天気おすすめ機能を利用できます。 | アプリ内で都市を手動で選択して、天気に基づくおすすめ機能を利用できます。 | Same: '天気おすすめ機能'. |
| 일본어 | 어색함 | 天気おすすめ表示のため、 | 天気に基づくおすすめの表示のため、 | Same: '天気おすすめ表示'. |

### 이용약관 (34건)

| 언어 | 종류 | 지금 | 제안 | 이유 |
| --- | --- | --- | --- | --- |
| 영어 | 뜻 차이 | Where reasonably practicable, advance notice of significant changes or discontinuation will be provided through the App or this website. | If a significant change to or discontinuation of the Service is planned, the Operator will give advance notice a reasonable period beforehand through the App or this website. | Duty weakened: 'where reasonably practicable' is not in the Korean, which promises notice: '합리적인 기간을 두고 앱 또는 안내 페이지를 통해 사전에 알립니다'. 'A reasonable period' is also missing. |
| 영어 | 뜻 차이 | The Operator is not responsible for loss of on-device data caused by device failure, app uninstallation, or failure to maintain backups. | The Operator is not responsible for loss of records caused by reasons attributable to the user, such as failure of the user's device, app uninstallation, or failure to maintain backups. | Condition missing: '이용자의 귀책 사유로 발생한 기록 손실'. English disclaims all such loss whatever the cause. |
| 영어 | 뜻 차이 | (requested within 3 months of supply, or within 30 days of when you became aware or could have become aware of the issue) | (requested within 3 months of supply and within 30 days of when you became aware or could have become aware of the issue) | English adds 'or', so meeting either limit is enough. Korean lists both limits with a comma and no 'or': '공급받은 날부터 3개월 이내, 그 사실을 안 날 또는 알 수 있었던 날부터 30일 이내 요청'. The operator must decide which is meant and write it the same way in all three; the text given here assumes both apply. |
| 영어 | 뜻 차이 | If the Service must be discontinued for technical or operational reasons, advance notice will be provided in accordance with Section 6, and handling upon discontinuation will follow applicable law. | If the Service must be discontinued for business, technical, or other reasons, advance notice will be provided in accordance with Section 6, and handling upon discontinuation will follow applicable law. | '경영상' is business/management, not operational, and '등' (other reasons) is missing: '경영상·기술상 사유 등으로'. |
| 영어 | 뜻 차이 | The Operator may update, modify, suspend, or discontinue all or part of the Service for improvements, maintenance, changes in third-party services, or technical and operational reasons. | The Operator may modify, suspend, or discontinue all or part of the Service for improvements, maintenance, policy changes of connected third-party services, or technical, business, or similar reasons. | '경영상' = business: '외부 연동 서비스의 정책 변경, 기술적·경영상 사유 등으로'. |
| 영어 | 뜻 차이 | and asked for your consent. If you do not agree, you may cancel before the renewal date. | and your consent will be obtained. If you do not agree, you may cancel at any time before the renewal date. | Korean says consent is obtained, not only requested: '이용자의 동의를 받습니다'. Japanese has '同意を得ます'. |
| 영어 | 뜻 차이 | provides the free version of the App so you can try core features before purchasing. | provides the free version of the App as a trial so you can check the features before purchasing. | 'core' is added and 'as a trial' is missing: '구매 전 기능을 미리 확인하실 수 있도록 무료 버전을 시험 사용으로 제공합니다'. |
| 영어 | 뜻 차이 | Weather-based fragrance recommendations and catalog note descriptions are provided for reference only and do not guarantee specific outcomes or complete accuracy. | Weather-based fragrance recommendations and the note and fragrance-family information in the catalog are provided for reference only, to help you choose, and do not guarantee specific outcomes or accuracy. | Fragrance families missing ('노트·계열 정보'); Korean guarantees no accuracy at all ('정확성을 보증하지 않습니다'), not only 'complete' accuracy. |
| 영어 | 뜻 차이 | Send abusive or automated requests to authentication servers or connected APIs in a way that disrupts the Service; | Repeatedly send abnormal requests to authentication servers or connected APIs in a way that disrupts the Service; | minor: 'automated' is added and 'repeatedly' is missing: '비정상적인 요청을 반복 보내'. |
| 영어 | 뜻 차이 | Impersonate another person or use another person's account without authorization; | Use another person's account or sign-in method without authorization; | minor: 'impersonate' is added and the sign-in method is missing: '타인의 계정이나 로그인 수단을 도용하는 행위'. |
| 영어 | 뜻 차이 | Reverse engineer, decompile, tamper with the App or server, or bypass security controls; | Reverse engineer, decompile, or tamper with the source code of the App or server without authorization, or bypass security controls; | 'Without authorization' missing: '소스코드를 무단으로 역설계, 디컴파일, 변조'. The list also lacks 'or' before 'tamper with'. |
| 일본어 | 뜻 차이 | 端末の故障、アプリの削除、バックアップ未実施など利用者の管理に起因するデータの消失について、運営者は責任を負いません。 | 端末の故障、アプリの削除、バックアップ未実施など利用者の責めに帰すべき事由により生じた記録の消失について、運営者は責任を負いません。 | Wider than the Korean '이용자의 귀책 사유로 발생한'. Article 4 of the Japanese terms already uses '責めに帰すべき事由' for the operator. |
| 일본어 | 뜻 차이 | （提供を受けた日から3か月以内、またはその事実を知った日もしくは知り得た日から30日以内のご請求） | （提供を受けた日から3か月以内、かつその事実を知った日または知り得た日から30日以内のご請求） | Same: 'または' added between the two limits; Korean has only a comma. The text given here assumes both apply. |
| 일본어 | 뜻 차이 | 技術上・運営上の理由により本サービスを終了する場合は、第6条に従い事前にお知らせし、サービス終了時の取扱いは関係法令に従います。 | 経営上・技術上の理由等により本サービスを終了する場合は、第6条に従い事前にお知らせし、サービス終了時の取扱いは関係法令に従います。 | '경영상' = 経営上, not 運営上, and '등' is missing: '경영상·기술상 사유 등으로'. |
| 일본어 | 뜻 차이 | 運営者は、機能改善、保守点検、外部連携サービスの仕様変更、その他技術上・運営上の理由により、本サービスの全部または一部を変更、一時中断、または終了することがあります。 | 運営者は、機能改善、保守点検、外部連携サービスのポリシー変更、その他技術上・経営上の理由により、本サービスの全部または一部を変更、一時中断、または終了することがあります。 | '정책 변경' is a policy change, not a specification change (仕様変更); '경영상' = 経営上. |
| 일본어 | 뜻 차이 | 重要な変更または終了を行う場合は、合理的な期間を設けて本アプリまたは本ページでお知らせします。 | 重要な変更または終了を予定している場合は、合理的な期間を設けて、本アプリまたは本ページで事前にお知らせします。 | 'In advance' missing: '사전에 알립니다'. |
| 일본어 | 뜻 차이 | バックアップファイルの管理についても利用者が責任を負います。 | バックアップファイルの管理および安全確保についても利用者が責任を負います。 | Security of the backup file missing: '백업 파일의 관리와 보안 또한 이용자의 책임입니다'. |
| 일본어 | 뜻 차이 | 端末の紛失・故障・初期化等によりデータが消失した場合 | 端末の紛失・破損・初期化等によりデータが消失した場合 | minor: '파손' is damage (破損); 故障 is a malfunction ('고장', used separately in article 7). |
| 일본어 | 뜻 차이 | の利用条件を定めるものです。 | の利用条件ならびに利用者と運営者の権利および義務を定めるものです。 | minor: rights and duties missing: '이용 조건과 권리·의무를 규정합니다'. |
| 일본어 | 뜻 차이 | 参考情報として提供するものであり、特定の効果や完全な正確性を保証するものではありません。 | 参考情報として提供するものであり、特定の結果や正確性を保証するものではありません。 | minor: '완전한' is not in the Korean, and '결과' is 結果, not 効果: '특정 결과나 정확성을 보증하지 않습니다'. |
| 일본어 | 뜻 차이 | 本アプリまたはサーバーの逆コンパイル、リバースエンジニアリング、改ざん、またはセキュリティ機構の回避 | 本アプリまたはサーバーのソースコードを無断でリバースエンジニアリング、逆コンパイル、改ざんする行為、またはセキュリティ機構を回避する行為 | minor: '무단으로' (無断で) and '소스코드' missing; the other list items end in '行為'. |
| 영어 | 어색함 | These Terms govern your use of Aromemo: My Fragrance Diary (“Service”), a fragrance diary application provided by 최윤석 (“Operator”). | These Terms govern your use of Aromemo: My Fragrance Diary (the “Service” or the “App”), a fragrance diary application provided by 최윤석 (the “Operator”). | The English terms use the capitalised 'the App' throughout but never define it; it is defined only in the privacy policy. |
| 영어 | 어색함 | payment is charged at the time of purchase without any introductory complimentary period. | payment is charged at the time of purchase, with no free trial. | 'introductory complimentary period' is not natural English; the usual term is 'free trial'. |
| 영어 | 어색함 | Because Aromemo PRO is digital content whose full access for the selected billing period (or full access for the Lifetime plan) is provided immediately upon purchase, | Because Aromemo PRO is digital content, and full access for the selected billing period (or for the Lifetime plan as a whole) is provided immediately upon purchase, | 'digital content whose full access … is provided' is ungrammatical in feel; the content does not own the access. |
| 영어 | 어색함 | uninstalling the App or losing, damaging, or resetting your device will result in data loss that the Operator cannot recover. | the Operator cannot recover your data if it is lost because you uninstall the App or because your device is lost, damaged, or reset. | 'data loss that the Operator cannot recover' is faulty (data is recovered, not loss); Korean is conditional: '데이터가 사라진 경우 운영자가 이를 복구할 수 없습니다'. |
| 영어 | 어색함 | belong to the Operator or its respective licensors. | belong to the Operator or the respective rights holders. | 'its respective licensors' misuses 'respective'; Korean: '운영자 또는 정당한 권리자에게 귀속됩니다'. |
| 일본어 | 어색함 | （アプリ設定の定期購入を管理からも移動できます） | （アプリ設定の「定期購入を管理」からも移動できます） | Button label set off only by italics (<em>), so the sentence reads as ungrammatical ('を管理からも'). |
| 일본어 | 어색함 | アプリ内の購入を復元機能により既存の購入を復元できます。 | アプリ内の「購入を復元」機能により既存の購入を復元できます。 | Button label set off only by italics (<em>), so the sentence reads as ungrammatical ('を復元機能により'). |
| 일본어 | 어색함 | 香水記録日記アプリ Aromemo: My Fragrance Diary | 香水の記録をつける日記アプリ Aromemo: My Fragrance Diary | Literal stacking of '향수 기록 일기 앱'; '香水記録日記' is not a natural Japanese compound. |
| 일본어 | 어색함 | プラン構成および決済即時の利用開始 | プラン構成および決済と同時の利用開始 | '決済即時の' is Korean-style ('결제 즉시'); the sentence below already uses '決済と同時に'. |
| 일본어 | 어색함 | すべての有料プランは、事前の無償利用期間なく決済と同時に有料利用が開始されます。 | すべての有料プランは、無料お試し期間を設けず、決済と同時に有料での利用が開始されます。 | '無償利用期間' is a literal '무상 이용 기간'; Japanese stores and terms say 無料お試し期間 or 無料トライアル. |
| 일본어 | 어색함 | 毎回の更新日に同一のアプリストアアカウントの決済手段で自動更新決済されます。 | 更新日ごとに自動的に更新され、同一のアプリストアアカウントの決済手段で決済されます。 | '自動更新決済される' is a literal '자동 갱신 결제됩니다'. |
| 일본어 | 어색함 | 実際の入金やカード取消が反映される時期は | 実際の入金やカード決済の取消しが反映される時期は | 'カード取消' (카드 취소) reads as cancelling the card itself. |
| 일본어 | 어색함 | Aromemo: My Fragrance Diary（以下「本サービス」）の利用条件を定めるものです。 | Aromemo: My Fragrance Diary（以下「本サービス」または「本アプリ」）の利用条件を定めるものです。 | Articles 3, 4, 5, 6 and 8 use '本アプリ', but the Japanese terms define only '本サービス'; '本アプリ' is defined only in the privacy policy. |

### 계정 삭제 안내 (4건)

| 언어 | 종류 | 지금 | 제안 | 이유 |
| --- | --- | --- | --- | --- |
| 일본어 | 틀림 | 以下のメールアドレスからアカウント削除を依頼できます。 | 以下のメールアドレス宛てにアカウント削除を依頼できます。 | 'から' means the user writes from that address; Korean: '아래 이메일로'. |
| 일본어 | 어색함 | （アプリ設定やアカウント削除確認ダイアログの定期購入を管理ボタンからも移動できます） | （アプリ設定やアカウント削除確認ダイアログの「定期購入を管理」ボタンからも移動できます） | Button label set off only by italics (<em>), so the sentence reads as ungrammatical ('を管理ボタン'). |
| 일본어 | 어색함 | 設定でオンにしていた場合のみ送信された記録（日記内容・写真パス・ユーザーID・位置情報は含まれません）は、最大90日後に自動削除されます。 | 設定でオンにした場合にのみ収集され（日記内容・写真パス・ユーザーID・位置情報は含まれません）、最大90日後に自動削除されます。 | '場合のみ送信された記録は' does not parse well; Korean: '직접 켠 경우에만 수집되며 … 자동 삭제됩니다'. |
| 일본어 | 어색함 | 個人情報の取り扱い全体についてはプライバシーポリシーをご確認ください。 | 個人情報の取扱い全般についてはプライバシーポリシーをご確認ください。 | All other pages spell the noun '取扱い'; '전반' is 全般. |

### 첫 페이지 (1건)

| 언어 | 종류 | 지금 | 제안 | 이유 |
| --- | --- | --- | --- | --- |
| 일본어 | 어색함 | 香水記録日記アプリ Aromemo: My Fragrance Diary のプライバシーポリシー、利用規約、アカウント削除のご案内をご覧いただけます。 | 香水の記録をつける日記アプリ Aromemo: My Fragrance Diary のプライバシーポリシー、利用規約、アカウント削除のご案内をご覧いただけます。 | Same as the terms page: '香水記録日記' is not a natural Japanese compound. |

## 2. 한국어 설명과 노트 목록이 서로 다른 향수

영어·일본어는 앱의 노트 목록과 맞습니다. 한국어 설명을 고칠지는 공식 노트를 확인한 뒤 정합니다.

| 향수 ID | 한국어 설명 | 앱의 노트 목록 |
| --- | --- | --- |
| `zoo_hummingbird` | 복숭아 | 자두 |
| `granhand_lily_owen` | 산딸기 | 야생 딸기 |
| `miumiu_miutine` | 산딸기 | 야생 딸기 |

## 3. 틀리지 않아 그대로 둔 것(취향)

- 평생 소장의 일본어가 화면에 따라 `永久ライセンス`와 `買い切り` 두 가지입니다.
- 통계 칸의 레이어링은 `重ね付け`, 다른 화면은 `レイヤリング`입니다.
- 로그인 버튼의 `Continue with`·`Login with`·`Log in with`는 각 회사 안내에 맞춘 표기라 서로 다릅니다.
