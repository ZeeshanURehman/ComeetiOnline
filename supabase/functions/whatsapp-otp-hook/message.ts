// Pure helpers for the WhatsApp OTP hook (unit-tested in message_test.ts).

/** Supabase stores phones as digits without "+", e.g. "923001234567". */
export function isPakistaniMobile(phone: string): boolean {
  return /^923\d{9}$/.test(phone.replace(/^\+/, ""));
}

/** For logs: never log a full number or the code. */
export function maskPhone(phone: string): string {
  const digits = phone.replace(/\D/g, "");
  return digits.length >= 4 ? `***${digits.slice(-4)}` : "***";
}

export interface TemplateOptions {
  to: string;
  code: string;
  templateName: string;
  languageCode: string;
  /** Authentication templates with a "Copy code" button need the code twice. */
  copyCodeButton: boolean;
}

/**
 * Request body for POST /{phone-number-id}/messages using an approved
 * WhatsApp authentication template.
 */
export function buildTemplateMessage(o: TemplateOptions): Record<string, unknown> {
  const components: Record<string, unknown>[] = [
    { type: "body", parameters: [{ type: "text", text: o.code }] },
  ];
  if (o.copyCodeButton) {
    components.push({
      type: "button",
      sub_type: "url",
      index: "0",
      parameters: [{ type: "text", text: o.code }],
    });
  }
  return {
    messaging_product: "whatsapp",
    recipient_type: "individual",
    to: o.to.replace(/^\+/, ""),
    type: "template",
    template: {
      name: o.templateName,
      language: { code: o.languageCode },
      components,
    },
  };
}

/** Error body in the shape Supabase Auth hooks expect. */
export function hookError(httpCode: number, message: string): Response {
  return new Response(
    JSON.stringify({ error: { http_code: httpCode, message } }),
    { status: httpCode, headers: { "Content-Type": "application/json" } },
  );
}
