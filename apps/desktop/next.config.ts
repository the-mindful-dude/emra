import type { NextConfig } from "next";

const isProduction = process.env.NODE_ENV === "production";
const tauriDevHost = process.env.TAURI_DEV_HOST ?? "localhost";

const nextConfig: NextConfig = {
  // Tauri bundles static files; it does not run a Next.js Node server.
  output: "export",
  images: {
    // The built-in image optimizer requires a Next.js server.
    unoptimized: true,
  },
  // Next.js emits absolute asset URLs in development so the Tauri webview
  // can load chunks from its development server.
  assetPrefix: isProduction ? undefined : `http://${tauriDevHost}:3000`,
  poweredByHeader: false,
};

export default nextConfig;
