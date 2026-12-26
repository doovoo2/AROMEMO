import { FieldValue, getFirestore, Timestamp } from "firebase-admin/firestore";
import { HttpsError, onCall } from "firebase-functions/v2/https";

const milestones = new Set([
  "consented", "firstLogDay0", "firstLogFast", "active30", "sampleRechecked",
  "verdictOpened", "backupMade", "paywallSeen", "purchased35", "firstSearchEmpty",
]);
const fields = ["milestone", "week", "platform", "language", "version"];
const weekMs = 7 * 86400000;

function monday(date: Date): number {
  return Date.UTC(date.getUTCFullYear(), date.getUTCMonth(),
    date.getUTCDate() - (date.getUTCDay() + 6) % 7);
}

// 1월 4일을 포함하는 주가 ISO 첫 주다. 연도 경계의 잘못된 53주도 거부한다.
function weekStart(week: string, now: Date): Date | null {
  const parts = /^(\d{4})-W(\d{2})$/.exec(week);
  if (!parts) return null;
  const year = Number(parts[1]);
  const number = Number(parts[2]);
  const first = (y: number) => monday(new Date(Date.UTC(y, 0, 4)));
  const start = first(year) + (number - 1) * weekMs;
  const age = (monday(now) - start) / weekMs;
  if (number < 1 || start >= first(year + 1) || age < -1 || age > 60) return null;
  return new Date(start);
}

function shape(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value)
    && Object.keys(value).length === fields.length && fields.every((key) => Object.hasOwn(value, key))
    && Object.values(value).every((v) => typeof v === "string" || typeof v === "number");
}

type Write = (path: string, counters: Record<string, FieldValue | Timestamp>) => Promise<unknown>;

export async function recordUsage(data: unknown, now: Date, write: Write): Promise<void> {
  const invalid = new HttpsError("invalid-argument", "Invalid count.");
  if (!shape(data)) throw invalid;
  const { milestone, week, platform, language, version } = data;
  if (typeof milestone !== "string" || !milestones.has(milestone)
    || typeof week !== "string" || (platform !== "android" && platform !== "ios")
    || (language !== "ko" && language !== "en" && language !== "ja")
    || version !== 1) throw invalid; // 새 주 버전은 출시 전에 명시적으로 허용한다.
  const start = weekStart(week, now);
  if (!start) throw invalid;
  // 각 주의 모든 합계에 같은 만료일을 쓴다. 늦은 재시도로 보관 기간을 연장하지 않는다.
  const month = start.getUTCMonth() + 13;
  const last = new Date(Date.UTC(start.getUTCFullYear(), month + 1, 0)).getUTCDate();
  start.setUTCMonth(month, Math.min(last, start.getUTCDate()));
  try {
    await write(`usage/${week}_${platform}_${language}_${version}`, {
      [milestone]: FieldValue.increment(1),
      expiresAt: Timestamp.fromDate(start),
    });
  } catch {
    throw new HttpsError("unavailable", "Count unavailable.");
  }
}

const callable = onCall({
  region: "asia-northeast3",
  minInstances: 0,
  maxInstances: 2,
  concurrency: 8,
  timeoutSeconds: 10,
  cors: false,
}, async (request) => {
  await recordUsage(request.data, new Date(), (path, counters) =>
    getFirestore().doc(path).set(counters, { merge: true }));
  return true;
});

// 잘못된 본문·타입·토큰은 SDK가 해석하거나 원문을 로그에 쓰기 전에 거절한다.
// SDK의 배포 메타데이터와 .run은 유지한다. 앱은 로그인 중에도 토큰 없이 호출한다.
export const countUsage = new Proxy(callable, {
  apply(target, _this, [req, res]: Parameters<typeof callable>) {
    const body = req.body;
    if (req.method !== "POST" || req.header("content-type") !== "application/json"
      || ["authorization", "x-firebase-appcheck", "firebase-instance-id-token", "cookie",
        "x-callable-context-auth", "x-original-auth"].some((name) => req.header(name) != null)
      || !body || !Object.hasOwn(body, "data") || Object.keys(body).length !== 1 || !shape(body.data)) {
      res.status(400).send({ error: { status: "INVALID_ARGUMENT", message: "Invalid count." } });
      return;
    }
    return target(req, res);
  },
});
