// Brzi pregled: po jedan kadar iz sredine svakog segmenta → jedna slika (kontaktni list).
//   node preview.js skripte/umg1-djed-mraz.json out/pregled.png [od] [do]
const { chromium } = require('playwright');
const http = require('http'); const fs = require('fs'); const path = require('path');
const { execFileSync } = require('child_process');
const ROOT = __dirname;
const [scriptPath, outPng, from = 0, to = 999] = process.argv.slice(2);
const tl = JSON.parse(fs.readFileSync(scriptPath, 'utf8'));
const MIME = { '.html': 'text/html', '.js': 'text/javascript' };
(async () => {
  const srv = await new Promise(r => { const s = http.createServer((q, a) => { const p = path.join(ROOT, decodeURIComponent(q.url.split('?')[0])); if (!fs.existsSync(p) || fs.statSync(p).isDirectory()) { a.writeHead(404); return a.end(); } a.writeHead(200, { 'Content-Type': MIME[path.extname(p)] || 'application/octet-stream' }); fs.createReadStream(p).pipe(a); }).listen(0, '127.0.0.1', () => r(s)); });
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const page = await browser.newPage({ viewport: { width: 1080, height: 1920 } });
  page.on('pageerror', e => console.error('[stranica]', e.message));
  page.on('console', m => { if (m.type() === 'error') console.error('[stranica]', m.text()); });
  await page.goto(`http://127.0.0.1:${srv.address().port}/scene/index.html`);
  await page.waitForFunction(() => window.__ready === true);
  await page.evaluate(() => document.fonts.ready);
  await page.evaluate(t => window.setup(t), tl);
  const tmp = fs.mkdtempSync('/tmp/claude-0/s/051677581309/scratchpad/pv-');
  const n = tl.segments.length; const files = [];
  for (let i = +from; i < Math.min(n, +to + 1); i++) {
    const tt = await page.evaluate(i => { const S = window.__segTimes; return S[i]; }, i);
    await page.evaluate(t => window.renderAt(t), tt);
    const f = path.join(tmp, String(i).padStart(3, '0') + '.png'); await page.screenshot({ path: f }); files.push(f);
  }
  await browser.close(); srv.close();
  const py = `import sys;from PIL import Image,ImageDraw
fs=sys.argv[2:];c=6;r=(len(fs)+c-1)//c;W,H=270,480
im=Image.new('RGB',(W*c,H*r),'black')
for i,f in enumerate(fs):
  a=Image.open(f).convert('RGB').resize((W,H));d=ImageDraw.Draw(a);d.text((6,4),str(i+${+from}),fill='yellow');im.paste(a,((i%c)*W,(i//c)*H))
im.save(sys.argv[1])`;
  execFileSync('python3', ['-c', py, outPng, ...files]);
  console.log('Pregled:', outPng);
})().catch(e => { console.error(e); process.exit(1); });
