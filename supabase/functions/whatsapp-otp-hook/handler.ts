// Request handling for the WhatsApp OTP hook, separate from Deno.serve so it
// can be tested with a signed webhook and a fake WhatsApp API.

import { Webhook } from "npm:standardwebhooks@1.0.0";
import { buildTemplateMessage, hookError, isPakistaniMobile, maskPhone } from "./message.ts";

interface SendSmsPayload {
  user: { id: string; phone: string };
  sms: { otp: string };
}

export type Env = (name: string) => string | undefined;

function requireEnv(env: Env, name: string): string {
  const value = env(name);
  if (!value) throw new Error(`Missing secret ${name}`);
  return value;
}

export async function handleSendSms(
  req: Request,
  env: Env,
  send: typeof fetch = fetch,
): Promise<Response> {
  if (req.method !== "POST") return hookError(405, "Method not allowed");

  let payload: SendSmsPayload;
  try {
    const secret = requireEnv(env, "SEND_SMS_HOOK_SECRETS").replace("v1,whsec_", "");
    const body = await req.text();
    payload = new Webhook(secret).verify(body, Object.fromEntries(req.headers)) as SendSmsPayload;
  } catch (_) {
    return hookError(401, "Invalid hook signature");
  }

  const phone = payload.user?.phone ?? "";
  const code = payload.sms?.otp ?? "";
  if (!isPakistaniMobile(phone)) {
    return hookError(400, "Only Pakistani mobile numbers are supported");
  }
  if (!/^\d{4,10}$/.test(code)) {
    return hookError(400, "Invalid verification code");
  }

  let response: Response;
  try {
    const base = env("WHATSAPP_API_BASE") ?? "https://graph.facebook.com";
    const version = env("WHATSAPP_GRAPH_VERSION") ?? "v23.0";
    const phoneNumberId = requireEnv(env, "WHATSAPP_PHONE_NUMBER_ID");
    response = await send(`${base}/${version}/${phoneNumberId}/messages`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${requireEnv(env, "WHATSAPP_ACCESS_TOKEN")}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(
        buildTemplateMessage({
          to: phone,
          code,
          templateName: requireEnv(env, "WHATSAPP_TEMPLATE_NAME"),
          languageCode: env("WHATSAPP_TEMPLATE_LANGUAGE") ?? "en",
          copyCodeButton: env("WHATSAPP_COPY_CODE_BUTTON") !== "false",
        }),
      ),
      signal: AbortSignal.timeout(10_000),
    });
  } catch (error) {
    console.error("whatsapp-otp-hook: request failed", { to: maskPhone(phone), error: String(error) });
    return hookError(503, "Could not send the WhatsApp code. Please try again.");
  }

  if (!response.ok) {
    // Meta's error body names the problem (template, token, number), not the code.
    const detail = await response.text().catch(() => "");
    console.error("whatsapp-otp-hook: send rejected", {
      to: maskPhone(phone),
      status: response.status,
      detail: detail.slice(0, 500),
    });
    return hookError(502, "Could not send the WhatsApp code. Please try again.");
  }

  console.log("whatsapp-otp-hook: sent", { to: maskPhone(phone) });
  return new Response("{}", { status: 200, headers: { "Content-Type": "application/json" } });
}
