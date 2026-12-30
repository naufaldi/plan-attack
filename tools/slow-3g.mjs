// Throttle a local Pages build, sharing one 400 kbit/s link across requests.
import http from 'node:http';
// node tools/slow-3g.mjs <new port> <local Pages port>
// New port per cold sample. The external SDK stays on its real connection.
const [port, upstream] = process.argv.slice(2).map(Number);
if (port === upstream || ![port, upstream].every(p => Number.isInteger(p) && p > 0 && p < 65536)) {
  throw new Error('Provide two distinct local ports');
}
const BYTES_PER_MS = 50;
const DELAY_MS = 400;
const pending = [];
let last = performance.now();
setInterval(() => {
  const now = performance.now();
  let bytes = Math.floor((now - last) * BYTES_PER_MS);
  last += bytes / BYTES_PER_MS;
  while (pending.length && bytes > 0) {
    const job = pending.shift();
    if (job.client.destroyed) continue;
    const length = Math.min(1024, bytes, job.body.length);
    job.client.write(job.body.subarray(0, length));
    bytes -= length;
    job.body = job.body.subarray(length);
    if (job.body.length) pending.push(job);
    else {
      console.log(now.toFixed(0), job.path, job.total);
      job.client.end();
    }
  }
}, 20);
http.createServer((request, client) => {
  const path = request.url;
  if (request.method !== 'GET' || !path.startsWith('/')) return client.writeHead(400).end();
  const headers = { 'accept-encoding': request.headers['accept-encoding'] ?? 'identity' };
  const failed = () => client.writeHead(502).end();
  const proxy = http.get({ hostname: '127.0.0.1', port: upstream, path, headers }, res => {
    res.on('error', failed);
    const chunks = [];
    res.on('data', chunk => chunks.push(chunk));
    res.on('end', () => setTimeout(() => {
      if (client.destroyed) return;
      const body = Buffer.concat(chunks);
      const h = { ...res.headers };
      delete h['transfer-encoding'];
      h['content-length'] = String(body.length);
      client.writeHead(res.statusCode, h);
      if (!body.length) client.end();
      else pending.push({ client, body, path, total: body.length });
    }, DELAY_MS));
  });
  proxy.on('error', failed);
}).listen(port, '127.0.0.1', () => console.log('Slow 3G on', port));
