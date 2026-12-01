// Supabase Auth "Send SMS" hook that delivers the sign-in code over WhatsApp
// (WhatsApp Business Platform, Cloud API) with an approved authentication
// template.
//
// Supabase Auth generates the code, calls this function with a signed
// webhook, and later verifies the code itself. This function only delivers
// it: it never stores, checks or logs the code.
//
// Secrets (supabase secrets set ...):
//   SEND_SMS_HOOK_SECRETS     "v1,whsec_..." from Auth > Hooks
//   WHATSAPP_ACCESS_TOKEN     permanent System User token for the WABA
//   WHATSAPP_PHONE_NUMBER_ID  sender phone number id
//   WHATSAPP_TEMPLATE_NAME    approved authentication template name
// Optional:
//   WHATSAPP_TEMPLATE_LANGUAGE  default "en"
//   WHATSAPP_COPY_CODE_BUTTON   "false" if the template has no copy-code button
//   WHATSAPP_GRAPH_VERSION      Graph API version, default "v23.0"

import { handleSendSms } from "./handler.ts";

Deno.serve((req) => handleSendSms(req, (name) => Deno.env.get(name)));
