import type { Metadata, Viewport } from "next";
import type { ReactNode } from "react";
import "./globals.css";

export const metadata: Metadata = {
  title: {
    default: "EMRA Desktop",
    template: "%s | EMRA",
  },
  description: "Local-first cluster control center for EMRA.",
  applicationName: "EMRA",
};

export const viewport: Viewport = {
  themeColor: "#080d16",
  colorScheme: "dark",
};

export default function RootLayout({
  children,
}: Readonly<{
  children: ReactNode;
}>) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}
