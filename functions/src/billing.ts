import { createHmac } from "node:crypto";
import { defineSecret } from "firebase-functions/params";
import { HttpsError } from "firebase-functions/v2/https";

export const billingIdKey = defineSecret("BILLING_ID_KEY");
export const revenueCatSecretKey = defineSecret("REVENUECAT_SECRET_KEY");

function unavailable(): never {
  throw new HttpsError("unavailable", "Billing unavailable.");
}

export function billingIdFor(uid: string, keyHex: string): string {
  if (!/^[0-9a-f]{64}$/.test(keyHex)) unavailable();
  const hash = createHmac("sha256", Buffer.from(keyHex, "hex"))
    .update("aromemo-billing-id:v1:" + uid)
    .digest("hex");
  return "am_" + hash.slice(0, 32);
}

export async function deleteBillingCustomer(uid: string): Promise<void> {
  const id = billingIdFor(uid, billingIdKey.value());
  const secret = revenueCatSecretKey.value();
  if (!/^sk_[A-Za-z0-9_-]{16,}$/.test(secret)) unavailable();

  // 예외와 응답 본문에는 요청 URL이나 결제 정보가 포함될 수 있다.
  try {
    const response = await fetch(
      "https://api.revenuecat.com/v1/subscribers/" + encodeURIComponent(id),
      {
        method: "DELETE",
        headers: { Authorization: "Bearer " + secret },
        redirect: "error",
        signal: AbortSignal.timeout(5000),
      },
    );
    if (response.status === 200 || response.status === 404) return;
  } catch {
    unavailable();
  }
  unavailable();
}
