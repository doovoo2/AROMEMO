# 미국 나이 확인 기능 (2026-12-31)

사용자 결정(12-31): 미국은 이 기능을 넣은 뒤에 엽니다. 준비는 바로 시작합니다. 왜 필요한지는 [빠져 있던 것](2026-12-31-launch-gaps.md) 1장.

## 하는 일

1. 앱을 열 때마다 한 번, 첫 화면을 그린 뒤 스토어에 묻습니다. 화면은 기다리지 않습니다.
2. **법에 따라 나이대를 알려야 하는 사람**(지금은 텍사스·캘리포니아)에게만 나이대를 요청합니다. 한국·일본에서는 창이 뜨지 않습니다.
3. 확실히 만 14세 미만이면 이미 있는 "만 14세 미만" 처리에 잇습니다: 로그인 막기, 사용 숫자·오류 보고 끄기, 새 옷 소식 끄기.
4. 받은 나이대는 저장하거나 보내지 않습니다. "만 14세 미만"이라는 결과만 기기에 남깁니다(다음에 인터넷 없이 열어도 지키기 위해).

| 스토어가 알린 것 | 앱 |
| --- | --- |
| 0~12세, 0~13세 | 만 14세 미만으로 처리. 본인이 "14세 이상"이라고 답해도 풀리지 않음 |
| 13~15세 | 14·15세도 섞여 있어 단정하지 않음. 지금처럼 로그인할 때 본인에게 물음 |
| 14세 이상 | 스토어가 막아 둔 것은 풀림. 본인이 미만이라고 답한 것은 남음 |
| 모름(법이 적용되지 않는 곳, 알리지 않음, 확인 전, 오류) | 지난번 결과를 그대로 둠. 없으면 지금처럼 본인에게 물음 |

일기·기록은 어느 경우에도 막지 않습니다. 앱에 나이 제한 내용이 없기 때문입니다.

## 코드

- 앱: `lib/core/store_age.dart`(판단), `lib/app.dart`의 `_storeAge`(부르는 때), `lib/state/providers.dart`의 `Under14Controller`(저장), `lib/features/auth/login_screen.dart`(로그인 막기).
- iPhone: `ios/Runner/StoreAge.swift`. iOS 26.4 이상에서 `requiredRegulatoryFeatures`에 `declaredAgeRangeRequired`가 있을 때만 `requestAgeRange(ageGates: 14, 18)`.
- Android: `StoreAge.kt`와 구글 부품 `com.google.android.play:age-signals:0.0.6`(12-31 사용자 승인). `MANDATORY_SHARING`일 때만 나이대를 요청합니다.
- 처리방침 3개 언어의 만 14세 미만 항목에 한 단락을 더했습니다(배포는 1월, 승인 뒤).
- 테스트: `test/store_age_test.dart`.

## 구글 부품을 살펴본 것

- 99KB, 새 권한 없음, 최소 Android 7.0(우리와 같음). 함께 필요한 세 부품(core-common, play-services-basement·tasks)은 이미 앱에 들어 있습니다(5cd257a APK에서 확인).
- 구글 설명: 이 부품은 데이터를 모으지 않음. 받은 나이는 나이에 맞는 화면과 법 준수에만 쓸 수 있고 광고·마케팅·분석에는 금지([약관](https://developer.android.com/google/play/age-signals/overview)).
- 아직 베타입니다. 출시 직전에 새 버전과 바뀐 점을 다시 봅니다.

## 계정이 생긴 뒤에만 할 수 있는 것

| 할 일 | 언제 |
| --- | --- |
| Apple에서 Declared Age Range 권한 켜고 `Runner.entitlements`에 `com.apple.developer.declared-age-range` 넣기. 빠지면 iPhone 출시 빌드가 멈춤(`validate_release_features.sh`) | Apple 가입 뒤 |
| iPhone 시험: 설정 > 개발자 > Sandbox Apple 계정 > 관리 > Age Assurance | Apple 가입 뒤 |
| Android 시험: Play에서 설치한 앱에서만 답이 옴. 라이선스 테스터 계정으로 확인 | 비공개 테스트 |
| Play Console "Age signals"에서 우리 기준 나이를 **14, 18**로 넣기. 13~15세 칸 대신 14세에서 정확히 나뉨. **1년에 한 번만 바꿀 수 있음** | Play 가입 뒤, 사용자 확인 받고 |
| Play 상품 3개에 나이 등급 넣기(텍사스 법 121.052). Apple 쪽은 앱 안 상품에 따로 넣는 곳을 문서에서 못 찾음(미확인) | 상품 만들 때 |
| 새 결제·광고, 처리방침의 큰 변경 전에 Play Console과 Apple에 알리고, 미성년자는 부모 동의 상태를 확인하는 코드 더하기 | 그런 변경을 할 때 |

## 남은 판단

- 부모가 앱 사용 동의를 거두면 Apple은 앱이 열리지 않게 합니다. Google은 Play Console 목록(설치 번호, 90일)으로 알려 주며, 앱을 막아 준다고는 쓰지 않았습니다. 설치 번호를 우리 서버에 모으지 않으므로 앱에서 따로 막지 못합니다. 개인정보를 더 모으지 않는 쪽을 골랐고, 미국을 열기 전에 안내를 다시 읽습니다.
- 이미 로그인한 사람이 나중에 만 14세 미만으로 알려지면 자동으로 로그아웃하지는 않습니다. 미국은 처음부터 이 기능이 들어간 버전으로 열어 드문 경우입니다.
