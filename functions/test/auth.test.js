import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import { EventEmitter } from "node:events";
import { test } from "node:test";
import { getAuth } from "firebase-admin/auth";
import { HttpsError } from "firebase-functions/v2/https";
import { deleteMyAccount, exchangeSocialToken } from "../lib/index.js";

const now = 1_800_000_000;
const kakao = { provider: "kakao", token: randomUUID() };
const member = { id: 12345678901, app_id: 1234, expires_in: 600 };
const uid = "kakao:" + member.id;
const line = {
  provider: "line",
  token: [randomUUID(), randomUUID(), randomUUID()].join("."),
  nonce: randomUUID(),
};
const claims = {
  iss: "https://access.line.me",
  sub: "U" + randomUUID().replaceAll("-", ""),
  aud: "5678",
  exp: now + 60,
  nonce: line.nonce,
};
const custom = randomUUID();
const auth = { uid, token: { auth_time: now } };
const signIn = (data) => exchangeSocialToken.run({ data });
const remove = (auth) => deleteMyAccount.run({ auth, data: null });

// 별도 테스트 프로세스에서만 난수와 가상 앱 ID를 쓴다. 실제 SDK 네트워크 호출은 없다.
process.env.KAKAO_APP_ID = String(member.app_id);
process.env.LINE_CHANNEL_ID = claims.aud;
process.env.KAKAO_ADMIN_KEY = randomUUID();

function setup(t, reply) {
  const actions = [];
  t.mock.method(Date, "now", () => now * 1000);
  const fetch = t.mock.method(globalThis, "fetch", async () => {
    actions.push("fetch");
    return typeof reply === "function" ? reply() : Response.json(reply);
  });
  const issue = t.mock.method(getAuth(), "createCustomToken", async () => {
    actions.push("issue");
    return custom;
  });
  const erase = t.mock.method(getAuth(), "deleteUser", async () => {
    actions.push("erase");
  });
  return { actions, fetch, issue, erase };
}

function fails(promise, code) {
  return assert.rejects(promise, (error) =>
    error instanceof HttpsError && error.code === code && error.details === undefined);
}

test("카카오는 Bearer로 앱을 확인하고 회원번호와 sp만 서명한다", async (t) => {
  const { actions, fetch, issue } = setup(t, { ...member, name: "ignored", email: "ignored" });
  assert.equal(await signIn(kakao), custom);
  assert.deepEqual(actions, ["fetch", "issue"]);
  const [url, init] = fetch.mock.calls[0].arguments;
  assert.equal(url, "https://kapi.kakao.com/v1/user/access_token_info");
  assert.equal(init.method, "GET");
  assert.equal(init.headers.Authorization, "Bearer " + kakao.token);
  assert.equal(init.redirect, "error");
  assert.ok(init.signal instanceof AbortSignal);
  assert.deepEqual(issue.mock.calls[0].arguments, [uid, { sp: "kakao" }]);
});

test("LINE은 채널과 nonce를 검증 API에 보내고 sub와 sp만 서명한다", async (t) => {
  const { actions, fetch, issue } = setup(t, { ...claims, picture: "ignored", email: "ignored" });
  assert.equal(await signIn(line), custom);
  assert.deepEqual(actions, ["fetch", "issue"]);
  const [url, init] = fetch.mock.calls[0].arguments;
  assert.equal(url, "https://api.line.me/oauth2/v2.1/verify");
  assert.equal(init.method, "POST");
  assert.equal(init.redirect, "error");
  assert.ok(init.signal instanceof AbortSignal);
  assert.ok(init.body instanceof URLSearchParams);
  assert.deepEqual(Object.fromEntries(init.body), {
    id_token: line.token, client_id: claims.aud, nonce: line.nonce,
  });
  assert.deepEqual(issue.mock.calls[0].arguments, ["line:" + claims.sub, { sp: "line" }]);
});

for (const [name, data] of [
  ["객체 아님", null],
  ["지원하지 않는 수단", { ...kakao, provider: "other" }],
  ["빈 토큰", { ...kakao, token: "" }],
  ["숫자 토큰", { ...kakao, token: 42 }],
  ["긴 토큰", { ...kakao, token: "a".repeat(8193) }],
  ["헤더 개행", { ...kakao, token: "a\r\nb" }],
  ["요청자가 넣은 uid", { ...kakao, uid }],
  ["LINE ID 토큰 형식", { ...line, token: kakao.token }],
  ["LINE nonce 누락", { provider: "line", token: line.token }],
  ["LINE nonce 공백", { ...line, nonce: " " }],
  ["LINE 긴 nonce", { ...line, nonce: "a".repeat(257) }],
]) {
  test(name + " 거부 시 외부 호출 없음", async (t) => {
    const { actions } = setup(t);
    await fails(signIn(data), "invalid-argument");
    assert.deepEqual(actions, []);
  });
}

