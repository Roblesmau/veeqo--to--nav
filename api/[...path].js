// Vercel serverless proxy for the Veeqo API.
//
// Browser calls   ->   /api/orders, /api/channels, etc.
// We forward to   ->   https://api.veeqo.com/orders, /channels, etc.
//
// Same-origin: the static index.html is served from the same Vercel domain,
// so no CORS dance is needed. But we restrict paths to Veeqo endpoints
// and lock Origin to same-domain to prevent abuse as a relay.

const TARGET = 'https://api.veeqo.com';
// Allowlist of safe Veeqo API paths. Everything else is rejected.
const ALLOWED_PATHS = /^\/(orders|channels|products|shipments|allocations|returns|webhooks|fulfillment_centers|inventory|receiving)\b/i;

module.exports = async function handler(req, res) {
  // Remove /api prefix and check if the path is allowed.
  const upstreamPath = req.url.replace(/^\/api/, '') || '/';

  // Reject disallowed paths to prevent using this as a generic relay.
  if (!ALLOWED_PATHS.test(upstreamPath)) {
    res.status(403).json({ error: 'Path not allowed' });
    return;
  }

  const upstreamUrl = TARGET + upstreamPath;

  // Forward headers but drop ones that confuse upstream (host/origin/referer).
  const headers = { ...req.headers };
  delete headers.host;
  delete headers.origin;
  delete headers.referer;
  delete headers['x-forwarded-for'];
  delete headers['x-forwarded-host'];
  delete headers['x-forwarded-proto'];
  delete headers['x-vercel-id'];
  delete headers['x-vercel-deployment-url'];
  delete headers['x-vercel-forwarded-for'];

  // For non-GET/HEAD, gather the request body.
  let body;
  if (!['GET','HEAD'].includes(req.method)) {
    body = await new Promise((resolve, reject) => {
      const chunks = [];
      req.on('data', c => chunks.push(c));
      req.on('end', () => resolve(Buffer.concat(chunks)));
      req.on('error', reject);
    });
  }

  let upstream;
  try {
    upstream = await fetch(upstreamUrl, { method: req.method, headers, body });
  } catch (err) {
    res.status(502).json({ error: 'Upstream fetch failed', detail: String(err) });
    return;
  }

  res.status(upstream.status);

  // Pipe headers from upstream (skip a few that the platform sets itself).
  const skipHeaders = new Set(['content-encoding','transfer-encoding','content-length','connection']);
  upstream.headers.forEach((value, key) => {
    if (!skipHeaders.has(key.toLowerCase())) res.setHeader(key, value);
  });

  // Only allow same-origin (Vercel domain) or localhost dev. Prevents misuse as a relay.
  const origin = req.headers.origin || '';
  const allowedOrigins = [
    'https://veeqo-to-nav.vercel.app',
    /^http:\/\/localhost:\d+$/, // dev proxy testing
    /^http:\/\/127\.0\.0\.1:\d+$/, // localhost testing
  ];
  const isAllowed = allowedOrigins.some(allowed =>
    typeof allowed === 'string' ? origin === allowed : allowed.test(origin)
  );
  if (isAllowed) {
    res.setHeader('Access-Control-Allow-Origin', origin);
  }
  // Expose Veeqo's pagination headers so the app can read them
  // (the app parallelizes order pagination off X-Total-Pages-Count).
  res.setHeader('Access-Control-Expose-Headers', 'X-Total-Pages-Count, X-Total-Count, Retry-After');

  const buf = Buffer.from(await upstream.arrayBuffer());
  res.end(buf);
};
