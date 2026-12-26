import { defineConfig, globalIgnores } from "eslint/config";
import coreWebVitals from "eslint-config-next/core-web-vitals";
import typescript from "eslint-config-next/typescript";

export default defineConfig([
  ...coreWebVitals,
  ...typescript,
  {
    settings: { next: { rootDir: ["apps/admin", "apps/share"] } },
  },
  globalIgnores([
    "**/.next/**",
    "**/next-env.d.ts",
    "**/build/**",
    "**/.dart_tool/**",
    // Deno code, checked by `pnpm functions:test`.
    "supabase/functions/**",
  ]),
]);