test("네이버는 미구현으로 응답한다", async (t) => {
  const { actions } = setup(t);
  await fails(signIn({ ...kakao, provider: "naver" }), "unimplemented");
  assert.deepEqual(actions, []);
});

for (const [name, input, response] of [
  ["카카오 다른 앱", kakao, { ...member, app_id: member.app_id + 1 }],
  ["카카오 잘못된 회원번호", kakao, { ...member, id: "1234" }],
  ["카카오 정밀도를 잃는 회원번호", kakao, { ...member, id: 2 ** 53 }],
  ["카카오 만료", kakao, { ...member, expires_in: 0 }],
  ["LINE 다른 발급자", line, { ...claims, iss: "https://example.org" }],
  ["LINE 다른 채널", line, { ...claims, aud: "1234" }],
  ["LINE nonce 불일치", line, { ...claims, nonce: randomUUID() }],
  ["LINE nonce 없는 응답", line, { ...claims, nonce: undefined }],
  ["LINE 만료", line, { ...claims, exp: now }],
  ["LINE 만료 시각 형식", line, { ...claims, exp: String(now + 60) }],
  ["LINE 회원 식별자 형식", line, { ...claims, sub: "unknown" }],
]) {
  test(name + " 응답에는 서명하지 않는다", async (t) => {
    const { actions } = setup(t, response);
    await fails(signIn(input), "unauthenticated");
    assert.deepEqual(actions, ["fetch"]);
  });
}

for (const [name, input, reply, code] of [
  ["카카오 401", kakao, () => new Response(null, { status: 401 }), "unauthenticated"],
  ["LINE 400", line, () => new Response(null, { status: 400 }), "unauthenticated"],
  ["카카오 503", kakao, () => Response.json(member, { status: 503 }), "unavailable"],
  ["카카오 잘못된 JSON", kakao, () => new Response("{"), "unavailable"],
  ["LINE 응답 오류", line, () => Response.json(null), "unavailable"],
]) {
  test(name + " 발생 시 일반 오류를 반환한다", async (t) => {
    const { actions } = setup(t, reply);
    await fails(signIn(input), code);
    assert.deepEqual(actions, ["fetch"]);
  });
}

for (const [action, run, code] of [
  ["검증", () => signIn(kakao), "deadline-exceeded"],
  ["연결 해제", () => remove(auth), "unavailable"],
]) {
  test("카카오 " + action + " 시간 초과 시 Firebase 작업을 중단한다", async (t) => {
    const { actions, fetch } = setup(t);
    const timeout = t.mock.method(AbortSignal, "timeout", () => AbortSignal.abort());
    fetch.mock.mockImplementation(async (_, { signal }) => signal.throwIfAborted());
    await fails(run(), code);
    assert.deepEqual(timeout.mock.calls[0].arguments, [5000]);
    assert.equal(fetch.mock.callCount(), 1);
    assert.deepEqual(actions, []);
  });
}

test("인증 정보가 없으면 계정을 지울 수 없다", async (t) => {
  const { actions } = setup(t);
  await fails(remove(undefined), "unauthenticated");
  assert.deepEqual(actions, []);
});

for (const [reason, time] of [
  ["5분 초과", now - 301], ["미래", now + 1], ["누락", undefined], ["문자열", String(now)],
]) {
  test("인증 시각 " + reason + " 시 다시 로그인을 요구한다", async (t) => {
    const { actions } = setup(t);
    await fails(remove({ uid, token: { auth_time: time } }), "failed-precondition");
    assert.deepEqual(actions, []);
  });
}

test("삭제할 uid를 요청 본문으로 지정할 수 없다", async (t) => {
  const { actions } = setup(t);
  await fails(deleteMyAccount.run({ auth, data: { uid: "other" } }), "invalid-argument");
  assert.deepEqual(actions, []);
});

test("카카오 회원번호 형식이 잘못되면 연결 해제와 삭제를 하지 않는다", async (t) => {
  const { actions } = setup(t);
  await fails(remove({ ...auth, uid: "kakao:1.5" }), "unavailable");
  assert.deepEqual(actions, []);
});

test("인증 5분 경계에서 카카오 연결을 먼저 끊은 뒤 Firebase 사용자를 지운다", async (t) => {
  const { actions, fetch, erase } = setup(t, { id: member.id });
  assert.deepEqual(await remove({ uid, token: { auth_time: now - 300 } }), { deleted: true });
  assert.deepEqual(actions, ["fetch", "erase"]);
  const [url, init] = fetch.mock.calls[0].arguments;
  assert.equal(url, "https://kapi.kakao.com/v1/user/unlink");
  assert.equal(init.method, "POST");
  assert.equal(init.redirect, "error");
  assert.ok(init.headers.Authorization === "KakaoAK " + process.env.KAKAO_ADMIN_KEY);
  assert.deepEqual(Object.fromEntries(init.body), {
    target_id_type: "user_id", target_id: String(member.id),
  });
  assert.deepEqual(erase.mock.calls[0].arguments, [uid]);
});

