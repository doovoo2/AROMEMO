# 되돌리기 어려운 결정 기록

규칙은 `AGENTS.md` 8장. 실행하기 전에 여기서 상태를 확인하고, **✅ 확인됨**이 아니면 진행하지 않습니다.

| 결정 | 되돌리면 | 지금 답 | 상태(2026-12-16) |
| --- | --- | --- | --- |
| Play 계정 유형 | 조직 → 개인 불가. 새 계정 + 앱 이전 | 개인 | ✅ 전환 규정은 [공식](https://support.google.com/googleplay/android-developer/answer/16260648), 정산 보류는 [실제 사례](https://www.inflearn.com/community/questions/1859916) |
| Play 결제 프로필 유형·국가 | 기존 프로필에서 변경 불가 | 개인, 대한민국 | ✅ [구글 결제 센터](https://support.google.com/paymentscenter/answer/11543916), 위 공식 문서 |
| AdMob 계정 유형·국가 | 유형은 영구 설정(AdMob 화면 안내), 국가도 변경 불가(공식) | 개인, 대한민국 | ✅ 12-16 사용자 화면으로 확인: 개인, 대한민국 |
| AdMob 지급 이름 | 신원 확인 뒤 변경 불가([공식](https://support.google.com/admob/answer/2772306)) | 신분증의 실명 | ⬜ 광고를 넣을 때 사용자 확인(12-31에 출시 앱에서 광고를 뺌) |
| Apple 계정 유형 | 개인 → 조직은 Apple에 문의 | 개인(개인사업자는 개인 가입이 의무) | ✅ [공식](https://developer.apple.com/help/account/membership/program-enrollment/) |
| 사무실 계약 | 위약금, 주소 증빙 실패 | **지금은 하지 않음**(사용자 12-30). 법인으로 바꿀 때 구함 | ✅ 12-30: Play 개인 계정에 사무실 주소는 거절 사례가 대부분, 통과 1건(일본). 체크리스트 "구글 주소 증빙" |
| Play에 공개되는 주소 | 유료 판매를 켜고 출시하면 전체 주소가 공개되고 되돌리기 어려움 | 집 주소(사용자 12-30) | ⬜ **통신판매업 신고와 비공개 테스트 전에** 구글 정책을 다시 확인하고 정함(12-31: 공정위 사이트와 테스트 페이지에 먼저 보일 수 있음). 그때도 싫으면 아이폰부터 유료로 |
| Play 판매자용 결제 프로필 연결 | 한 번만 연결할 수 있고 해제·변경 불가. 바꾸려면 새 계정 + 앱 이전 | 개인, 대한민국, 본인 이름 | ⬜ 상품을 만들기 직전에 멈추고 화면을 함께 확인. [공식](https://support.google.com/googleplay/android-developer/answer/3092739)(12-31 다시 읽음) |
| 유럽경제지역·영국 출시 | 나중에 추가할 수 있음. 추가하면 "판매자"로 다시 신고해야 함 | 뺌(사용자 12-30). 법인 전환 때 다시 봄 | ✅ [공식](https://support.google.com/googleplay/android-developer/answer/17594752?hl=ko) |
| 앱 ID `com.aromemo.app` | 스토어에 올린 뒤 변경 불가 | 그대로 | ⬜ 첫 업로드 직전 확인 |
| Play 상품 ID·종류(구독/평생) | 만든 뒤 변경·재사용 제한 | 설계서 4-1 | ⬜ 만들기 직전 공식 문서 확인 |
| App Store 상품 ID | 저장한 뒤 변경 불가, 지워도 같은 이름을 다시 쓸 수 없음([공식](https://developer.apple.com/help/app-store-connect/reference/in-app-purchases-and-subscriptions/in-app-purchase-information)) | `aromemo_pro_monthly`, `aromemo_pro_annual`, `aromemo_pro_lifetime`(사용자 27-01-01) | ⬜ 이름은 정함. 저장 직전에 글자와 종류(구독·비소모성)를 화면에서 다시 확인 |
| 사업자등록 업종·개업일 | 정정 가능하나 감면·신고 기간에 영향 | 722000, 개업일은 2027년 1월 20일 전 | ⬜ 사용자 결정(12-26, 12-27: 126에 묻지 않고 진행). 신청하면 ✅로 바꿈 |
| 유튜브 광고 계약("미지의세계" 등) | 낸 돈을 돌려받기 어려움, 공개된 영상은 되돌릴 수 없음 | 미정. 공개 목표 2027-05-10~16 | ⬜ `briefs/2026-12-28-promotion-plan.md` 6장(앱 쪽 조건, 계약서에 넣을 것, 광고 표시)을 모두 확인한 뒤 |
