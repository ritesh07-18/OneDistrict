const http = require('http');
const fs = require('fs');
const path = require('path');

const root = __dirname;
const port = 8080;
const mime = { '.html': 'text/html', '.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.css': 'text/css', '.js': 'application/javascript', '.svg': 'image/svg+xml', '.ico': 'image/x-icon' };

http.createServer((req, res) => {
  let file = req.url === '/' ? 'index.html' : decodeURIComponent(req.url.split('?')[0]);
  // Clean URLs: /privacy-policy-2 and /delete-account map to their folder index.html.
  const clean = {
    '/privacy-policy-2': 'privacy-policy-2/index.html',
    '/delete-account': 'delete-account/index.html',
  };
  if (clean[file]) file = clean[file];
  // Trailing-slash URLs (e.g. /privacy-policy-2/) serve folder index.html.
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
