import path from "node:path";

import { baseSecurityHeaders } from "@4b/web-common/headers";
import type { NextConfig } from "next";

const config: NextConfig = {
  poweredByHeader: false,
  transpilePackages: ["@4b/web-common"],
  turbopack: { root: path.join(import.meta.dirname, "../..") },
  // A test driver comes with eight photos. A proxy.ts body may have 10 MB anyway.
  experimental: { serverActions: { bodySizeLimit: "8mb" } },
  // The Content Security Policy needs a new nonce each time, so src/proxy.ts sets it.
  headers: async () => [{ source: "/:path*", headers: baseSecurityHeaders }],
};

export default config;
