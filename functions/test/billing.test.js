import assert from "node:assert/strict";
import { createHash, randomBytes, randomUUID } from "node:crypto";
import { test } from "node:test";
import { getAuth } from "firebase-admin/auth";
import { HttpsError } from "firebase-functions/v2/https";
import { billingIdFor } from "../lib/billing.js";
import { deleteMyAccount, getBillingId } from "../lib/index.js";

const key = randomBytes(32).toString("hex");
const secret = "sk_" + randomBytes(16).toString("hex");
const uid = randomUUID();
const auth = { uid, token: { auth_time: Math.floor(Date.now() / 1000) } };
const remove = () => deleteMyAccount.run({ auth, data: null });
const hasCode = (code) => (e) => e instanceof HttpsError && e.code === code;

process.env.BILLING_ID_KEY = key;
process.env.REVENUECAT_SECRET_KEY = secret;

test("결제 식별자 형식, 계정 분리, 고정 입력의 결과 해시", () => {
  const id = billingIdFor(uid, key);
  assert.ok(/^am_[0-9a-f]{32}$/.test(id));
  assert.ok(id === billingIdFor(uid, key));
  assert.ok(id !== billingIdFor(randomUUID(), key));
  const bytes = Buffer.from(Array.from({ length: 32 }, (_, i) => i));
  const known = billingIdFor(String.fromCharCode(65), bytes.toString("hex"));
  assert.equal(createHash("sha256").update(known).digest("hex"),
    "787099b356b4e84d3f014f1af5688a96643e7ff02c0ee6533ffca30280c2d4f9");
  for (const invalid of ["", key.slice(1), "F".repeat(64), "z".repeat(64), key + "0"]) {
    assert.throws(() => billingIdFor(uid, invalid), hasCode("unavailable"));
  }
});

test("결제 식별자 요청은 로그인된 빈 요청만 허용한다", async () => {
  await assert.rejects(getBillingId.run({ data: null }), hasCode("unauthenticated"));
  for (const data of [undefined, { uid }, { extra: "" }, 0, [], ""]) {
    await assert.rejects(getBillingId.run({ auth, data }), hasCode("invalid-argument"));
  }
  for (const data of [null, {}]) {
    const result = await getBillingId.run({ auth, data });
    assert.ok(result.billingId === billingIdFor(uid, key));
    assert.deepEqual(Object.keys(result), ["billingId"]);
  }
});

for (const status of [200, 404, 204, 302, 401, 429, 500, "timeout"]) {
  test("고객 삭제 결과에 따라 계정 삭제를 결정한다 · " + status, async (t) => {
    const actions = [];
    const timeout = t.mock.method(AbortSignal, "timeout", () =>
      status === "timeout" ? AbortSignal.abort() : new AbortController().signal);
    const fetch = t.mock.method(globalThis, "fetch", async (_, { signal }) => {
      actions.push("billing");
      signal.throwIfAborted();
      return { status, get body() { actions.push("read"); }, text() { actions.push("read"); } };
    });
    t.mock.method(getAuth(), "deleteUser", async () => actions.push("auth"));
    if (status === 200 || status === 404) {
      await remove();
      assert.deepEqual(actions, ["billing", "auth"]);
    } else {
      await assert.rejects(remove(), hasCode("unavailable"));
      assert.deepEqual(actions, ["billing"]);
    }
    const [url, init] = fetch.mock.calls[0].arguments;
    assert.ok(url === "https://api.revenuecat.com/v1/subscribers/" + billingIdFor(uid, key));
    assert.ok(init.headers.Authorization === "Bearer " + secret);
    assert.equal(init.method, "DELETE");
    assert.equal(init.redirect, "error");
    assert.deepEqual(timeout.mock.calls[0].arguments, [5000]);
  });
}

test("유효하지 않은 서버 설정으로 삭제 요청을 보내지 않는다", async (t) => {
  const fetch = t.mock.method(globalThis, "fetch", async () => {});
  const erase = t.mock.method(getAuth(), "deleteUser", async () => {});
  for (const name of ["BILLING_ID_KEY", "REVENUECAT_SECRET_KEY"]) {
    const saved = process.env[name];
    try {
      process.env[name] = "invalid";
      await assert.rejects(remove(), hasCode("unavailable"));
    } finally {
      process.env[name] = saved;
    }
  }
  assert.equal(fetch.mock.callCount() + erase.mock.callCount(), 0);
});

test("결제 요청과 외부 오류에서 민감한 값을 기록하거나 전달하지 않는다", async (t) => {
  const logs = [];
  const writes = [process.stdout, process.stderr].map((s) =>
    t.mock.method(s, "write", (chunk) => { logs.push(String(chunk)); return true; }));
  const values = [key, secret, uid, billingIdFor(uid, key)];
  t.mock.method(globalThis, "fetch", async () => { throw new Error(values.join(" ")); });
  t.mock.method(getAuth(), "deleteUser", async () => {});
  try {
    await getBillingId.run({ auth, data: null });
    await assert.rejects(remove(), (error) => {
      logs.push(JSON.stringify(error), error.message);
      return hasCode("unavailable")(error);
    });
  } finally {
    for (const write of writes) write.mock.restore();
  }
  assert.ok(!values.some((value) => logs.join("").includes(value)));
});
