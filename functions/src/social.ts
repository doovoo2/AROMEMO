import { HttpsError } from "firebase-functions/v2/https";

type Fields = Record<string, unknown>;

export function isObject(value: unknown): value is Fields {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

function positiveInteger(value: unknown): value is number {
  return typeof value === "number" && Number.isSafeInteger(value) && value > 0;
}

function invalid(): never {
  throw new HttpsError("invalid-argument", "Invalid login request.");
}

function rejected(): never {
  throw new HttpsError("unauthenticated", "Invalid credential.");
}

function unavailable(): never {
  throw new HttpsError("unavailable", "Provider unavailable.");
}

export function loginInput(data: unknown) {
  if (!isObject(data)) invalid();
  const { provider, token, nonce } = data;
  if (provider === "naver") {
    throw new HttpsError("unimplemented", "Provider not supported.");
  }
  if (provider !== "kakao" && provider !== "line") invalid();
  if (Object.keys(data).some((key) => !["provider", "token", "nonce"].includes(key))) invalid();
  if (typeof token !== "string" || token.length > 8192 || !/^[A-Za-z0-9._~+/-]+=*$/.test(token)) {
    invalid();
  }
  if (nonce !== undefined && (typeof nonce !== "string" || !/^[!-~]{1,256}$/.test(nonce))) {
    invalid();
  }
  if (provider === "line") {
    if (!nonce || !/^[\w-]+\.[\w-]+\.[\w-]+$/.test(token)) invalid();
    return { provider, token, nonce } as const;
  }
  return { provider, token } as const;
}

// 외부 응답과 예외는 본문, 토큰, 회원번호를 포함할 수 있어 그대로 전달하지 않는다.
async function providerRequest(url: string, init: RequestInit, operation: "verify" | "unlink") {
  const signal = AbortSignal.timeout(5000);
  const verifying = operation === "verify";
  let status: number;
  let body: unknown;
  try {
    const response = await fetch(url, { ...init, signal, redirect: "error" });
    status = response.status;
    // 인증 실패 응답의 본문은 읽지 않는다. 연결 해제는 400일 때 오류 코드가 필요하다.
    if (status === 200 || (!verifying && status === 400)) {
      body = await response.json();
    } else {
      await response.body?.cancel();
    }
  } catch {
    if (verifying && signal.aborted) {
      throw new HttpsError("deadline-exceeded", "Provider timed out.");
    }
    unavailable();
  }
  if (verifying && [400, 401, 403].includes(status)) rejected();
  if (!isObject(body)) unavailable();
  return { status, body };
}

export async function verifyKakao(token: string, appId: string): Promise<string> {
  if (!/^[1-9]\d*$/.test(appId)) unavailable();
  const { body } = await providerRequest("https://kapi.kakao.com/v1/user/access_token_info", {
    method: "GET",
    headers: { Authorization: "Bearer " + token },
  }, "verify");
  const { id, app_id, expires_in } = body;
  if (!positiveInteger(app_id) || String(app_id) !== appId) rejected();
  if (!positiveInteger(id)) rejected();
  if (expires_in !== undefined && !positiveInteger(expires_in)) rejected();
  return "kakao:" + id;
}

export async function verifyLine(token: string, nonce: string, channelId: string): Promise<string> {
  if (!/^[1-9]\d*$/.test(channelId)) unavailable();
  const { body } = await providerRequest("https://api.line.me/oauth2/v2.1/verify", {
    method: "POST",
    body: new URLSearchParams({ id_token: token, client_id: channelId, nonce }),
  }, "verify");
  const { iss, aud, exp, sub } = body;
  if (iss !== "https://access.line.me" || aud !== channelId || body.nonce !== nonce) rejected();
  if (!positiveInteger(exp) || exp <= Date.now() / 1000) rejected();
  if (typeof sub !== "string" || !/^U[0-9a-f]{32}$/.test(sub)) rejected();
  return "line:" + sub;
}

export async function unlinkKakao(memberId: string, adminKey: string): Promise<void> {
  if (!adminKey || !/^[1-9]\d*$/.test(memberId) || !Number.isSafeInteger(Number(memberId))) {
    unavailable();
  }
  const { status, body } = await providerRequest("https://kapi.kakao.com/v1/user/unlink", {
    method: "POST",
    headers: { Authorization: "KakaoAK " + adminKey },
    body: new URLSearchParams({ target_id_type: "user_id", target_id: memberId }),
  }, "unlink");
  // Firebase 삭제 실패 후 같은 요청을 재시도하면 이미 연결이 끊겨 있을 수 있다.
  if (status === 400 && body.code === -101) return;
  if (status !== 200 || !positiveInteger(body.id) || String(body.id) !== memberId) {
    unavailable();
  }
}
