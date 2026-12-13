# T2 지시서 — 로그인 서버 함수(카카오·LINE 토큰 교환, 계정 삭제)

- **담당**: ChatGPT 6.3 Astra, effort **xhigh** (T3 Code: Codex `gpt-6.3-astra`, `reasoningEffort: xhigh`)
- **브랜치**: `feature/auth-functions`, **별도 워크트리**(T1이 `lib/`에서 동시에 작업 중). Opus 검수 뒤 합침
- **먼저 읽을 것**: `AGENTS.md`, `docs/briefs/2026-12-13-login-design.md`(특히 4·5·7장), 이 문서
- **선행**: npm 패키지 승인(`firebase-functions`, `firebase-admin`, `typescript`, 테스트 도구는 최소로 골라 승인 요청).
  **배포는 하지 않습니다.** Blaze 전환·비밀값 입력·배포는 Opus 검수 뒤 사용자가 하거나 사용자 승인 뒤에 합니다

## 목표

카카오·LINE 토큰을 서버에서 검증해 Firebase 맞춤 토큰을 발급하는 함수와, 계정을 서버에서 지우는 함수를 만듭니다.
앱 쪽 연결은 T3입니다. 네이버는 이번에 **조사만** 합니다.

## 할 일

### 1. 프로젝트 구성

- `functions/`(TypeScript, Node 22, Cloud Functions 2세대), 루트 `firebase.json`·`.firebaserc`(프로젝트 `aromemo`, functions만)
- `.gitignore`에 `functions/node_modules/`, `functions/lib/`, 비밀값이 들어갈 수 있는 `functions/.env*`, `functions/.secret.local` 추가
- 모든 함수: 지역 `asia-northeast3`, 최소 인스턴스 0, 최대 인스턴스 작게(예: 10), 메모리 256MiB, 제한 시간 짧게

### 2. `exchangeSocialToken` (callable)

- 입력 `{provider, token, nonce?}`. 허용 수단은 `kakao`, `line`. `naver`는 `unimplemented` 오류(V1 확인 전)
- 형식·길이 검사(토큰 길이 상한, nonce는 LINE에서 필수). 외부 호출은 Node 기본 `fetch` + 짧은 제한 시간
- **카카오**: `GET https://kapi.kakao.com/v1/user/access_token_info`(Bearer) → 200이고 `app_id`가 설정값 `KAKAO_APP_ID`와 같아야 함
  → uid `kakao:<id>`
- **LINE**: `POST https://api.line.me/oauth2/v2.1/verify`(`id_token`, `client_id` = 설정값 `LINE_CHANNEL_ID`, `nonce`)
  → 200이고 `iss`·`aud`·`exp`·`sub` 형식 확인 → uid `line:<sub>`. ID 토큰을 직접 해독해 믿지 않음
- `admin.auth().createCustomToken(uid, {sp: provider})` 반환. 이름·이메일·사진은 넣지 않음
- 맞춤 토큰 서명에 필요한 서비스 계정 권한(2세대 함수 기본 계정의 토큰 생성 권한)을 확인하고, 필요한 콘솔 설정을 보고서에 적음
- App Check: `enforceAppCheck: false`로 두고 토큰 유무만 확인할 수 있게 구성(설계 5장). 공개 출시 전에 true로 바꾸는 위치를 주석과 보고서에 적음

### 3. `deleteMyAccount` (callable)

- 로그인 필수. `request.auth.token.auth_time`이 5분 이내가 아니면 `failed-precondition`(앱이 다시 로그인하게)
- uid가 `kakao:`이면 `POST https://kapi.kakao.com/v1/user/unlink`, `Authorization: KakaoAK <KAKAO_ADMIN_KEY>`,
  `target_id_type=user_id`, `target_id=<회원번호>`. 이미 연결이 끊긴 경우는 성공으로 보고, 일시 오류면 계정을 지우지 않고 `unavailable`
- 결제 고객 삭제 자리(`deleteBillingCustomer(uid)`)를 함수로만 만들어 두고 지금은 아무것도 하지 않음(3단계 RevenueCat)
- 마지막에 `admin.auth().deleteUser(uid)`. 이미 없는 사용자는 성공으로 처리

### 4. 비밀값과 설정

- `KAKAO_ADMIN_KEY`: `defineSecret`. 값은 사용자가 `firebase functions:secrets:set`으로 직접 입력(보고서에 명령만 적음)
- `KAKAO_APP_ID`, `LINE_CHANNEL_ID`: 공개 값이므로 `defineString` 등 일반 설정
- 로그에 토큰·uid·외부 응답 본문을 남기지 않음. 남기는 것은 수단과 결과 종류뿐

### 5. 위치 원칙 테스트 넓히기

`test/location_privacy_test.dart`가 `functions/src`도 검사하게: 위도·경도 키(`lat`, `lon`, `latitude`, `longitude`, `lng`)가 없어야 함

### 6. 조사(코드 없이 보고)

- **V1 네이버**: 공식 문서(developers.naver.com의 로그인 API·프로필 API)에서
  (a) 접근 토큰이 어느 client_id에 발급됐는지 서버에서 확인하는 방법이 있는지
  (b) `/v1/nid/me`의 `id`가 앱마다 다른 값인지
  (c) 토큰 삭제(`grant_type=delete`)에 필요한 값
  을 문서 주소와 함께 보고. Opus 환경에서는 이 사이트를 읽지 못했음
- **V2 LINE**: LINE 로그인 채널에서 `POST /user/v1/deauthorize`용 채널 액세스 토큰을 받을 수 있는지

## 완료 기준(테스트)

1. 단위 테스트(외부 API와 Admin SDK는 가짜로)
   - 카카오: 정상, `app_id` 다름, 401, 시간 초과, 잘못된 형식 → 각각 올바른 오류
   - LINE: 정상, `aud` 다름, nonce 누락·불일치, 만료 → 각각 올바른 오류
   - 허용하지 않은 수단, 너무 긴 토큰 거부
   - uid 형식(`kakao:`, `line:`)과 클레임 `sp`, 이름·이메일 없음
   - `deleteMyAccount`: 로그인 없음 거부, `auth_time` 오래됨 거부, 카카오 연결 끊기 후 삭제 순서, 연결 끊기 일시 오류 시 계정 유지
   - 로그에 토큰 문자열이 나오지 않음
2. `npm run build`, `npm test` 통과. 가능하면 Functions 에뮬레이터에서 두 함수 호출 확인
3. Flutter 쪽: `flutter test test/location_privacy_test.dart` 통과, `flutter analyze` 영향 없음

## 하지 않을 것

배포, Blaze 전환, 비밀값 입력, 앱 코드(`lib/`) 수정, 네이버 구현, RevenueCat 연동, Hosting

## 보고

`AGENTS.md` 3장 4번 형식. 추가로:
- V1·V2 조사 결과와 문서 주소
- 사용자가 배포 전에 할 일(Blaze·예산 알림·비밀값 명령·서비스 계정 권한)과 배포 명령
- 추가한 npm 패키지와 버전
