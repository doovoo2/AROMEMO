# 출시 전에 빠져 있던 것 (2026-12-31 점검)

사용자 요청("더 점검하거나 체크할 것 없어?")으로 코드·일정·가입 절차를 다시 훑어 찾은 것입니다.
근거 등급: **공식**(원문을 직접 읽음) / **2차**(법률회사·업체 글) / **추론** / **미확인**.

## 1. 미국: 나이 신호를 받는 기능이 필요해 보임

> **사용자 결정(12-31)**: 미국은 이 기능을 넣은 뒤에 엽니다. 준비는 바로 시작합니다. 늦어지면 한국·일본을 먼저 냅니다.

12-28 진단에서 "할 일 미확인"으로 남긴 뒤 제출 점검표에 옮기지 않았습니다. 그사이 두 법이 시행됐거나 시행됩니다.

| 주 | 언제 | 개발자가 할 일 | 근거 |
| --- | --- | --- | --- |
| 텍사스 SB 2420 | 2026-06-04부터 적용 중(소송은 계속) | 앱과 **앱 안 상품마다** 나이 등급 넣기, 스토어가 주는 나이대·부모 동의 정보로 확인하는 장치, 약관·방침의 큰 변경이나 **새 결제·새 광고**를 넣기 전 스토어에 알리기, 확인이 끝나면 받은 나이 정보 지우기 | **공식**: [법 원문](https://capitol.texas.gov/tlodocs/89R/billtext/html/SB02420F.htm) 121.051~121.056, [Apple](https://developer.apple.com/support/age-assurance/). 소송 상황은 2차([SCOTUSblog](https://www.scotusblog.com/2026/07/supreme-court-allows-texas-to-enforce-law-requiring-age-verification-and-parental-consent-on-app/)) |
| 캘리포니아 AB 1043 | **2027-01-01** | 앱을 내려받아 처음 열 때 운영체제나 스토어에 나이대 신호를 요청. 작은 개발자나 어른용 앱을 뺀다는 말은 못 찾음. 벌금은 영향받은 아이 한 명당 최대 2,500달러(고의 7,500달러), 주 법무장관만 소송 | 시행일과 도구는 **공식**(Apple 위 문서). 의무와 벌금은 2차([Hunton](https://www.hunton.com/privacy-and-cybersecurity-law-blog/california-introduces-new-age-verification-requirements-for-software-applications)). 법 원문 사이트는 접속을 거부해 못 읽음 |
| 유타·루이지애나·앨라배마 | 2027년에 이어질 예정, 날짜는 자료마다 다름 | 비슷함 | Apple은 "준비 중", 앨라배마는 보류(**공식**) |

- Google은 이 기능을 의무로 정하지 않고 "법이 앱에 적용되는지는 개발자가 판단"하라고 합니다. **미국의 특정 주만 빼고 배포하는 기능은 주지 않습니다**([공식](https://support.google.com/googleplay/android-developer/answer/16569691)).
- 우리 앱에는 이미 "만 14세 미만" 처리(로그인·사용 숫자·오류 보고 막기)가 있어, 받은 신호를 여기에 잇는 방식이 맞아 보입니다(추론).
- 도구: Android는 Play Age Signals API(구글 공식 부품 하나 추가, **새 패키지 승인 필요**), iPhone은 Declared Age Range(애플 기본 기능, 권한 추가). 받은 나이는 저장하거나 분석에 쓰면 안 됩니다(공식 약관).
- 작은 일기 앱이 실제로 조사받을 가능성은 낮아 보입니다(추론). 그래도 만드는 부담이 크지 않아 넣고 엽니다. 늦어져서 미국을 업데이트로 여는 것은 나중에 바꿀 수 있는 선택입니다.

## 2. 일본: 판매자 표시 페이지가 필요 (「特定商取引法に基づく表記」)

12-15에 "5단계에서 따로 확인"으로 미룬 뒤 점검표에 없었습니다.

- 일본 소비자청: 해외 판매자가 일본에 팔아도, 회사가 아닌 개인이어도 법이 적용됩니다. 주소는 실제로 일하는 곳을 적습니다(**공식**: [해외 판매 문답](https://www.no-trouble.caa.go.jp/qa/foreign.html)).
- 이름·주소·전화번호는 "요청하면 지체 없이 알려 준다"고 적고 실제로 그렇게 하면 광고에서 뺄 수 있습니다(**공식**: [통신판매 광고 문답](https://www.no-trouble.caa.go.jp/qa/advertising.html)). 집 주소를 일본어 페이지에 그대로 싣지 않는 방법이 됩니다.
- 스토어가 결제를 대신하는 앱 안 상품에 그대로 적용되는지를 직접 다룬 공식 글은 못 찾았습니다(추론: 적용된다고 보고 준비).
- **27-01-01 초안을 만듦**: `hosting/public/ja/tokushoho/index.html`. 소비자청 글을 다시 읽어 확인한 것(**공식**, [광고 표시 사항](https://www.no-trouble.caa.go.jp/what/mailorder/advertising.html)과 위 문답):
  - 이름은 호적상 이름이나 등기 상호여야 하고 앱 이름만으로는 안 됩니다. 그래서 약관처럼 운영자 이름을 적었습니다.
  - 주소와 전화는 "요청하면 바로 알려 드린다"로 뺐습니다. **요청이 오면 사기 전에 판단할 수 있게 빨리 답해야** 합니다.
  - 반품 조건, 정기 구독 조건(자동 갱신, 1년 냈을 때의 어림값), 소프트웨어 동작 환경은 뺄 수 없어 모두 적었습니다.
  - 가격은 스토어 값과 어긋나지 않게 "앱 안 구매 화면에 세금을 포함해 표시"로 적었습니다(**추론**: 구매 화면과 이 페이지를 한 광고로 봄).
  - 빈 용량 300MB는 앱 크기(내려받을 때 약 64MB)에 여유를 둔 값입니다.
- 할 일(초안 전 메모): 일본어 페이지 1장(판매자, 가격, 결제 시기, 해지, 환불, 동작 환경)을 만들고 일본어 PRO 화면과 약관에서 연결. 1월 법률 페이지 배포에 함께 올림.

## 3. 가입 절차에 빠져 있던 것

| 할 일 | 왜 | 근거 |
| --- | --- | --- |
| **Google Play 수수료 15% 등급 신청** | 구독은 자동으로 15%지만, 평생 이용권 같은 다른 상품은 계정 그룹을 만들고 신청해야 15%. 신청한 날부터 적용되므로 첫 판매 전에 함 | 공식 [10632485](https://support.google.com/googleplay/android-developer/answer/10632485), [112622](https://support.google.com/googleplay/android-developer/answer/112622)(나라별로 새 요금표로 바뀌는 중) |
| **미국 세금 서류(W-8BEN)** | Google과 Apple 결제 정보에서 각각 온라인으로 작성. 개인 이름은 신분증과 같게. 번호는 본인만 입력 | 공식 [Google](https://support.google.com/googleplay/android-developer/answer/7163598), [Apple](https://developer.apple.com/kr/help/app-store-connect/provide-tax-information/tax-forms-overview/) |
| **영문 사업자등록증명**(27-01-01에 찾음) | Apple 한국 세금 양식에 사업자등록번호와 함께 냄. 90일 안에 발급한 것 | 공식 [Apple](https://developer.apple.com/help/app-store-connect/manage-tax-information/provide-tax-information) |
| RevenueCat과 Play 연결 | 서비스 계정 권한이 반영되기까지 최대 36시간. 상품 시험 전날까지 연결 | 12-15 설계서 |

## 4. 일정

- **설 연휴 2027-02-06(토)~02-09(화, 대체공휴일)** 이 "빠르면 2월 초·중순" 시작과 겹칩니다. 대행 업체와 신고·은행 업무가 쉬므로 2월 5일 전에 준비가 끝나지 않으면 **2월 10일 뒤 시작**으로 봅니다.
- Google 메모리 기준이 2027-02-15부터 적용됩니다. 4GB 폰에서 화면을 켠 상태 2GB, 뒤에 있을 때 1GB, 뒤에 있을 때 그림 200MB([공식](https://support.google.com/googleplay/android-developer/answer/18852573)). 다음 갤럭시 점검 때 우리 숫자를 잽니다.
- 서버 함수의 Node.js 22는 2027-04-30부터 지원 종료 단계, 2027-10-31 뒤에는 고쳐서 올릴 수 없습니다([공식](https://docs.cloud.google.com/functions/docs/runtime-support)). 출시 뒤 여름에 24로 올립니다.
- Flutter는 출시 전까지 올리지 않습니다(네이버 로그인 패키지가 다음 버전에서 막힌다는 경고가 있음).

## 5. 백업

- 아바타·병 그림의 **원본 약 22GB**(`D:\ComfyUI_dl`)는 이 PC의 D 드라이브에만 있습니다. 앱에 들어간 그림은 GitHub에 있지만, 원본이 없으면 옷 색 나누기나 새 옷을 같은 화풍으로 이어 만들기 어렵습니다. 외장 장치에 한 벌 더 둡니다. → **27-01-01에 `C:\ComfyUI_dl`과 Google Drive `AROMEMO\ComfyUI_dl`에 복사했습니다.**

## 6. 확인했고 문제없던 것

- 서버 함수 패키지의 알려진 보안 문제 0건, Android 대상 버전 API 36, 기계어 파일 5개 모두 16KB 기준 통과, 광고 흔적 없음(5cd257a).
- 전체 테스트 2,021개 통과, 분석 기준선 그대로.
