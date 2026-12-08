import { createServerClient } from "@supabase/ssr";
import { type NextRequest, NextResponse } from "next/server";

import { gate } from "@/lib/access";
import { SUPABASE_KEY, SUPABASE_URL } from "@/lib/env";

/**
 * Refreshes the Supabase session cookie and sends anyone without a verified,
 * MFA-level session to the login or MFA page. Role checks happen again in the
 * pages and, authoritatively, in the database.
 */
export async function proxy(request: NextRequest) {
  let response = NextResponse.next({ request });

  const supabase = createServerClient(SUPABASE_URL, SUPABASE_KEY, {
    cookies: {
      getAll: () => request.cookies.getAll(),
      setAll: (cookiesToSet) => {
        for (const { name, value } of cookiesToSet) request.cookies.set(name, value);
        response = NextResponse.next({ request });
        for (const { name, value, options } of cookiesToSet) {
          response.cookies.set(name, value, options);
        }
      },
    },
  });

  // getClaims verifies the JWT signature; never trust an unverified session.
  const { data } = await supabase.auth.getClaims();
  const claims = data?.claims;
  const decision = gate(request.nextUrl.pathname, Boolean(claims?.sub), claims?.aal as string | undefined);

  if (decision !== "ok") {
    const url = request.nextUrl.clone();
    url.pathname = decision === "login" ? "/login" : "/mfa";
    url.search = "";
    const redirect = NextResponse.redirect(url);
    for (const cookie of response.cookies.getAll()) redirect.cookies.set(cookie);
    return redirect;
  }
  return response;
}

export const config = {
  matcher: ["/((?!_next/static|_next/image|favicon.ico|.*\\.(?:svg|png|jpg|jpeg|webp)$).*)"],
};
