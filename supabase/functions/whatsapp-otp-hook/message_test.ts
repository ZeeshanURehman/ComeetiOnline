import { assertEquals } from "jsr:@std/assert@1";
import { buildTemplateMessage, hookError, isPakistaniMobile, maskPhone } from "./message.ts";

Deno.test("accepts only Pakistani mobile numbers", () => {
  assertEquals(isPakistaniMobile("923001234567"), true);
  assertEquals(isPakistaniMobile("+923001234567"), true);
  assertEquals(isPakistaniMobile("924212345678"), false); // landline
  assertEquals(isPakistaniMobile("447700900123"), false);
  assertEquals(isPakistaniMobile("92300123456"), false);
  assertEquals(isPakistaniMobile(""), false);
});

Deno.test("masks numbers in logs", () => {
  assertEquals(maskPhone("923001234567"), "***4567");
  assertEquals(maskPhone("12"), "***");
});

Deno.test("builds an authentication template message with copy-code button", () => {
  const body = buildTemplateMessage({
    to: "+923001234567",
    code: "482913",
    templateName: "comeeti_login_code",
    languageCode: "en",
    copyCodeButton: true,
  });
  assertEquals(body, {
    messaging_product: "whatsapp",
    recipient_type: "individual",
    to: "923001234567",
    type: "template",
    template: {
      name: "comeeti_login_code",
      language: { code: "en" },
      components: [
        { type: "body", parameters: [{ type: "text", text: "482913" }] },
        { type: "button", sub_type: "url", index: "0", parameters: [{ type: "text", text: "482913" }] },
      ],
    },
  });
});

Deno.test("omits the button component when the template has none", () => {
  const body = buildTemplateMessage({
    to: "923001234567",
    code: "482913",
    templateName: "t",
    languageCode: "en",
    copyCodeButton: false,
  }) as { template: { components: unknown[] } };
  assertEquals(body.template.components.length, 1);
});

Deno.test("hook errors use the Supabase hook error shape", async () => {
  const res = hookError(400, "Nope");
  assertEquals(res.status, 400);
  assertEquals(await res.json(), { error: { http_code: 400, message: "Nope" } });
});
