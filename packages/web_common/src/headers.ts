/**
 * Security headers for every web response.
 *
 * Next.js puts inline scripts in static pages, so scripts still allow
 * 'unsafe-inline'. Replace it with nonces before a page shows user data.
 */
export function securityHeaders(development: boolean) {
  const scripts = `'self' 'unsafe-inline'${development ? " 'unsafe-eval'" : ""}`;
  const policy = [
    "default-src 'self'",
    `script-src ${scripts}`,
    "style-src 'self' 'unsafe-inline'",
    "img-src 'self' data:",
    "object-src 'none'",
    "base-uri 'self'",
    "form-action 'self'",
    "frame-ancestors 'none'",
  ].join("; ");
  return [
    { key: "Content-Security-Policy", value: policy },
    {
      key: "Strict-Transport-Security",
      value: "max-age=63072000; includeSubDomains",
    },
    { key: "X-Content-Type-Options", value: "nosniff" },
    { key: "X-Frame-Options", value: "DENY" },
    // Trip links carry a token in the address, so it must never leak onwards.
    { key: "Referrer-Policy", value: "no-referrer" },
    {
      key: "Permissions-Policy",
      value: "camera=(), microphone=(), geolocation=()",
    },
    { key: "X-Robots-Tag", value: "noindex, nofollow" },
  ];
}
