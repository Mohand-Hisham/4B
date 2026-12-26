import path from "node:path";

import { securityHeaders } from "@4b/web-common/headers";
import type { NextConfig } from "next";

const config: NextConfig = {
  poweredByHeader: false,
  transpilePackages: ["@4b/web-common"],
  turbopack: { root: path.join(import.meta.dirname, "../..") },
  headers: async () => [
    {
      source: "/:path*",
      headers: securityHeaders(process.env.NODE_ENV === "development"),
    },
  ],
};

export default config;
