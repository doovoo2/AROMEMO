import assert from "node:assert/strict";
import { randomBytes, randomUUID } from "node:crypto";
import { EventEmitter } from "node:events";
import { test } from "node:test";
import { getAuth } from "firebase-admin/auth";
import { HttpsError } from "firebase-functions/v2/https";
import { deleteMyAccount, exchangeSocialToken } from "../lib/index.js";

const now = 1_800_000_000;
const kakao = { provider: "kakao", token: randomUUID() };
const member = { id: 12345678901, app_id: 1234, expires_in: 600 };
const kakaoUid = "kakao:" + member.id;
const naver = { provider: "naver", token: "AAAAO" + randomUUID().replaceAll("-", "") + "+/==" };
const naverId = "Naver_Id-0123456789+/=";
const naverProfile = { resultcode: "00", message: "success", response: { id: naverId } };
const naverUid = "naver:" + naverId;
const line = {
  provider: "line",
  token: [randomUUID(), randomUUID(), randomUUID()].join("."),
  nonce: randomUUID(),
};
const lineAccessToken = [randomUUID(), randomUUID(), randomUUID()].join(".");
const lineDelete = { ...line, accessToken: lineAccessToken };
const claims = {
  iss: "https://access.line.me",
  sub: "U" + randomUUID().replaceAll("-", ""),
  aud: "5678",
  exp: now + 60,
  nonce: line.nonce,
};
const lineUid = "line:" + claims.sub;
const googleUid = "google-user-123";
const channelToken = "stateless-" + randomUUID();
const custom = randomUUID();
const kakaoAuth = { uid: kakaoUid, token: { auth_time: now - 3600 } };
const naverAuth = { uid: naverUid, token: { auth_time: now - 3600 } };
const lineAuth = { uid: lineUid, token: { auth_time: now - 3600 } };
const googleAuth = { uid: googleUid, token: { auth_time: now } };
const signIn = (data) => exchangeSocialToken.run({ data });
const remove = (auth, data = null) => deleteMyAccount.run({ auth, data });

// 별도 테스트 프로세스에서만 난수와 가상 앱 ID를 쓴다. 실제 SDK 네트워크 호출은 없다.
process.env.KAKAO_APP_ID = String(member.app_id);
process.env.LINE_CHANNEL_ID = claims.aud;
process.env.NAVER_CLIENT_ID = "naver-client-" + randomUUID().slice(0, 8);
process.env.KAKAO_ADMIN_KEY = randomUUID();
process.env.LINE_CHANNEL_SECRET = randomUUID();
process.env.NAVER_CLIENT_SECRET = randomUUID();
process.env.BILLING_ID_KEY = randomBytes(32).toString("hex");
process.env.REVENUECAT_SECRET_KEY = "sk_" + randomBytes(16).toString("hex");

