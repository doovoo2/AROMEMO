import { test } from "node:test";
import assert from "node:assert/strict";
import { EventEmitter } from "node:events";
import { readFileSync } from "node:fs";
import { FieldValue, Firestore, Timestamp } from "firebase-admin/firestore";
import { countUsage } from "../lib/index.js";
import { recordUsage } from "../lib/usage.js";

const now = new Date("2027-01-01T00:00:00Z");
const row = { milestone: "paywallSeen", week: "2026-W53", platform: "android", language: "ko", version: 1 };
const invalid = { code: "invalid-argument" };

test("허용된 열 단계는 합계 1과 같은 주의 만료일만 쓴다", async () => {
  for (const milestone of ["consented", "firstLogDay0", "firstLogFast", "active30",
    "sampleRechecked", "verdictOpened", "backupMade", "paywallSeen", "purchased35", "firstSearchEmpty"]) {
    const writes = [];
    await recordUsage({ ...row, milestone }, now, async (...args) => { writes.push(args); });
    assert.deepEqual(writes, [["usage/2026-W53_android_ko_1", {
      [milestone]: FieldValue.increment(1),
      expiresAt: Timestamp.fromDate(new Date("2028-01-28T00:00:00Z")),
    }]]);
  }
});

test("모든 필드가 필수이고 추가 필드, 중첩, 잘못된 버전과 범위 밖 주를 거부한다", async () => {
  const cases = [null, [], true, "text", {}, { ...row, extra: "x" },
    { ...row, milestone: "constructor" }, { ...row, milestone: "consented " },
    { ...row, language: "fr" }, { ...row, platform: "web" }, { ...row, version: 2 },
    { ...row, week: "2025-W53" }, { ...row, week: "2027-W02" },
    { ...row, week: "2025-W44" }, { ...row, week: "2026-W00" }, { ...row, week: "2027-W1" },
    { ...row, week: "2026-W53\n" }, { ...row, version: "1" }, { ...row, version: 1.1 },
    { ...row, version: false }, { ...row, version: 0 }, { ...row, platform: ["android"] },
    { ...row, language: { code: "ko" } }];
  for (const field of Object.keys(row)) {
    const missing = { ...row };
    delete missing[field];
    cases.push(missing);
  }
  for (const input of cases) {
    await assert.rejects(recordUsage(input, now, async () => assert.fail("unexpected write")), invalid);
  }
  for (const week of ["2025-W45", "2027-W01"]) {
    await recordUsage({ ...row, week, language: "ja", platform: "ios" }, now, async () => {});
  }
});

test("저장 오류가 사용자 응답이나 로그에 섞이지 않는다", async () => {
  await assert.rejects(recordUsage(row, now, async () => { throw new Error("private details"); }),
    { code: "unavailable", message: "Count unavailable." });
});

async function post(body, headers = {}) {
  const req = {
    method: "POST", body, headers: { "content-type": "application/json", ...headers },
    header(name) { return this.headers[name.toLowerCase()]; },
  };
  const res = Object.assign(new EventEmitter(), {
    getHeader() {}, setHeader() {},
    status(code) { this.code = code; return this; },
    send(payload) { this.payload = payload; this.emit("finish"); },
  });
  await countUsage(req, res);
  return { code: res.code, payload: res.payload };
}

test("인증 없는 callable의 실제 진입점은 정확한 문서에 병합 증분만 보낸다", async (t) => {
  t.mock.timers.enable({ apis: ["Date"], now: now.getTime() });
  const writes = [];
  t.mock.method(Firestore.prototype, "doc", (path) => ({
    set: async (fields, options) => { writes.push({ path, fields, options }); },
  }));
  assert.deepEqual(await post({ data: row }), { code: 200, payload: { result: true } });
  assert.deepEqual(writes, [{
    path: "usage/2026-W53_android_ko_1",
    fields: {
      paywallSeen: FieldValue.increment(1),
      expiresAt: Timestamp.fromDate(new Date("2028-01-28T00:00:00Z")),
    },
    options: { merge: true },
  }]);
});

test("SDK가 잘못된 본문·인증 헤더 원문을 처리하거나 기록하기 전에 거부한다", async (t) => {
  const marker = "private-marker";
  const logs = [];
  const writes = [process.stdout, process.stderr].map((stream) =>
    t.mock.method(stream, "write", (chunk) => { logs.push(String(chunk)); return true; }));
  try {
    for (const body of [{ marker }, { data: row, [marker]: 1 }, { data: { ...row, "@type": marker } },
      { data: { ...row, version: { "@type": marker } } }, { data: { ...row, [marker]: marker } },
      { data: { ...row, week: marker } }, { data: JSON.parse('{"__proto__":"private-marker"}') }]) {
      const result = await post(body);
      assert.equal(result.code, 400);
      assert(!JSON.stringify(result).includes(marker));
    }
    for (const name of ["authorization", "x-firebase-appcheck", "firebase-instance-id-token", "cookie", "content-type"]) {
      assert.equal((await post({ data: row }, { [name]: marker })).code, 400);
    }
    assert(!logs.join("").includes(marker));
  } finally {
    writes.forEach((mock) => mock.mock.restore());
  }
  await assert.rejects(countUsage.run({ data: { ...row, extra: true } }), invalid);
});

test("Firestore 규칙은 클라이언트의 모든 읽기와 쓰기를 거절한다", () => {
  const config = JSON.parse(readFileSync(new URL("../../firebase.json", import.meta.url)));
  const rules = readFileSync(new URL("../../" + config.firestore.rules, import.meta.url), "utf8");
  assert.match(rules, /match \/\{document=\*\*\}/);
  assert.deepEqual(rules.match(/allow\s+[^;]+;/g), ["allow read, write: if false;"]);
});

test("Firestore 설정이 집계 만료일의 TTL 자동 삭제를 활성화한다", () => {
  const config = JSON.parse(readFileSync(new URL("../../firebase.json", import.meta.url)));
  const indexes = JSON.parse(readFileSync(new URL("../../" + config.firestore.indexes, import.meta.url)));
  assert.deepEqual(indexes.fieldOverrides, [
    { collectionGroup: "usage", fieldPath: "expiresAt", ttl: true, indexes: [] },
  ]);
});
