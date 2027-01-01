import { createPublicKey, verify, type JsonWebKeyInput, type KeyObject } from "node:crypto";
import { getAuth } from "firebase-admin/auth";
import { logger } from "firebase-functions/v2";
import { onRequest } from "firebase-functions/v2/https";
import { billingIdKey, deleteBillingCustomer, revenueCatSecretKey } from "./billing.js";
import { isObject } from "./social.js";

// Apple이 계정 변경을 알려 주는 주소다. 한국 개발자는 Services ID를 등록할 때 반드시 적어야 한다.
// https://developer.apple.com/documentation/signinwithapple/processing-changes-for-sign-in-with-apple-accounts
const issuer = "https://appleid.apple.com";
const audience = "com.aromemo.app";
const keysUrl = issuer + "/auth/keys";

class Invalid extends Error {}

let keys = new Map<string, KeyObject>();
let fetchedAt = 0;

async function appleKey(kid: string): Promise<KeyObject> {
  // 가짜 kid를 계속 보내도 Apple에 1분에 한 번만 묻는다.
  if (!keys.has(kid) && Date.now() - fetchedAt >= 60_000) {
    const response = await fetch(keysUrl, {
      method: "GET",
      redirect: "error",
      signal: AbortSignal.timeout(5000),
    });
    const body: unknown = response.ok ? await response.json() : null;
    if (!isObject(body) || !Array.isArray(body.keys)) throw new Error("keys");
    keys = new Map(body.keys.filter((key) => isObject(key) && key.kty === "RSA").map((key) =>
      [String(key.kid), createPublicKey({ key: key as JsonWebKeyInput["key"], format: "jwk" })]));
    fetchedAt = Date.now();
  }
  const key = keys.get(kid);
  if (!key) throw new Invalid();
  return key;
}

function decode(part: string): Record<string, unknown> {
  try {
    const value: unknown = JSON.parse(Buffer.from(part, "base64url").toString("utf8"));
    if (isObject(value)) return value;
  } catch {
    // 아래에서 같은 오류로 끝낸다.
  }
  throw new Invalid();
}

type AppleEvent = { type: string; sub: string; time: number };

export async function readAppleEvent(payload: unknown): Promise<AppleEvent> {
  if (typeof payload !== "string" || payload.length > 8192
    || !/^[\w-]+\.[\w-]+\.[\w-]+$/.test(payload)) throw new Invalid();
  const [head, body, signature] = payload.split(".") as [string, string, string];
  const { alg, kid } = decode(head);
  if (alg !== "RS256" || typeof kid !== "string") throw new Invalid();
  const signed = verify("RSA-SHA256", Buffer.from(`${head}.${body}`), await appleKey(kid),
    Buffer.from(signature, "base64url"));
  if (!signed) throw new Invalid();
  const claims = decode(body);
  if (claims.iss !== issuer || claims.aud !== audience) throw new Invalid();
  // 문서의 예시는 객체지만 실제로는 JSON 문자열로 오기도 한다.
  let events: unknown = claims.events;
  if (typeof events === "string") {
    try {
      events = JSON.parse(events);
    } catch {
      throw new Invalid();
    }
  }
  if (!isObject(events)) throw new Invalid();
  const { type, sub, event_time: time } = events;
  if (typeof type !== "string" || typeof sub !== "string" || !/^[\w.]{1,128}$/.test(sub)
    || typeof time !== "number" || !Number.isFinite(time)) throw new Invalid();
  return { type, sub, time: time > 1e11 ? time : time * 1000 };
}

export async function applyAppleEvent({ type, sub, time }: AppleEvent): Promise<string> {
  // 이메일을 받지 않으므로 이메일 전달 설정이 바뀐 알림은 할 일이 없다.
  if (type !== "consent-revoked" && type !== "account-deleted") return "ignored";
  let user;
  try {
    user = await getAuth().getUserByProviderUid("apple.com", sub);
  } catch (error) {
    if (isObject(error) && error.code === "auth/user-not-found") return "no-account";
    throw error;
  }
  // 늦게 온 알림이 그 뒤에 다시 로그인한 사람을 건드리지 않게 한다.
  if (Date.parse(user.metadata.lastSignInTime) > time) return "stale";
  if (type === "consent-revoked") {
    await getAuth().revokeRefreshTokens(user.uid);
    return "signed-out";
  }
  await deleteBillingCustomer(user.uid);
  await getAuth().deleteUser(user.uid);
  return "deleted";
}

export const appleAccountChanged = onRequest(
  {
    region: "asia-northeast3",
    minInstances: 0,
    maxInstances: 2,
    memory: "256MiB",
    timeoutSeconds: 15,
    invoker: "public",
    secrets: [billingIdKey, revenueCatSecretKey],
  },
  async (req, res) => {
    if (req.method !== "POST") {
      res.status(405).end();
      return;
    }
    try {
      const event = await readAppleEvent(isObject(req.body) ? req.body.payload : null);
      // 식별자와 알림 원문은 기록하지 않는다.
      logger.info("apple account event", { result: await applyAppleEvent(event) });
      res.status(200).end();
    } catch (error) {
      // 그 밖의 실패는 Apple이 다시 보낼 수 있게 503으로 답한다.
      res.status(error instanceof Invalid ? 400 : 503).end();
    }
  },
);
