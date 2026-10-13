const http = require('http');
const fs = require('fs');
const path = require('path');

const root = __dirname;
const port = 8080;
const mime = { '.html': 'text/html', '.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.css': 'text/css', '.js': 'application/javascript', '.svg': 'image/svg+xml', '.ico': 'image/x-icon' };

http.createServer((req, res) => {
  const pathOnly = req.url === '/' ? '/' : decodeURIComponent(req.url.split('?')[0]);

  // The page used to live at /privacy-policy-2 (a leftover "-2" suffix from a
  // duplicate upload). It is now /privacy-policy, but the old URL is already
  // indexed by search engines and linked from the store listings, so redirect
  // it permanently instead of 404-ing.
  if (pathOnly === '/privacy-policy-2' || pathOnly === '/privacy-policy-2/') {
    res.writeHead(301, { Location: '/privacy-policy/' });
    res.end();
    return;
  }

  let file = pathOnly === '/' ? 'index.html' : pathOnly;
  // Clean URLs: /privacy-policy and /delete-account map to their folder index.html.
  const clean = {
    '/privacy-policy': 'privacy-policy/index.html',
    '/delete-account': 'delete-account/index.html',
    // Founder console: no real file, serve the Flutter app shell and let it
    // detect the /founders path and render the web admin panel.
    '/founders': 'index.html',
    '/founders/': 'index.html',
  };
  if (clean[file]) file = clean[file];
  // Trailing-slash URLs (e.g. /privacy-policy/) serve folder index.html.
  if (file.endsWith('/')) file = file.slice(0, -1) + '/index.html';
  const fp = path.normalize(path.join(root, file));
  if (!fp.startsWith(root)) { res.writeHead(403); res.end('Forbidden'); return; }
  fs.readFile(fp, (err, data) => {
    if (err) { res.writeHead(404); res.end('Not Found'); return; }
    res.writeHead(200, { 'Content-Type': mime[path.extname(fp)] || 'application/octet-stream' });
    res.end(data);
  });
}).listen(port, '0.0.0.0', () => {
  console.log(`OneDistrict site running at http://localhost:${port}`);
});
