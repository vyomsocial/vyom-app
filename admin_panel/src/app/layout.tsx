import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "VYOM Command Center — Admin & Live Control",
  description: "Real-time analytics, 360 user dossiers, and live app control for VYOM.",
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html lang="en" className="dark">
      <body className="antialiased selection:bg-violet-500/30">{children}</body>
    </html>
  );
}
