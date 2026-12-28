/**
 * The Content Security Policy.
 *
 * With a nonce, only scripts that carry it can run. Every page that shows user data
 * needs one, and must be rendered for each request. Without a nonce, scripts allow
 * 'unsafe-inline', because Next.js puts inline scripts in static pages.
 */
export function contentSecurityPolicy(options: {
  development: boolean;
  nonce?: string;
}) {
  const scripts = [
    "'self'",
    ...(options.nonce
      ? [`'nonce-${options.nonce}'`, "'strict-dynamic'"]
      : ["'unsafe-inline'"]),
    ...(options.development ? ["'unsafe-eval'"] : []),
  ];
  return [
    "default-src 'self'",
    `script-src ${scripts.join(" ")}`,
    "style-src 'self' 'unsafe-inline'",
    "img-src 'self' data:",
    "object-src 'none'",
    "base-uri 'self'",
    "form-action 'self'",
    "frame-ancestors 'none'",
  ].join("; ");
}

/** Security headers for every web response, apart from the policy above. */
export const baseSecurityHeaders = [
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

/** All security headers for a site with static pages and no user data. */
export function securityHeaders(development: boolean) {
  return [
    {
      key: "Content-Security-Policy",
      value: contentSecurityPolicy({ development }),
    },
    ...baseSecurityHeaders,
  ];
}
