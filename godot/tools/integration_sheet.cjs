// Integration sheet: the same autoplay points on every lead build, side by side with the build before.
// node tools/integration_sheet.cjs <build name, e.g. mungil-034354> [autoplay seconds=480] [story points=18] [gotos=a|b|label=@x,y,z,yaw,island]
// Short pass (low battery): node tools/integration_sheet.cjs <build> 150 6 "duel|duel.mujin"
// Wrap it: run-slot.sh node tools/integration_sheet.cjs mungil-XXXXXX
// Part A: a fresh journey on 50901 (headless Chromium 390x844, no save), the title's ▷ (tour on), and a shot the first
//   time each speaker talks and each new story caption shows (so the points follow the story, not the clock).
// Part B: fixed gotos for places the first minutes never reach (duels, water, guest), through live/tune-lead.json.
// Shots: bundles/integration-sheets/shots/<build>/NN-<label>.png. Sheet: bundles/integration-sheets/<build>.jpg,
//   one row per point: the previous build's shot (newest other folder in shots/) | this build's shot.
const { chromium } = require('/Users/jwp/mungil-render-40ecc73e/node_modules/playwright-core');
const fs = require('fs'), path = require('path'), { execFileSync } = require('child_process');
const ROOT = '/Users/jwp/Developer-Previews/mungil-godot';
const OUT = ROOT + '/bundles/integration-sheets', LEAD = ROOT + '/live/tune-lead.json';
const [build, secs] = [process.argv[2], +process.argv[3] || 480];
if (!build) { console.error('usage: integration_sheet.cjs <build> [seconds]'); process.exit(2) }
const GOTOS = (process.argv[5] || 'vista|cast.elder|cast.merchant|cast.sanha|water|duel.mujin|duel|duel.rikyu|guest|cast.sixth|끊긴_다리_다리목에서=@-30.87,29.6,-20.66,-2.4435,0').split(/\|/).filter(Boolean);  // | between points (an @ point has commas); a label=goto names the shot
const MAX_A = +process.argv[4] || 18;  // story points kept from part A
const dir = `${OUT}/shots/${build}`;
fs.mkdirSync(dir, { recursive: true });
const slug = s => s.replace(/[\s/\\:·「」"'?!.,…]+/g, '_').slice(0, 24);
(async () => {
  const b = await chromium.launch({ headless: true, executablePath: process.env.HOME + '/Library/Caches/ms-playwright/chromium_headless_shell-1248/chrome-headless-shell-mac-arm64/chrome-headless-shell', args: ['--use-angle=metal', '--ignore-gpu-blocklist', '--enable-gpu'] });
  const errs = [];
  const page = async () => {
    const p = await b.newPage({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 1, hasTouch: true, isMobile: true });
    p.on('pageerror', e => errs.push(e.message)); p.on('console', m => { if (/SCRIPT ERROR|USER ERROR/.test(m.text())) errs.push(m.text()) });
    return p;
  };
  let n = 0;
  const shot = async (p, label) => { await p.screenshot({ path: `${dir}/${String(++n).padStart(2, '0')}-${slug(label)}.png` }) };
  // Part A
  const p = await page();
  await p.goto(''+(process.env.MG_URL||'http://127.0.0.1:50901')+'/', { waitUntil: 'commit', timeout: 120000 });
  let t0 = 0;
  for (const s = Date.now(); !t0 && Date.now() - s < 150000;) {
    await p.waitForTimeout(1000);
    if (await p.evaluate(() => { const e = document.getElementById('introTour'); if (e && e.offsetParent !== null) { e.click(); return true } return false })) t0 = Date.now();
  }
  const seen = new Set();
  while (t0 && Date.now() - t0 < secs * 1000 && n < MAX_A) {
    await p.waitForTimeout(1000);
    const got = await p.evaluate(() => {
      const vis = id => { const e = document.getElementById(id); return e && e.offsetParent !== null ? e.innerText.trim() : '' };
      return { talk: vis('talk').split('\n')[0], cap: vis('teaStoryLine').slice(0, 30), fox: /여우|교감/.test(vis('use')) };
    });
    for (const k of [got.talk && 'talk:' + got.talk, got.cap && 'cap:' + got.cap, got.fox && 'fox:여우 교감']) {
      if (k && !seen.has(k)) { seen.add(k); await p.waitForTimeout(1200); await shot(p, k.replace(/^\w+:/, '')) }
    }
  }
  await p.close();
  // Part B
  const tpl = JSON.parse(fs.readFileSync(ROOT + '/studio-data/templates/내 기본.json', 'utf8')).values;
  fs.writeFileSync(LEAD, JSON.stringify(tpl));
  const q = await page();
  const logs = []; q.on('console', m => logs.push(m.text()));
  await q.goto(''+(process.env.MG_URL||'http://127.0.0.1:50901')+'/?tune=tune-lead.json');
  for (let i = 0; i < 1500 && !logs.some(l => /first frame/.test(l)); i++) await q.waitForTimeout(100);
  await q.waitForTimeout(800); await q.tap('#start').catch(() => {});
  for (let i = 0; i < 160 && !(await q.evaluate(() => !!document.getElementById('ruinsSkip'))); i++) await q.waitForTimeout(250);
  await q.waitForTimeout(3000); await q.evaluate(() => { const e = document.getElementById('ruinsSkip'); if (e) e.click() });
  await q.waitForTimeout(8000);
  for (const e of GOTOS) {
    const [g, name] = e.includes('=') ? e.split('=').reverse() : [e, 'goto_' + e];  // label=goto, e.g. 끊긴_다리=@x,y,z,yaw,island
    fs.writeFileSync(LEAD, JSON.stringify({ ...tpl, goto: g + '#' + Date.now() }));
    await q.waitForTimeout(7000);
    await shot(q, name);
  }
  fs.writeFileSync(LEAD, '{}');
  await q.close();
  // Part C: 하루's arrival, from a seeded save just before it (HARU_SAVE, default /tmp/mg-s15/save-haru-map.json), tour on
  const hs = process.env.HARU_SAVE || '/tmp/mg-s15/save-haru-map.json';
  if (fs.existsSync(hs)) {
    const h = await page();
    await h.addInitScript(s => { if (!sessionStorage.getItem('seeded')) { localStorage.clear(); localStorage.setItem('mungil.tea.v2', s); sessionStorage.setItem('seeded', '1') } }, fs.readFileSync(hs, 'utf8'));
    await h.goto(''+(process.env.MG_URL||'http://127.0.0.1:50901')+'/', { waitUntil: 'commit', timeout: 120000 });
    let on = false;
    for (const s = Date.now(); !on && Date.now() - s < 150000;) { await h.waitForTimeout(1000); on = await h.evaluate(() => { const e = document.getElementById('introTour'); if (e && e.offsetParent !== null) { e.click(); return true } return false }) }
    for (const t of [6, 12, 20]) { await h.waitForTimeout(on ? (t === 6 ? 6000 : t === 12 ? 6000 : 8000) : 0); if (on) await shot(h, '하루_등장_' + t + 's') }
    await h.close();
  }
  // Part D: an extra shot dropped in by hand (ride demo frames): EXTRA=/path/a.png:label,/path/b.png:label
  for (const e of (process.env.EXTRA || '').split(',').filter(Boolean)) { const [f, l] = e.split(':'); if (fs.existsSync(f)) fs.copyFileSync(f, `${dir}/${String(++n).padStart(2, '0')}-${slug(l)}.png`) }
  await b.close();
  fs.writeFileSync(`${dir}/errors.txt`, errs.join('\n'));
  // Sheet
  const prev = fs.readdirSync(`${OUT}/shots`).filter(d => d !== build && fs.statSync(`${OUT}/shots/${d}`).isDirectory())
    .sort((a, c) => fs.statSync(`${OUT}/shots/${a}`).mtimeMs - fs.statSync(`${OUT}/shots/${c}`).mtimeMs).pop() || '';
  const py = `
import sys, os, re
from PIL import Image, ImageDraw, ImageFont
try:
    F = ImageFont.truetype('/System/Library/Fonts/AppleSDGothicNeo.ttc', 14)
except Exception:
    F = None
cur, prev, out, name, pname = sys.argv[1:6]
key = lambda f: re.sub(r'^\\d+-', '', f)
cf = sorted(f for f in os.listdir(cur) if f.endswith('.png'))
pf = {key(f): f for f in os.listdir(prev) if f.endswith('.png')} if prev else {}
W, H, L = 260, 563, 22
s = Image.new('RGB', (2 * W, L + len(cf) * (H + L)), (24, 24, 24)); d = ImageDraw.Draw(s)
d.text((4, 4), pname or '(no previous)', fill=(200, 200, 200), font=F); d.text((W + 4, 4), name, fill=(255, 220, 120), font=F)
for i, f in enumerate(cf):
    y = L + i * (H + L)
    d.text((4, y + 4), key(f)[:-4], fill=(230, 230, 230), font=F)
    if key(f) in pf:
        s.paste(Image.open(os.path.join(prev, pf[key(f)])).convert('RGB').resize((W, H)), (0, y + L))
    s.paste(Image.open(os.path.join(cur, f)).convert('RGB').resize((W, H)), (W, y + L))
s.save(out, quality=82)
`;
  execFileSync('python3', ['-c', py, dir, prev ? `${OUT}/shots/${prev}` : '', `${OUT}/${build}.jpg`, build, prev]);
  console.log(`sheet ${OUT}/${build}.jpg (${n} points, previous ${prev || 'none'}, page errors ${errs.length})`);
})();
