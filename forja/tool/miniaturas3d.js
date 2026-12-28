// Genera las miniaturas 3D animadas de Forja: para cada figura, una tira de fotogramas
// del maniquí (assets/fig3d) con la cámara fija a 3/4, en assets/fig3d/mini/<id>.webp,
// y assets/fig3d/mini.json con { id: [fotogramas, fps] }.
// Así las listas muestran el 3D sin abrir una vista web por miniatura.
//   NODE_PATH=<carpeta con puppeteer-core> node tool/miniaturas3d.js
// Usa Microsoft Edge en modo headless (WebGL por software).
const fs = require('fs');
const path = require('path');
const http = require('http');
const puppeteer = require('puppeteer-core');

const DIR = path.join(__dirname, '..', 'assets', 'fig3d');
const OUT = path.join(DIR, 'mini');
const W = 240, H = 160, FPS = 8, COLS = 8;
const EDGE = process.env.EDGE || 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe';

const page = `<!DOCTYPE html><html><body style="margin:0;background:transparent">
<canvas id="c" width="${W}" height="${H}"></canvas><canvas id="s"></canvas>
<script src="figures.js"></script><script src="fig3d.js"></script>
<script>
FIG3D.init();
window.strip = function (id) {
  const f = FIGURES.data(id), L = (f.seg || FIGURES.SEG) * f.poses.length;
  const n = Math.max(2, Math.round(L * ${FPS})), cols = Math.min(${COLS}, n), rows = Math.ceil(n / cols);
  const cv = document.getElementById('c'), s = document.getElementById('s');
  s.width = cols * ${W}; s.height = rows * ${H};
  const ctx = s.getContext('2d');
  for (let i = 0; i < n; i++) {
    const t = i * L / n;
    // Cámara quieta (tiempo 0 para la cámara) y la pose del instante t
    const F = Object.assign({}, FIGURES, { poseAt: (k) => FIGURES.poseAt(k, t) });
    FIG3D.draw(id, 0, cv, F);
    ctx.drawImage(cv, (i % cols) * ${W}, Math.floor(i / cols) * ${H});
  }
  return { n, url: s.toDataURL('image/webp', 0.82) };
};
</script></body></html>`;

const server = http.createServer((req, res) => {
  const name = req.url.split('?')[0].slice(1) || 'mini.html';
  if (name === 'mini.html') { res.setHeader('Content-Type', 'text/html'); return res.end(page); }
  const f = path.join(DIR, path.basename(name));
  if (!fs.existsSync(f)) { res.statusCode = 404; return res.end(); }
  res.setHeader('Content-Type', 'text/javascript');
  res.end(fs.readFileSync(f));
});

(async () => {
  await new Promise((r) => server.listen(0, r));
  const browser = await puppeteer.launch({ executablePath: EDGE, headless: 'new', args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const pg = await browser.newPage();
  pg.on('pageerror', (e) => console.log('error:', e.message));
  await pg.goto(`http://localhost:${server.address().port}/mini.html`);
  const ids = await pg.evaluate(() => FIGURES.ids);
  fs.rmSync(OUT, { recursive: true, force: true });
  fs.mkdirSync(OUT, { recursive: true });
  const meta = {};
  let bytes = 0;
  for (const id of ids) {
    const { n, url } = await pg.evaluate((k) => window.strip(k), id);
    const buf = Buffer.from(url.split(',')[1], 'base64');
    fs.writeFileSync(path.join(OUT, id + '.webp'), buf);
    meta[id] = [n, FPS];
    bytes += buf.length;
  }
  fs.writeFileSync(path.join(DIR, 'mini.json'), JSON.stringify({ w: W, h: H, cols: COLS, figs: meta }));
  console.log(`${ids.length} miniaturas, ${(bytes / 1024 / 1024).toFixed(1)} MB`);
  await browser.close();
  server.close();
})();
