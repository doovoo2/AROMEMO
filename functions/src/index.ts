import { initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { defineSecret, defineString } from "firebase-functions/params";
import { HttpsError, onCall, type CallableFunction } from "firebase-functions/v2/https";
import { billingIdFor, billingIdKey, deleteBillingCustomer, revenueCatSecretKey } from "./billing.js";
import {
  deauthorizeLine,
  deleteSocialInput,
  isObject,
  loginInput,
  revokeNaver,
  unlinkKakao,
  validNaverId,
  verifyKakao,
  verifyLine,
  verifyNaver,
} from "./social.js";

initializeApp();

export { appleAccountChanged } from "./apple.js";
export { countUsage } from "./usage.js";

const kakaoAppId = defineString("KAKAO_APP_ID");
const lineChannelId = defineString("LINE_CHANNEL_ID");
const naverClientId = defineString("NAVER_CLIENT_ID");
const kakaoAdminKey = defineSecret("KAKAO_ADMIN_KEY");
const lineChannelSecret = defineSecret("LINE_CHANNEL_SECRET");
const naverClientSecret = defineSecret("NAVER_CLIENT_SECRET");

const options = {
  region: "asia-northeast3",
  minInstances: 0,
  maxInstances: 10,
  memory: "256MiB",
  timeoutSeconds: 15,
  // SDK의 callable-request-verification 로그로 App Check 상태만 확인한다.
  // 공개 출시 전에 모든 함수에 대해 여기서 true로 변경한다.
  enforceAppCheck: false,
} as const;

// 함수들은 문자열 필드만 있는 객체 또는 null을 받는다.
function validEnvelope(body: unknown): boolean {
  if (!isObject(body) || !Object.hasOwn(body, "data") || Object.keys(body).length !== 1) {
    return false;
  }
  const { data } = body;
  if (data === null) return true;
  if (!isObject(data) || Object.hasOwn(data, "@type")) return false;
  return Object.values(data).every((value) => typeof value === "string");
}

// SDK는 핸들러 실행 전에 data 누락이나 잘못된 @type을 원문과 함께 기록한다.
// 이 경우 본문을 비우고 SDK가 거절하게 한다. Proxy로 배포 메타데이터와 run을 유지한다.
function safeBody<T>(callable: CallableFunction<unknown, T>) {
  return new Proxy(callable, {
    apply(target, _this, [req, res]: Parameters<typeof callable>) {
      if (!validEnvelope(req.body)) req.body = null;
      return target(req, res);
    },
  });
}

export const exchangeSocialToken = safeBody(onCall(options, async (request) => {
  const login = loginInput(request.data);
  const uid = login.provider === "kakao"
    ? await verifyKakao(login.token, kakaoAppId.value())
    : login.provider === "naver"
      ? await verifyNaver(login.token)
      : await verifyLine(login.token, login.nonce, lineChannelId.value());
  try {
    return await getAuth().createCustomToken(uid, { sp: login.provider });
  } catch {
    throw new HttpsError("unavailable", "Token creation failed.");
  }
}));

export const getBillingId = safeBody(onCall(
  { ...options, secrets: [billingIdKey] },
  async ({ auth, data }) => {
    if (!auth?.uid) throw new HttpsError("unauthenticated", "Sign in required.");
    if (data !== null && (!isObject(data) || Object.keys(data).length !== 0)) {
      throw new HttpsError("invalid-argument", "Unexpected billing data.");
    }
    return { billingId: billingIdFor(auth.uid, billingIdKey.value()) };
  },
));

export const deleteMyAccount = safeBody(onCall(
  {
    ...options,
    secrets: [kakaoAdminKey, lineChannelSecret, naverClientSecret, billingIdKey, revenueCatSecretKey],
  },
  async ({ auth, data }) => {
    if (!auth?.uid) throw new HttpsError("unauthenticated", "Sign in required.");
    const uid = auth.uid;
    if (uid.startsWith("kakao:")) {
      const input = deleteSocialInput(data, "kakao");
      const memberId = uid.slice("kakao:".length);
      if (!/^[1-9]\d*$/.test(memberId) || !Number.isSafeInteger(Number(memberId))) {
        throw new HttpsError("unavailable", "Invalid account identifier.");
      }
      const verifiedUid = await verifyKakao(input.token, kakaoAppId.value());
      if (verifiedUid !== uid) {
        throw new HttpsError("permission-denied", "Account mismatch.");
      }
      await unlinkKakao(memberId, kakaoAdminKey.value());
    } else if (uid.startsWith("naver:")) {
      const input = deleteSocialInput(data, "naver");
      const memberId = uid.slice("naver:".length);
      if (!validNaverId(memberId)) {
        throw new HttpsError("unavailable", "Invalid account identifier.");
      }
      const verifiedUid = await verifyNaver(input.token);
      if (verifiedUid !== uid) {
        throw new HttpsError("permission-denied", "Account mismatch.");
      }
      await revokeNaver(input.token, naverClientId.value(), naverClientSecret.value());
    } else if (uid.startsWith("line:")) {
      const input = deleteSocialInput(data, "line");
      const sub = uid.slice("line:".length);
      if (!/^U[0-9a-f]{32}$/.test(sub)) {
        throw new HttpsError("unavailable", "Invalid account identifier.");
      }
      const verifiedUid = await verifyLine(input.token, input.nonce, lineChannelId.value());
      if (verifiedUid !== uid) {
        throw new HttpsError("permission-denied", "Account mismatch.");
      }
      await deauthorizeLine(input.accessToken, sub, lineChannelId.value(), lineChannelSecret.value());
    } else {
      // 삭제 대상은 검증된 Firebase 인증 정보에서만 결정한다.
      if (data != null && (!isObject(data) || Object.keys(data).length !== 0)) {
        throw new HttpsError("invalid-argument", "Unexpected account data.");
      }
      const signedIn = auth.token.auth_time;
      const now = Math.floor(Date.now() / 1000);
      if (!Number.isSafeInteger(signedIn) || signedIn > now || now - signedIn > 300) {
        throw new HttpsError("failed-precondition", "Recent sign-in required.");
      }
    }
    await deleteBillingCustomer(uid);
    try {
      await getAuth().deleteUser(uid);
    } catch (error) {
      if (!isObject(error) || error.code !== "auth/user-not-found") {
        throw new HttpsError("unavailable", "Account deletion failed.");
      }
    }
    return { deleted: true };
  },
));
