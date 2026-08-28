const http = require('http');
const fs = require('fs');
const path = require('path');

const root = __dirname;
const port = 8080;
const mime = { '.html': 'text/html', '.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.css': 'text/css', '.js': 'application/javascript', '.json': 'application/json', '.svg': 'image/svg+xml', '.ico': 'image/x-icon' };

const PLAY_STORE = 'https://play.google.com/store/apps/details?id=com.onedistrict.india';

http.createServer((req, res) => {
  let url = req.url.split('?')[0].split('#')[0];

  // Short listing links: https://onedistrict.in/l/<id>
  // Open the listing in the app when installed (App Links). If the user does
  // not have the app, this page redirects them to the Play Store.
  const lMatch = url.match(/^\/l\/([^\/]+)\/?$/);
  if (lMatch) {
    res.writeHead(302, { 'Location': PLAY_STORE });
    res.end();
    return;
  }

  let file = url === '/' ? 'index.html' : url;
  // Prevent path traversal outside the site root.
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