for (const [name, reply] of [
  ["일시 오류", () => Response.json({ code: -101 }, { status: 503 })],
  ["다른 오류", () => Response.json({ code: -102 }, { status: 400 })],
  ["연결 끊김", () => { throw new TypeError(); }],
  ["다른 회원번호", () => Response.json({ id: member.id + 1 })],
  ["응답 손상", () => new Response("{")],
]) {
  test("카카오 연결 해제 중 " + name + " 발생 시 Firebase 계정을 보존한다", async (t) => {
    const { actions } = setup(t, reply);
    await fails(remove(auth), "unavailable");
    assert.deepEqual(actions, ["fetch"]);
  });
}

test("연결 해제 후 Firebase 삭제가 실패해도 재시도에서 이미 해제된 상태를 허용한다", async (t) => {
  const { actions, fetch, erase } = setup(t, { id: member.id });
  erase.mock.mockImplementationOnce(async () => {
    actions.push("erase failed");
    throw new Error();
  });
  await fails(remove(auth), "unavailable");
  assert.deepEqual(actions, ["fetch", "erase failed"]);
  fetch.mock.mockImplementationOnce(async () => {
    actions.push("already unlinked");
    return Response.json({ code: -101 }, { status: 400 });
  });
  assert.deepEqual(await remove(auth), { deleted: true });
  assert.deepEqual(actions, ["fetch", "erase failed", "already unlinked", "erase"]);
});

test("카카오 외 계정은 외부 호출 없이 지우고 이미 지운 사용자도 성공 처리한다", async (t) => {
  const { actions, erase } = setup(t);
  await remove({ ...auth, uid: "line:" + claims.sub });
  assert.deepEqual(actions, ["erase"]);
  erase.mock.mockImplementationOnce(async () => { throw { code: "auth/user-not-found" }; });
  assert.deepEqual(await remove({ ...auth, uid: "other" }), { deleted: true });
  assert.equal(erase.mock.callCount(), 2);
});

// .run()은 SDK의 요청 파싱과 검증 로그를 거치지 않으므로 HTTP 진입점도 호출한다.
async function post(body) {
  const req = {
    method: "POST", body, headers: { "content-type": "application/json" },
    header(name) { return this.headers[name.toLowerCase()]; },
  };
  const res = Object.assign(new EventEmitter(), {
    getHeader() {},
    setHeader() {},
    status(code) { this.code = code; return this; },
    send(payload) { this.payload = payload; this.emit("finish"); },
  });
  await exchangeSocialToken(req, res);
  return { code: res.code, payload: res.payload };
}

test("App Check 미제공 시에도 호출되며 잘못된 본문과 외부 오류를 로그에 남기지 않는다", async (t) => {
  const { issue, fetch, erase } = setup(t, member);
  const marker = randomUUID();
  const external = new Error([marker, uid, kakao.token, process.env.KAKAO_ADMIN_KEY].join(" "));
  const logs = [];
  const writes = [process.stdout, process.stderr].map((stream) =>
    t.mock.method(stream, "write", (chunk) => { logs.push(String(chunk)); return true; }));
  const failures = [];
  try {
    assert.deepEqual(await post({ data: kakao }), { code: 200, payload: { result: custom } });
    for (const malformed of [kakao, { data: { ...kakao, "@type": marker } }, { data: { nested: kakao } }]) {
      const response = await post(malformed);
      assert.equal(response.code, 400);
      failures.push(response.payload);
    }
    issue.mock.mockImplementationOnce(async () => { throw external; });
    failures.push((await post({ data: kakao })).payload);
    fetch.mock.mockImplementationOnce(async () => { throw external; });
    failures.push((await post({ data: line })).payload);
    fetch.mock.mockImplementationOnce(async () => Response.json({ msg: marker }, { status: 400 }));
    await fails(remove(auth), "unavailable");
    erase.mock.mockImplementationOnce(async () => { throw external; });
    await fails(remove(auth), "unavailable");
  } finally {
    for (const write of writes) write.mock.restore();
  }
  assert.ok(logs.some((entry) => entry.includes('"app":"MISSING"')));
  assert.equal(failures[3].error.status, "UNAVAILABLE");
  assert.equal(failures[4].error.status, "UNAVAILABLE");
  const output = logs.join("") + JSON.stringify(failures);
  for (const value of [kakao.token, line.token, line.nonce, uid, custom, marker, process.env.KAKAO_ADMIN_KEY]) {
    assert.ok(!output.includes(value));
  }
});
