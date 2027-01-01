import assert from "node:assert/strict";
import { generateKeyPairSync, randomBytes, sign } from "node:crypto";
import { test } from "node:test";
import { getAuth } from "firebase-admin/auth";
import { appleAccountChanged } from "../lib/index.js";

// 별도 테스트 프로세스에서만 난수 키를 쓴다. 실제 네트워크 호출은 없다.
process.env.BILLING_ID_KEY = randomBytes(32).toString("hex");
process.env.REVENUECAT_SECRET_KEY = "sk_" + randomBytes(16).toString("hex");

const now = Date.now();
const sub = "000123.0123456789abcdef0123456789abcdef.0456";
const pair = generateKeyPairSync("rsa", { modulusLength: 2048 });
const other = generateKeyPairSync("rsa", { modulusLength: 2048 });
const jwks = { keys: [{ ...pair.publicKey.export({ format: "jwk" }), kid: "k1", alg: "RS256", use: "sig" }] };

const b64 = (value) => Buffer.from(JSON.stringify(value)).toString("base64url");
function jwt(events, { header = {}, claims = {}, key = pair.privateKey } = {}) {
  const body = [
    b64({ alg: "RS256", kid: "k1", ...header }),
    b64({ iss: "https://appleid.apple.com", aud: "com.aromemo.app", events, ...claims }),
  ].join(".");
  return body + "." + sign("RSA-SHA256", Buffer.from(body), key).toString("base64url");
}
const event = (type, time = now) => ({ type, sub, event_time: time });

function setup(t, { lastSignIn = now - 60_000, found = true, lookupError } = {}) {
  const actions = [];
  const logs = [];
  for (const level of ["log", "info", "warn", "error"]) {
    t.mock.method(console, level, (...args) => logs.push(args.join(" ")));
  }
  t.mock.method(globalThis, "fetch", async (url, init) => {
    if (url === "https://appleid.apple.com/auth/keys") {
      actions.push("keys");
      return Response.json(jwks);
    }
    assert.ok(url.startsWith("https://api.revenuecat.com/v1/subscribers/") && init.method === "DELETE");
    actions.push("billing");
    return new Response(null, { status: 200 });
  });
  t.mock.method(getAuth(), "getUserByProviderUid", async (provider, id) => {
    assert.deepEqual([provider, id], ["apple.com", sub]);
    if (lookupError) throw lookupError;
    if (!found) throw Object.assign(new Error(), { code: "auth/user-not-found" });
    return { uid: "uid-1", metadata: { lastSignInTime: new Date(lastSignIn).toUTCString() } };
  });
  t.mock.method(getAuth(), "revokeRefreshTokens", async (uid) => actions.push("signOut " + uid));
  t.mock.method(getAuth(), "deleteUser", async (uid) => actions.push("erase " + uid));
  return { actions, logs };
}

async function send(payload, { method = "POST", body = { payload } } = {}) {
  let status;
  await new Promise((resolve, reject) => {
    const res = {
      on: () => res,
      status: (code) => ((status = code), res),
      end: resolve,
    };
    Promise.resolve(appleAccountChanged({ method, body, headers: {} }, res)).catch(reject);
  });
  return status;
}
const acted = (actions) => actions.filter((action) => action !== "keys");

test("Apple 계정이 없어지면 결제 고객과 로그인 기록을 지운다", async (t) => {
  const { actions, logs } = setup(t);
  assert.equal(await send(jwt(event("account-deleted"))), 200);
  assert.deepEqual(acted(actions), ["billing", "erase uid-1"]);
  assert.ok(!logs.join("\n").includes(sub) && !logs.join("\n").includes("uid-1"));
});

test("연결만 끊으면 로그아웃시키고 계정은 지우지 않는다(문자열 events와 초 단위 시각도 읽는다)", async (t) => {
  const { actions } = setup(t);
  const events = JSON.stringify(event("consent-revoked", Math.floor(now / 1000)));
  assert.equal(await send(jwt(events)), 200);
  assert.deepEqual(acted(actions), ["signOut uid-1"]);
});

test("이메일 알림, 모르는 사람, 다시 로그인하기 전의 늦은 알림은 아무것도 바꾸지 않는다", async (t) => {
  const { actions } = setup(t, { lastSignIn: now + 60_000 });
  assert.equal(await send(jwt(event("email-disabled"))), 200);
  assert.equal(await send(jwt(event("account-deleted"))), 200);
  t.mock.restoreAll();
  const missing = setup(t, { found: false });
  assert.equal(await send(jwt(event("account-deleted"))), 200);
  assert.deepEqual([...acted(actions), ...acted(missing.actions)], []);
});

test("서명·앱·보낸 곳·형식이 다르면 400이고 계정을 찾지도 않는다", async (t) => {
  const { actions } = setup(t, { lookupError: new Error("must not be called") });
  const gone = event("account-deleted");
  const valid = jwt(gone);
  const [head, , signature] = valid.split(".");
  for (const payload of [
    undefined, "", "a.b", "x".repeat(9000), 42,
    jwt(gone, { key: other.privateKey }),
    jwt(gone, { header: { alg: "none" } }),
    jwt(gone, { header: { alg: "HS256" } }),
    jwt(gone, { header: { kid: "k2" } }),
    jwt(gone, { claims: { iss: "https://example.com" } }),
    jwt(gone, { claims: { aud: "com.example.app" } }),
    jwt("not json"),
    jwt({ ...gone, sub: "a/b" }),
    jwt({ type: "account-deleted", sub }),
    [head, b64({ iss: "https://appleid.apple.com", aud: "com.aromemo.app", events: gone }) + "AA", signature].join("."),
  ]) assert.equal(await send(payload), 400, String(payload).slice(0, 40));
  assert.equal(await send(valid, { method: "GET" }), 405);
  assert.equal(await send(valid, { body: null }), 400);
  // 모르는 kid가 계속 와도 공개 키를 1분에 한 번만 받는다.
  assert.ok(actions.length <= 1);
});

test("잠깐의 실패는 503으로 답해 Apple이 다시 보내게 한다", async (t) => {
  const { actions } = setup(t, { lookupError: new Error("offline") });
  assert.equal(await send(jwt(event("account-deleted"))), 503);
  assert.deepEqual(acted(actions), []);
});
