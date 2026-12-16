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

function validOpaqueToken(value: unknown): value is string {
  return typeof value === "string" && value.length <= 8192 && /^[A-Za-z0-9._~+/-]+=*$/.test(value);
}

function validJwt(value: unknown): value is string {
  return typeof value === "string" && value.length <= 8192 && /^[\w-]+\.[\w-]+\.[\w-]+$/.test(value);
}

function validNonce(value: unknown): value is string {
  return typeof value === "string" && /^[!-~]{1,256}$/.test(value);
}

export function validNaverId(value: unknown): value is string {
  return typeof value === "string" && /^[A-Za-z0-9+/_=-]{1,64}$/.test(value);
}

export type LoginRequest =
  | { readonly provider: "kakao"; readonly token: string }
  | { readonly provider: "naver"; readonly token: string }
  | { readonly provider: "line"; readonly token: string; readonly nonce: string };

export function loginInput(data: unknown): LoginRequest {
  if (!isObject(data)) invalid();
  const { provider, token, nonce } = data;
  if (provider !== "kakao" && provider !== "naver" && provider !== "line") invalid();
  const allowedKeys = provider === "line" ? ["provider", "token", "nonce"] : ["provider", "token"];
  if (Object.keys(data).some((key) => !allowedKeys.includes(key))) invalid();
  if (!validOpaqueToken(token)) invalid();
  if (provider === "line") {
    if (!validNonce(nonce)) invalid();
    if (!validJwt(token)) invalid();
    return { provider, token, nonce };
  }
  if (provider === "naver") {
    return { provider, token };
  }
  return { provider, token };
}

export function deleteSocialInput(data: unknown, expected: "kakao"): {
  readonly provider: "kakao";
  readonly token: string;
};
export function deleteSocialInput(data: unknown, expected: "naver"): {
  readonly provider: "naver";
  readonly token: string;
};
export function deleteSocialInput(data: unknown, expected: "line"): {
  readonly provider: "line";
  readonly token: string;
  readonly nonce: string;
  readonly accessToken: string;
};
export function deleteSocialInput(data: unknown, expected: "kakao" | "naver" | "line") {
  if (!isObject(data) || data.provider !== expected) invalid();
  const keys = Object.keys(data);
  if (expected === "kakao" || expected === "naver") {
    if (keys.length !== 2 || !Object.hasOwn(data, "token") || !validOpaqueToken(data.token)) {
      invalid();
    }
    return { provider: expected, token: data.token } as const;
  }
  if (
    keys.length !== 4 ||
    !Object.hasOwn(data, "token") ||
    !Object.hasOwn(data, "nonce") ||
    !Object.hasOwn(data, "accessToken") ||
    !validJwt(data.token) ||
    !validNonce(data.nonce) ||
    !validOpaqueToken(data.accessToken)
  ) {
    invalid();
  }
  return {
    provider: "line",
    token: data.token,
    nonce: data.nonce,
    accessToken: data.accessToken,
  } as const;
}

// 외부 응답과 예외는 본문, 토큰, 회원번호를 포함할 수 있어 그대로 전달하지 않는다.
async function providerRequest(
  url: string,
  init: RequestInit,
  operation: "verify" | "unlink" | "deauthorize" | "revoke",
  rejectStatuses: readonly number[] = [400, 401, 403],
) {
  const signal = AbortSignal.timeout(5000);
  const verifying = operation === "verify";
  let status: number;
  let body: unknown;
  try {
    const response = await fetch(url, { ...init, signal, redirect: "error" });
    status = response.status;
    if (
      (operation === "deauthorize" && status === 204) ||
      (operation === "revoke" && status === 200)
    ) {
      await response.body?.cancel();
      return { status, body: {} as Fields };
    }
    // 인증·폐기 실패 응답의 본문은 읽지 않는다.
    // 카카오 unlink와 LINE deauthorize는 400일 때 이미 해제된 상태 판별용 오류 코드·메시지가 필요하다.
    if (
      ((operation === "verify" || operation === "unlink") && status === 200) ||
      ((operation === "unlink" || operation === "deauthorize") && status === 400)
    ) {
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
  if (verifying && rejectStatuses.includes(status)) rejected();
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

export async function verifyNaver(token: string): Promise<string> {
  const { body } = await providerRequest(
    "https://openapi.naver.com/v1/nid/me",
    {
      method: "GET",
      headers: { Authorization: "Bearer " + token },
    },
    "verify",
    [401, 403],
  );
  if (body.resultcode !== "00" || !isObject(body.response)) rejected();
  const { id } = body.response;
  if (!validNaverId(id)) rejected();
  return "naver:" + id;
}

export async function revokeNaver(
  token: string,
  clientId: string,
  clientSecret: string,
): Promise<void> {
  if (!clientId.trim() || !clientSecret.trim()) unavailable();
  const { status } = await providerRequest(
    "https://nid.naver.com/oauth2.0/revoke",
    {
      method: "POST",
      body: new URLSearchParams({
        client_id: clientId,
        client_secret: clientSecret,
        token,
        token_type_hint: "access_token",
      }),
    },
    "revoke",
  );
  if (status !== 200) unavailable();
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

async function verifyLineAccessToken(accessToken: string, channelId: string): Promise<void> {
  if (!/^[1-9]\d*$/.test(channelId)) unavailable();
  const url = new URL("https://api.line.me/oauth2/v2.1/verify");
  url.searchParams.set("access_token", accessToken);
  const { body } = await providerRequest(url.toString(), { method: "GET" }, "verify");
  if (body.client_id !== channelId || !positiveInteger(body.expires_in)) rejected();
}

// 해제할 액세스 토큰이 ID 토큰으로 확인한 본인의 것인지 대조한다(남의 연결을 끊지 않도록).
async function verifyLineTokenOwner(accessToken: string, sub: string): Promise<void> {
  const { body } = await providerRequest("https://api.line.me/oauth2/v2.1/userinfo", {
    method: "GET",
    headers: { Authorization: "Bearer " + accessToken },
  }, "verify");
  if (body.sub !== sub) throw new HttpsError("permission-denied", "Account mismatch.");
}

async function issueLineChannelToken(channelId: string, channelSecret: string): Promise<string> {
  if (!/^[1-9]\d*$/.test(channelId) || !channelSecret) unavailable();
  const { status, body } = await providerRequest("https://api.line.me/oauth2/v3/token", {
    method: "POST",
    body: new URLSearchParams({
      grant_type: "client_credentials",
      client_id: channelId,
      client_secret: channelSecret,
    }),
  }, "unlink");
  if (
    status !== 200 ||
    typeof body.access_token !== "string" ||
    !body.access_token ||
    typeof body.token_type !== "string" ||
    body.token_type.toLowerCase() !== "bearer" ||
    !positiveInteger(body.expires_in)
  ) {
    unavailable();
  }
  return body.access_token;
}

export async function deauthorizeLine(
  accessToken: string,
  sub: string,
  channelId: string,
  channelSecret: string,
): Promise<void> {
  await verifyLineAccessToken(accessToken, channelId);
  await verifyLineTokenOwner(accessToken, sub);
  const channelToken = await issueLineChannelToken(channelId, channelSecret);
  const { status, body } = await providerRequest("https://api.line.me/user/v1/deauthorize", {
    method: "POST",
    headers: {
      Authorization: "Bearer " + channelToken,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ userAccessToken: accessToken }),
  }, "deauthorize");
  if (status === 204) return;
  // 사용자가 LINE 앱에서 이미 해제했거나 이전 시도에서 해제된 경우.
  if (status === 400 && body.message === "invalid token") return;
  unavailable();
}
