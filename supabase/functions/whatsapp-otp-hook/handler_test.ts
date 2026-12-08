import { assertEquals } from "jsr:@std/assert@1";
import { Webhook } from "npm:standardwebhooks@1.0.0";
import { handleSendSms } from "./handler.ts";

// Test-only secret (base64 of "test-secret-for-hook-signing!!").
const SECRET_B64 = "dGVzdC1zZWNyZXQtZm9yLWhvb2stc2lnbmluZyEh";

const env = (overrides: Record<string, string> = {}) => (name: string) =>
  ({
    SEND_SMS_HOOK_SECRETS: `v1,whsec_${SECRET_B64}`,
    WHATSAPP_ACCESS_TOKEN: "test-token",
    WHATSAPP_PHONE_NUMBER_ID: "1234567890",
    WHATSAPP_TEMPLATE_NAME: "comeeti_login_code",
    ...overrides,
  } as Record<string, string>)[name];

function signedRequest(payload: unknown, secret = SECRET_B64): Request {
  const body = JSON.stringify(payload);
  const id = "msg_test";
  const timestamp = new Date();
  const signature = new Webhook(secret).sign(id, timestamp, body);
  return new Request("http://localhost/whatsapp-otp-hook", {
    method: "POST",
    headers: {
      "webhook-id": id,
      "webhook-timestamp": Math.floor(timestamp.getTime() / 1000).toString(),
      "webhook-signature": signature,
      "content-type": "application/json",
    },
    body,
  });
}

const validPayload = { user: { id: "u1", phone: "923001234567" }, sms: { otp: "482913" } };

Deno.test("sends the code through the WhatsApp template API", async () => {
  const calls: { url: string; init: RequestInit }[] = [];
  const fakeFetch = ((url: string, init: RequestInit) => {
    calls.push({ url, init });
    return Promise.resolve(new Response('{"messages":[{"id":"wamid.1"}]}', { status: 200 }));
  }) as typeof fetch;

  const res = await handleSendSms(signedRequest(validPayload), env(), fakeFetch);

  assertEquals(res.status, 200);
  assertEquals(calls.length, 1);
  assertEquals(calls[0].url, "https://graph.facebook.com/v23.0/1234567890/messages");
  assertEquals((calls[0].init.headers as Record<string, string>).Authorization, "Bearer test-token");
  const sent = JSON.parse(calls[0].init.body as string);
  assertEquals(sent.to, "923001234567");
  assertEquals(sent.template.name, "comeeti_login_code");
  assertEquals(sent.template.components[0].parameters[0].text, "482913");
});

Deno.test("rejects requests that are not signed by Supabase Auth", async () => {
  let sent = false;
  const fakeFetch = (() => {
    sent = true;
    return Promise.resolve(new Response("{}"));
  }) as typeof fetch;

  const forged = signedRequest(validPayload, btoa("some-other-secret-value-123456"));
  const res = await handleSendSms(forged, env(), fakeFetch);

  assertEquals(res.status, 401);
  assertEquals(sent, false);
});

Deno.test("refuses numbers outside Pakistan without sending", async () => {
  let sent = false;
  const fakeFetch = (() => {
    sent = true;
    return Promise.resolve(new Response("{}"));
  }) as typeof fetch;

  const res = await handleSendSms(
    signedRequest({ user: { id: "u1", phone: "447700900123" }, sms: { otp: "482913" } }),
    env(),
    fakeFetch,
  );

  assertEquals(res.status, 400);
  assertEquals(sent, false);
});

Deno.test("reports a WhatsApp API failure as a hook error", async () => {
  const fakeFetch = (() =>
    Promise.resolve(
      new Response('{"error":{"message":"template not found"}}', { status: 404 }),
    )) as typeof fetch;

  const res = await handleSendSms(signedRequest(validPayload), env(), fakeFetch);

  assertEquals(res.status, 502);
  assertEquals((await res.json()).error.http_code, 502);
});
