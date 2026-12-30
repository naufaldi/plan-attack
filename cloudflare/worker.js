// Only the APK and the two large game files use this route. The packer
// supplies the verified storage paths, response headers and byte lengths.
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

// Pages normalizes the Accept-Encoding header. Use the original when available.
function encodingFor(request) {
  const header = request.cf?.clientAcceptEncoding ?? request.headers.get('Accept-Encoding') ?? '';
  const weights = new Map(header.toLowerCase().split(',').map(entry => {
    const [name, q = '1'] = entry.trim().split(/\s*;\s*q\s*=\s*/);
    return [name, Number(q)];
  }));
  const weight = name => weights.get(name) ?? weights.get('*') ?? 0;
  if (weight('br') > 0 && weight('br') >= weight('gzip')) return 'br';
  return weight('gzip') > 0 ? 'gzip' : null;
}

export default {
  async fetch(request, env, ctx) {
    const { origin, pathname } = new URL(request.url);
    if (!Object.hasOwn(FILES, pathname)) return plain(404, 'Not found');
    if (request.method !== 'GET' && request.method !== 'HEAD') {
      return plain(405, 'Method not allowed', { Allow: 'GET, HEAD' });
    }

    const file = FILES[pathname];
    const encoding = file.br && encodingFor(request);
    const headers = { ...SECURITY, ...file.headers };
    if (encoding) headers['Content-Encoding'] = encoding;
    const { length } = encoding ? file[encoding] : file;
    const answer = { encodeBody: 'manual', headers: { ...headers, 'Content-Length': String(length) } };
    const stored = (part, method) => env.ASSETS.fetch(new Request(origin + part, { method }));

    if (file.br) {
      // One asset read even on a cold edge. Browsers without either coding
      // can stream an identity response without buffering the game in memory.
      const [part] = file[encoding || 'gzip'].parts;
      const response = await stored(part, request.method);
      if (response.status !== 200) return plain(502, 'This file is unavailable');
      const body = response.body;
      return new Response(!body || encoding ? body : body.pipeThrough(new DecompressionStream('gzip')), answer);
    }

    const found = await Promise.all(file.parts.map(part => stored(part, 'HEAD')));
    if (!found.every(part => part.status === 200)) return plain(502, 'This file is unavailable');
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