function setup(t, reply) {
  const actions = [];
  t.mock.method(Date, "now", () => now * 1000);
  const fetch = t.mock.method(globalThis, "fetch", async (url, init) => {
    if (init.method === "DELETE" && url.startsWith("https://api.revenuecat.com/v1/subscribers/")) {
      actions.push("billing");
      return new Response(null, { status: 200 });
    }
    actions.push("fetch");
    return typeof reply === "function" ? reply(url, init) : Response.json(reply);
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

function lineDeleteResponder(overrides = {}) {
  return (url, init) => {
    if (url === "https://api.line.me/oauth2/v2.1/verify" && init.method === "POST") {
      return overrides.idToken ? overrides.idToken(url, init) : Response.json(claims);
    }
    if (url.startsWith("https://api.line.me/oauth2/v2.1/verify?") && init.method === "GET") {
      return overrides.accessToken
        ? overrides.accessToken(url, init)
        : Response.json({ client_id: claims.aud, expires_in: 600, scope: "openid" });
    }
    if (url === "https://api.line.me/oauth2/v2.1/userinfo") {
      return overrides.owner ? overrides.owner(url, init) : Response.json({ sub: claims.sub });
    }
    if (url === "https://api.line.me/oauth2/v3/token") {
      return overrides.channelToken
        ? overrides.channelToken(url, init)
        : Response.json({ access_token: channelToken, token_type: "Bearer", expires_in: 900 });
    }
    if (url === "https://api.line.me/user/v1/deauthorize") {
      return overrides.deauthorize
        ? overrides.deauthorize(url, init)
        : new Response(null, { status: 204 });
    }
    throw new Error("Unexpected URL: " + url);
  };
}

function kakaoDeleteResponder(overrides = {}) {
  return (url, init) => {
    if (url === "https://kapi.kakao.com/v1/user/access_token_info") {
      return overrides.verify ? overrides.verify(url, init) : Response.json(member);
    }
    if (url === "https://kapi.kakao.com/v1/user/unlink") {
      return overrides.unlink ? overrides.unlink(url, init) : Response.json({ id: member.id });
    }
    throw new Error("Unexpected URL: " + url);
  };
}

function naverDeleteResponder(overrides = {}) {
  return (url, init) => {
    if (url === "https://openapi.naver.com/v1/nid/me") {
      return overrides.verify ? overrides.verify(url, init) : Response.json(naverProfile);
    }
    if (url === "https://nid.naver.com/oauth2.0/revoke") {
      return overrides.revoke
        ? overrides.revoke(url, init)
        : new Response(null, { status: 200 });
    }
    throw new Error("Unexpected URL: " + url);
  };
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
  assert.deepEqual(issue.mock.calls[0].arguments, [kakaoUid, { sp: "kakao" }]);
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
  assert.deepEqual(issue.mock.calls[0].arguments, [lineUid, { sp: "line" }]);
});

test("네이버는 Bearer로 프로필 API에서 id만 읽고 naver:<id>와 sp만 서명한다", async (t) => {
  const { actions, fetch, issue } = setup(t, {
    resultcode: "00",
    message: "success",
    response: { id: naverId, nickname: "ignored", email: "ignored@example.com", name: "ignored" },
  });
  assert.equal(await signIn(naver), custom);
  assert.deepEqual(actions, ["fetch", "issue"]);
  const [url, init] = fetch.mock.calls[0].arguments;
  assert.equal(url, "https://openapi.naver.com/v1/nid/me");
  assert.equal(init.method, "GET");
  assert.equal(init.headers.Authorization, "Bearer " + naver.token);
  assert.equal(init.redirect, "error");
  assert.ok(init.signal instanceof AbortSignal);
  assert.deepEqual(issue.mock.calls[0].arguments, [naverUid, { sp: "naver" }]);
});

for (const [name, data] of [
  ["객체 아님", null],
  ["지원하지 않는 수단", { ...kakao, provider: "other" }],
  ["빈 토큰", { ...kakao, token: "" }],
  ["숫자 토큰", { ...kakao, token: 42 }],
  ["긴 토큰", { ...kakao, token: "a".repeat(8193) }],
  ["헤더 개행", { ...kakao, token: "a\r\nb" }],
  ["요청자가 넣은 uid", { ...kakao, uid: kakaoUid }],
  ["카카오 nonce 포함", { ...kakao, nonce: line.nonce }],
  ["네이버 빈 토큰", { provider: "naver", token: "" }],
  ["네이버 nonce 포함", { ...naver, nonce: line.nonce }],
  ["네이버 추가 필드", { ...naver, uid: naverUid }],
  ["네이버 헤더 개행", { provider: "naver", token: "a\r\nb" }],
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

for (const [name, input, response] of [
  ["카카오 다른 앱", kakao, { ...member, app_id: member.app_id + 1 }],
  ["카카오 잘못된 회원번호", kakao, { ...member, id: "1234" }],
  ["카카오 정밀도를 잃는 회원번호", kakao, { ...member, id: 2 ** 53 }],
  ["카카오 만료", kakao, { ...member, expires_in: 0 }],
  ["네이버 resultcode 다름", naver, { ...naverProfile, resultcode: "024" }],
  ["네이버 response 누락", naver, { resultcode: "00", message: "success" }],
  ["네이버 id 빈 문자열", naver, { ...naverProfile, response: { id: "" } }],
  ["네이버 id 65자 초과", naver, { ...naverProfile, response: { id: "a".repeat(65) } }],
  ["네이버 id 형식 위반", naver, { ...naverProfile, response: { id: "bad id!" } }],
  ["네이버 id 숫자 타입", naver, { ...naverProfile, response: { id: 12345 } }],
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
  ["네이버 401", naver, () => new Response(null, { status: 401 }), "unauthenticated"],
  ["네이버 403", naver, () => new Response(null, { status: 403 }), "unauthenticated"],
  ["네이버 400", naver, () => new Response(null, { status: 400 }), "unavailable"],
  ["네이버 503", naver, () => Response.json(naverProfile, { status: 503 }), "unavailable"],
  ["네이버 잘못된 JSON", naver, () => new Response("{"), "unavailable"],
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

test("네이버 검증 시간 초과 시 Firebase 작업을 중단한다", async (t) => {
  const { actions, fetch } = setup(t);
  const timeout = t.mock.method(AbortSignal, "timeout", () => AbortSignal.abort());
  fetch.mock.mockImplementation(async (_, { signal }) => signal.throwIfAborted());
  await fails(signIn(naver), "deadline-exceeded");
  assert.deepEqual(timeout.mock.calls[0].arguments, [5000]);
  assert.equal(fetch.mock.callCount(), 1);
  assert.deepEqual(actions, []);
});

test("카카오 검증 시간 초과 시 Firebase 작업을 중단한다", async (t) => {
  const { actions, fetch } = setup(t);
  const timeout = t.mock.method(AbortSignal, "timeout", () => AbortSignal.abort());
  fetch.mock.mockImplementation(async (_, { signal }) => signal.throwIfAborted());
  await fails(signIn(kakao), "deadline-exceeded");
  assert.deepEqual(timeout.mock.calls[0].arguments, [5000]);
  assert.equal(fetch.mock.callCount(), 1);
  assert.deepEqual(actions, []);
});

test("카카오 연결 해제 시간 초과 시 Firebase 계정을 보존한다", async (t) => {
  const { actions, fetch } = setup(t);
  const timeout = t.mock.method(AbortSignal, "timeout", () => AbortSignal.abort());
  let step = 0;
  fetch.mock.mockImplementation(async (_, { signal }) => {
    step++;
    if (step === 1) {
      actions.push("verify");
      return Response.json(member);
    }
    return signal.throwIfAborted();
  });
  await fails(remove(kakaoAuth, kakao), "unavailable");
  assert.deepEqual(timeout.mock.calls[1].arguments, [5000]);
  assert.deepEqual(actions, ["verify"]);
});

test("인증 정보가 없으면 계정을 지울 수 없다", async (t) => {
  const { actions } = setup(t);
  await fails(remove(undefined), "unauthenticated");
  assert.deepEqual(actions, []);
});

for (const [reason, time] of [
  ["5분 초과", now - 301], ["미래", now + 1], ["누락", undefined], ["문자열", String(now)],
]) {
  test("Google 계정은 인증 시각 " + reason + " 시 다시 로그인을 요구한다", async (t) => {
    const { actions } = setup(t);
    await fails(remove({ uid: googleUid, token: { auth_time: time } }), "failed-precondition");
    assert.deepEqual(actions, []);
  });
}

for (const [name, data] of [
  ["uid 지정", { uid: "other" }],
  ["카카오 토큰 전달", kakao],
  ["네이버 토큰 전달", naver],
  ["LINE 토큰 전달", lineDelete],
  ["문자열 본문", "unexpected"],
]) {
  test("Google 계정 삭제 시 " + name + " 입력을 거부한다", async (t) => {
    const { actions } = setup(t);
    await fails(remove(googleAuth, data), "invalid-argument");
    assert.deepEqual(actions, []);
  });
}

test("Google 계정은 5분 경계에서 빈 입력으로 결제 고객부터 지우고 이미 지운 사용자도 성공 처리한다", async (t) => {
  const { actions, erase } = setup(t);
  assert.deepEqual(
    await remove({ uid: googleUid, token: { auth_time: now - 300 } }, {}),
    { deleted: true },
  );
  assert.deepEqual(actions, ["billing", "erase"]);
  assert.deepEqual(erase.mock.calls[0].arguments, [googleUid]);
  erase.mock.mockImplementationOnce(async () => { throw { code: "auth/user-not-found" }; });
  assert.deepEqual(await remove(googleAuth, null), { deleted: true });
  assert.equal(erase.mock.callCount(), 2);
});

for (const [name, authObj, data] of [
  ["카카오 빈 입력", kakaoAuth, null],
  ["카카오 빈 객체", kakaoAuth, {}],
  ["카카오 uid에 LINE 입력", kakaoAuth, lineDelete],
  ["카카오 uid에 네이버 입력", kakaoAuth, naver],
  ["카카오 추가 필드", kakaoAuth, { ...kakao, nonce: line.nonce }],
  ["카카오 빈 토큰", kakaoAuth, { provider: "kakao", token: "" }],
  ["네이버 빈 입력", naverAuth, null],
  ["네이버 빈 객체", naverAuth, {}],
  ["네이버 uid에 카카오 입력", naverAuth, kakao],
  ["네이버 uid에 LINE 입력", naverAuth, lineDelete],
  ["네이버 nonce 포함", naverAuth, { ...naver, nonce: line.nonce }],
  ["네이버 추가 필드", naverAuth, { ...naver, uid: naverUid }],
  ["네이버 빈 토큰", naverAuth, { provider: "naver", token: "" }],
  ["LINE 빈 입력", lineAuth, null],
  ["LINE 빈 객체", lineAuth, {}],
  ["LINE uid에 카카오 입력", lineAuth, kakao],
  ["LINE uid에 네이버 입력", lineAuth, naver],
  ["LINE accessToken 누락", lineAuth, line],
  ["LINE nonce 누락", lineAuth, { provider: "line", token: line.token, accessToken: lineAccessToken }],
  ["LINE 추가 필드", lineAuth, { ...lineDelete, uid: lineUid }],
  ["LINE ID 토큰 형식 오류", lineAuth, { ...lineDelete, token: kakao.token }],
  ["LINE accessToken 공백", lineAuth, { ...lineDelete, accessToken: "bad token" }],
]) {
  test("계정 삭제 시 " + name + "을 거부하고 외부 호출을 하지 않는다", async (t) => {
    const { actions } = setup(t);
    await fails(remove(authObj, data), "invalid-argument");
    assert.deepEqual(actions, []);
  });
}

test("카카오 회원번호 형식이 잘못되면 연결 해제와 삭제를 하지 않는다", async (t) => {
  const { actions } = setup(t);
  await fails(remove({ ...kakaoAuth, uid: "kakao:1.5" }, kakao), "unavailable");
  assert.deepEqual(actions, []);
});

test("LINE 식별자 형식이 잘못되면 검증과 삭제를 하지 않는다", async (t) => {
  const { actions } = setup(t);
  await fails(remove({ ...lineAuth, uid: "line:invalid" }, lineDelete), "unavailable");
  assert.deepEqual(actions, []);
});

for (const badUid of ["naver:", "naver:bad id!", "naver:" + "a".repeat(65)]) {
  test("네이버 식별자 형식(" + badUid.slice(0, 16) + ")이 잘못되면 검증과 삭제를 하지 않는다", async (t) => {
    const { actions } = setup(t);
    await fails(remove({ ...naverAuth, uid: badUid }, naver), "unavailable");
    assert.deepEqual(actions, []);
  });
}

test("카카오는 오래된 세션에서도 토큰 재확인 → 연결 끊기 → Firebase 삭제 순서를 지킨다", async (t) => {
  const { actions, fetch, erase } = setup(t, kakaoDeleteResponder());
  assert.deepEqual(await remove(kakaoAuth, kakao), { deleted: true });
  assert.deepEqual(actions, ["fetch", "fetch", "billing", "erase"]);
  const [verifyUrl, verifyInit] = fetch.mock.calls[0].arguments;
  assert.equal(verifyUrl, "https://kapi.kakao.com/v1/user/access_token_info");
  assert.equal(verifyInit.method, "GET");
  assert.equal(verifyInit.headers.Authorization, "Bearer " + kakao.token);
  const [unlinkUrl, unlinkInit] = fetch.mock.calls[1].arguments;
  assert.equal(unlinkUrl, "https://kapi.kakao.com/v1/user/unlink");
  assert.equal(unlinkInit.method, "POST");
  assert.equal(unlinkInit.redirect, "error");
  assert.equal(unlinkInit.headers.Authorization, "KakaoAK " + process.env.KAKAO_ADMIN_KEY);
  assert.deepEqual(Object.fromEntries(unlinkInit.body), {
    target_id_type: "user_id", target_id: String(member.id),
  });
  assert.deepEqual(erase.mock.calls[0].arguments, [kakaoUid]);
});

test("카카오 재확인 uid가 다르면 permission-denied로 거부하고 해제·삭제를 하지 않는다", async (t) => {
  const { actions } = setup(t, kakaoDeleteResponder({
    verify: () => Response.json({ ...member, id: member.id + 1 }),
  }));
  await fails(remove(kakaoAuth, kakao), "permission-denied");
  assert.deepEqual(actions, ["fetch"]);
});

for (const [name, reply] of [
  ["일시 오류", () => Response.json({ code: -101 }, { status: 503 })],
  ["다른 오류", () => Response.json({ code: -102 }, { status: 400 })],
  ["연결 끊김", () => { throw new TypeError(); }],
  ["다른 회원번호", () => Response.json({ id: member.id + 1 })],
  ["응답 손상", () => new Response("{")],
]) {
  test("카카오 연결 해제 중 " + name + " 발생 시 Firebase 계정을 보존한다", async (t) => {
    const { actions } = setup(t, kakaoDeleteResponder({ unlink: reply }));
    await fails(remove(kakaoAuth, kakao), "unavailable");
    assert.deepEqual(actions, ["fetch", "fetch"]);
  });
}

test("카카오 연결 해제 후 Firebase 삭제가 실패해도 재시도에서 이미 해제된 상태를 허용한다", async (t) => {
  let unlinkReply = () => Response.json({ id: member.id });
  const { actions, erase } = setup(t, kakaoDeleteResponder({ unlink: () => unlinkReply() }));
  erase.mock.mockImplementationOnce(async () => {
    actions.push("erase failed");
    throw new Error();
  });
  await fails(remove(kakaoAuth, kakao), "unavailable");
  assert.deepEqual(actions, ["fetch", "fetch", "billing", "erase failed"]);
  unlinkReply = () => {
    actions.push("already unlinked");
    return Response.json({ code: -101 }, { status: 400 });
  };
  assert.deepEqual(await remove(kakaoAuth, kakao), { deleted: true });
  assert.deepEqual(
    actions,
    ["fetch", "fetch", "billing", "erase failed", "fetch", "fetch", "already unlinked", "billing", "erase"],
  );
});

test("LINE은 ID 토큰 재확인 → 액세스 토큰 검증 → 주인 대조 → 채널 토큰 발급 → 권한 해제 → Firebase 삭제 순서를 지킨다", async (t) => {
  const { actions, fetch, erase } = setup(t, lineDeleteResponder());
  assert.deepEqual(await remove(lineAuth, lineDelete), { deleted: true });
  assert.deepEqual(actions, ["fetch", "fetch", "fetch", "fetch", "fetch", "billing", "erase"]);

  const [idUrl, idInit] = fetch.mock.calls[0].arguments;
  assert.equal(idUrl, "https://api.line.me/oauth2/v2.1/verify");
  assert.equal(idInit.method, "POST");
  assert.deepEqual(Object.fromEntries(idInit.body), {
    id_token: line.token, client_id: claims.aud, nonce: line.nonce,
  });

  const [accessUrl, accessInit] = fetch.mock.calls[1].arguments;
  assert.equal(
    accessUrl,
    "https://api.line.me/oauth2/v2.1/verify?access_token=" + encodeURIComponent(lineAccessToken),
  );
  assert.equal(accessInit.method, "GET");
  assert.equal(accessInit.redirect, "error");

  const [ownerUrl, ownerInit] = fetch.mock.calls[2].arguments;
  assert.equal(ownerUrl, "https://api.line.me/oauth2/v2.1/userinfo");
  assert.equal(ownerInit.method, "GET");
  assert.equal(ownerInit.redirect, "error");
  assert.equal(ownerInit.headers.Authorization, "Bearer " + lineAccessToken);

  const [tokenUrl, tokenInit] = fetch.mock.calls[3].arguments;
  assert.equal(tokenUrl, "https://api.line.me/oauth2/v3/token");
  assert.equal(tokenInit.method, "POST");
  assert.equal(tokenInit.redirect, "error");
  assert.deepEqual(Object.fromEntries(tokenInit.body), {
    grant_type: "client_credentials",
    client_id: claims.aud,
    client_secret: process.env.LINE_CHANNEL_SECRET,
  });

  const [deauthUrl, deauthInit] = fetch.mock.calls[4].arguments;
  assert.equal(deauthUrl, "https://api.line.me/user/v1/deauthorize");
  assert.equal(deauthInit.method, "POST");
  assert.equal(deauthInit.redirect, "error");
  assert.equal(deauthInit.headers.Authorization, "Bearer " + channelToken);
  assert.equal(deauthInit.headers["Content-Type"], "application/json");
  assert.deepEqual(JSON.parse(deauthInit.body), { userAccessToken: lineAccessToken });

  assert.deepEqual(erase.mock.calls[0].arguments, [lineUid]);
});

test("LINE 재확인 uid가 다르면 permission-denied로 거부하고 액세스 토큰 검증·해제·삭제를 하지 않는다", async (t) => {
  const { actions } = setup(t, lineDeleteResponder({
    idToken: () => Response.json({ ...claims, sub: "U" + "0".repeat(32) }),
  }));
  await fails(remove(lineAuth, lineDelete), "permission-denied");
  assert.deepEqual(actions, ["fetch"]);
});

for (const [name, reply] of [
  ["다른 채널", () => Response.json({ client_id: "9999", expires_in: 600 })],
  ["만료", () => Response.json({ client_id: claims.aud, expires_in: 0 })],
  ["400 거부", () => new Response(null, { status: 400 })],
]) {
  test("LINE 액세스 토큰 검증 실패(" + name + ") 시 채널 토큰 발급·해제·삭제를 하지 않는다", async (t) => {
    const { actions } = setup(t, lineDeleteResponder({ accessToken: reply }));
    await fails(remove(lineAuth, lineDelete), "unauthenticated");
    assert.deepEqual(actions, ["fetch", "fetch"]);
  });
}

for (const [name, reply] of [
  ["503 오류", () => new Response(null, { status: 503 })],
  ["400 거부", () => Response.json({ error: "invalid_client" }, { status: 400 })],
  ["빈 토큰", () => Response.json({ access_token: "", token_type: "Bearer", expires_in: 900 })],
  ["잘못된 token_type", () => Response.json({ access_token: channelToken, token_type: "Basic", expires_in: 900 })],
  ["만료 0", () => Response.json({ access_token: channelToken, token_type: "Bearer", expires_in: 0 })],
  ["연결 끊김", () => { throw new TypeError(); }],
]) {
  test("LINE Stateless 채널 토큰 발급 실패(" + name + ") 시 Firebase 계정을 보존한다", async (t) => {
    const { actions } = setup(t, lineDeleteResponder({ channelToken: reply }));
    await fails(remove(lineAuth, lineDelete), "unavailable");
    assert.deepEqual(actions, ["fetch", "fetch", "fetch", "fetch"]);
  });
}

for (const [name, reply] of [
  ["503 일시 오류", () => new Response(null, { status: 503 })],
  ["401 인증 오류", () => new Response(null, { status: 401 })],
  ["400 다른 메시지", () => Response.json({ message: "bad request" }, { status: 400 })],
  ["400 손상된 JSON", () => new Response("{", { status: 400 })],
  ["연결 끊김", () => { throw new TypeError(); }],
]) {
  test("LINE 권한 해제 실패(" + name + ") 시 Firebase 계정을 보존한다", async (t) => {
    const { actions } = setup(t, lineDeleteResponder({ deauthorize: reply }));
    await fails(remove(lineAuth, lineDelete), "unavailable");
    assert.deepEqual(actions, ["fetch", "fetch", "fetch", "fetch", "fetch"]);
  });
}

test("LINE 권한 해제가 이미 완료된 상태(400 invalid token)이면 Firebase 삭제를 계속한다", async (t) => {
  const { actions, erase } = setup(t, lineDeleteResponder({
    deauthorize: () => Response.json({ message: "invalid token" }, { status: 400 }),
  }));
  assert.deepEqual(await remove(lineAuth, lineDelete), { deleted: true });
  assert.deepEqual(actions, ["fetch", "fetch", "fetch", "fetch", "fetch", "billing", "erase"]);
  assert.deepEqual(erase.mock.calls[0].arguments, [lineUid]);
});

test("LINE 권한 해제 시간 초과 시 Firebase 계정을 보존한다", async (t) => {
  const { actions } = setup(t, lineDeleteResponder({
    deauthorize: (_, { signal }) => signal.throwIfAborted(),
  }));
  const timeout = t.mock.method(AbortSignal, "timeout", () => AbortSignal.abort());
  await fails(remove(lineAuth, lineDelete), "unavailable");
  assert.deepEqual(timeout.mock.calls[4].arguments, [5000]);
  assert.deepEqual(actions, ["fetch", "fetch", "fetch", "fetch", "fetch"]);
});

test("LINE 액세스 토큰의 주인이 본인이 아니면 해제·삭제를 하지 않는다", async (t) => {
  const { actions } = setup(t, lineDeleteResponder({
    owner: () => Response.json({ sub: "U" + "0".repeat(32) }),
  }));
  await fails(remove(lineAuth, lineDelete), "permission-denied");
  assert.deepEqual(actions, ["fetch", "fetch", "fetch"]);
});

for (const [name, reply, code] of [
  ["503 오류", () => new Response(null, { status: 503 }), "unavailable"],
  ["403 거부", () => new Response(null, { status: 403 }), "unauthenticated"],
]) {
  test("LINE 토큰 주인 확인 실패(" + name + ") 시 해제·삭제를 하지 않는다", async (t) => {
    const { actions } = setup(t, lineDeleteResponder({ owner: reply }));
    await fails(remove(lineAuth, lineDelete), code);
    assert.deepEqual(actions, ["fetch", "fetch", "fetch"]);
  });
}

test("네이버는 오래된 세션에서도 토큰 재확인 → 토큰 폐기(200 빈 본문) → Firebase 삭제 순서를 지킨다", async (t) => {
  const { actions, fetch, erase } = setup(t, naverDeleteResponder());
  assert.deepEqual(await remove(naverAuth, naver), { deleted: true });
  assert.deepEqual(actions, ["fetch", "fetch", "billing", "erase"]);
  const [verifyUrl, verifyInit] = fetch.mock.calls[0].arguments;
  assert.equal(verifyUrl, "https://openapi.naver.com/v1/nid/me");
  assert.equal(verifyInit.method, "GET");
  assert.equal(verifyInit.headers.Authorization, "Bearer " + naver.token);
  const [revokeUrl, revokeInit] = fetch.mock.calls[1].arguments;
  assert.equal(revokeUrl, "https://nid.naver.com/oauth2.0/revoke");
  assert.equal(revokeInit.method, "POST");
  assert.equal(revokeInit.redirect, "error");
  assert.ok(revokeInit.body instanceof URLSearchParams);
  assert.deepEqual(Object.fromEntries(revokeInit.body), {
    client_id: process.env.NAVER_CLIENT_ID,
    client_secret: process.env.NAVER_CLIENT_SECRET,
    token: naver.token,
    token_type_hint: "access_token",
  });
  assert.deepEqual(erase.mock.calls[0].arguments, [naverUid]);
});

test("네이버 재확인 uid가 다르면 permission-denied로 거부하고 폐기·삭제를 하지 않는다", async (t) => {
  const { actions } = setup(t, naverDeleteResponder({
    verify: () => Response.json({ ...naverProfile, response: { id: "other-naver-id" } }),
  }));
  await fails(remove(naverAuth, naver), "permission-denied");
  assert.deepEqual(actions, ["fetch"]);
});

for (const [name, reply] of [
  ["401 인증 오류", () => Response.json({ error: "unauthorized_client" }, { status: 401 })],
  ["400 요청 오류", () => Response.json({ error: "invalid_request" }, { status: 400 })],
  ["503 일시 오류", () => new Response(null, { status: 503 })],
  ["연결 끊김", () => { throw new TypeError(); }],
]) {
  test("네이버 토큰 폐기 실패(" + name + ") 시 Firebase 계정을 보존한다", async (t) => {
    const { actions } = setup(t, naverDeleteResponder({ revoke: reply }));
    await fails(remove(naverAuth, naver), "unavailable");
    assert.deepEqual(actions, ["fetch", "fetch"]);
  });
}

test("네이버 토큰 폐기 시간 초과 시 Firebase 계정을 보존한다", async (t) => {
  const { actions } = setup(t, naverDeleteResponder({
    revoke: (_, { signal }) => signal.throwIfAborted(),
  }));
  const timeout = t.mock.method(AbortSignal, "timeout", () => AbortSignal.abort());
  await fails(remove(naverAuth, naver), "unavailable");
  assert.deepEqual(timeout.mock.calls[1].arguments, [5000]);
  assert.deepEqual(actions, ["fetch", "fetch"]);
});

for (const envKey of ["NAVER_CLIENT_ID", "NAVER_CLIENT_SECRET"]) {
  test("네이버 설정(" + envKey + ")이 비어 있으면 폐기 호출 없이 계정을 보존한다", async (t) => {
    const previous = process.env[envKey];
    process.env[envKey] = "";
    try {
      const { actions } = setup(t, naverDeleteResponder());
      await fails(remove(naverAuth, naver), "unavailable");
      assert.deepEqual(actions, ["fetch"]);
    } finally {
      process.env[envKey] = previous;
    }
  });
}

// .run()은 SDK의 요청 파싱과 검증 로그를 거치지 않으므로 HTTP 진입점도 호출한다.
async function post(fn, body) {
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
  await fn(req, res);
  return { code: res.code, payload: res.payload };
}

test("App Check 미제공 시에도 호출되며 잘못된 본문과 외부 오류·비밀값을 로그에 남기지 않는다", async (t) => {
  const { issue, fetch, erase } = setup(t, member);
  const marker = randomUUID();
  const external = new Error([
    marker,
    kakaoUid,
    naverUid,
    lineUid,
    kakao.token,
    naver.token,
    line.token,
    line.nonce,
    lineAccessToken,
    channelToken,
    process.env.KAKAO_ADMIN_KEY,
    process.env.LINE_CHANNEL_SECRET,
    process.env.NAVER_CLIENT_SECRET,
  ].join(" "));
  const logs = [];
  const writes = [process.stdout, process.stderr].map((stream) =>
    t.mock.method(stream, "write", (chunk) => { logs.push(String(chunk)); return true; }));
  const failures = [];
  try {
    assert.deepEqual(
      await post(exchangeSocialToken, { data: kakao }),
      { code: 200, payload: { result: custom } },
    );
    for (const malformed of [
      kakao,
      { data: { ...kakao, "@type": marker } },
      { data: { ...naver, "@type": marker } },
      { data: { nested: kakao } },
      { data: { ...lineDelete, "@type": marker } },
    ]) {
      const response = await post(exchangeSocialToken, malformed);
      assert.equal(response.code, 400);
      failures.push(response.payload);
      const delResponse = await post(deleteMyAccount, malformed);
      assert.equal(delResponse.code, 400);
      failures.push(delResponse.payload);
    }
    issue.mock.mockImplementationOnce(async () => { throw external; });
    failures.push((await post(exchangeSocialToken, { data: kakao })).payload);
    fetch.mock.mockImplementationOnce(async () => { throw external; });
    failures.push((await post(exchangeSocialToken, { data: line })).payload);
    fetch.mock.mockImplementationOnce(async () => { throw external; });
    failures.push((await post(exchangeSocialToken, { data: naver })).payload);

    fetch.mock.mockImplementation(kakaoDeleteResponder({
      unlink: () => Response.json({ msg: marker }, { status: 400 }),
    }));
    await fails(remove(kakaoAuth, kakao), "unavailable");

    fetch.mock.mockImplementation(naverDeleteResponder({
      revoke: () => Response.json({ error_description: marker }, { status: 401 }),
    }));
    await fails(remove(naverAuth, naver), "unavailable");

    fetch.mock.mockImplementation(lineDeleteResponder({
      channelToken: () => { throw external; },
    }));
    await fails(remove(lineAuth, lineDelete), "unavailable");

    fetch.mock.mockImplementation(lineDeleteResponder({
      deauthorize: () => Response.json({ message: marker }, { status: 400 }),
    }));
    await fails(remove(lineAuth, lineDelete), "unavailable");

    const respond = lineDeleteResponder();
    fetch.mock.mockImplementation((url, init) => init.method === "DELETE"
      ? new Response(null, { status: 404 })
      : respond(url, init));
    erase.mock.mockImplementationOnce(async () => { throw external; });
    await fails(remove(lineAuth, lineDelete), "unavailable");
  } finally {
    for (const write of writes) write.mock.restore();
  }
  assert.ok(logs.some((entry) => entry.includes('"app":"MISSING"')));
  const output = logs.join("") + JSON.stringify(failures);
  for (const value of [
    kakao.token,
    naver.token,
    line.token,
    line.nonce,
    lineAccessToken,
    channelToken,
    kakaoUid,
    naverUid,
    lineUid,
    custom,
    marker,
    process.env.KAKAO_ADMIN_KEY,
    process.env.LINE_CHANNEL_SECRET,
    process.env.NAVER_CLIENT_SECRET,
  ]) {
    assert.ok(!output.includes(value), "Sensitive value leaked");
  }
});
