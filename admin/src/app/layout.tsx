import type { Metadata } from "next";

import "./globals.css";

export const metadata: Metadata = {
  title: "ComeetiOnline Staff",
  description: "Staff dashboard (demo phase)",
  robots: { index: false, follow: false },
};

export default function RootLayout({ children }: LayoutProps<"/">) {
  return (
    <html lang="en" className="h-full antialiased">
      <body className="min-h-full bg-slate-50 font-sans text-slate-800">{children}</body>
    </html>
  );
}
