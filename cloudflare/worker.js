// Serves the two files that are over Cloudflare's 25 MiB limit for one file: index.wasm,
// stored gzipped, and the APK, stored in parts. _routes.json sends only their addresses
// here. Cloudflare serves every other file without this code.

// tools/cloudflare.mjs fills this in: { "/public/path": { parts, length, headers } }
const FILES = {};

// site/_headers doesn't apply to these answers. Keep the two in step.
const SECURITY = {
  'X-Content-Type-Options': 'nosniff',
  'X-Frame-Options': 'SAMEORIGIN',
  'Referrer-Policy': 'strict-origin-when-cross-origin',
  'Permissions-Policy': 'camera=(), microphone=(), geolocation=(), payment=(), usb=()',
};

const plain = (status, text, headers) =>
  new Response(text, { status, headers: { ...SECURITY, 'Cache-Control': 'no-store', ...headers } });

export default {
  async fetch(request, env, ctx) {
    const { origin, pathname } = new URL(request.url);
    if (!Object.hasOwn(FILES, pathname)) return plain(404, 'Not found');
    if (request.method !== 'GET' && request.method !== 'HEAD') {
      return plain(405, 'Method not allowed', { Allow: 'GET, HEAD' });
    }

    const file = FILES[pathname];
    const stored = (part, method) => env.ASSETS.fetch(new Request(origin + part, { method }));
    const found = await Promise.all(file.parts.map((part) => stored(part, 'HEAD')));
    if (!found.every((part) => part.status === 200)) return plain(502, 'This file is unavailable');

    // "manual" says the stored bytes already match Content-Encoding.
    const answer = {
      encodeBody: 'manual',
      headers: { ...SECURITY, ...file.headers, 'Content-Length': String(file.length) },
    };
    if (request.method === 'HEAD') return new Response(null, answer);

    // Streamed, because a Worker has little memory. If a part fails halfway, the length no
    // longer matches and the browser reports a failed download instead of a damaged file.
    const { readable, writable } = new FixedLengthStream(file.length);
    const send = async () => {
      for (const part of file.parts) {
        const { status, body } = await stored(part, 'GET');
        if (status !== 200) throw new Error(`${part} answered ${status}`);
        await body.pipeTo(writable, { preventClose: true });
      }
      await writable.close();
    };
    // A visitor who cancels also ends up here. Aborting twice does no harm.
    ctx.waitUntil(send().catch((error) => writable.abort(error).catch(() => {})));
    return new Response(readable, answer);
  },
};
