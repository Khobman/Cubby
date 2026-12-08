// Generates Cubby mockup pages (HTML) and screenshots them with Playwright.
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

const ICON_DIR = path.join(__dirname, 'node_modules/lucide-static/icons');
function ic(name, size = 16, color = 'currentColor', sw = 1.8) {
  let s = fs.readFileSync(path.join(ICON_DIR, name + '.svg'), 'utf8').replace(/<!--.*?-->/s, '');
  s = s.replace(/width="24"/, `width="${size}"`).replace(/height="24"/, `height="${size}"`)
       .replace(/stroke-width="2"/, `stroke-width="${sw}"`)
       .replace('<svg', `<svg style="color:${color};display:block;flex:none"`);
  return s;
}

const T = { blue:'#0a84ff', indigo:'#5e5ce6', orange:'#ff9f0a', pink:'#ff375f', graphite:'#8e8e93', green:'#30d158', teal:'#40c8e0' };
const DRAWERS = [
  { name:'Downloads', icon:'arrow-down-to-line', tint:T.blue, count:14 },
  { name:'Work', icon:'briefcase', tint:T.indigo, count:12 },
  { name:'School', icon:'graduation-cap', tint:T.orange, count:8 },
  { name:'Images', icon:'image', tint:T.pink, count:23 },
  { name:'Temporary', icon:'clock', tint:T.graphite, count:5 },
];

// ---------- thumbnails ----------
function docThumb(label, color, w = 46) {
  const h = Math.round(w * 1.28);
  return `<div style="width:${w}px;height:${h}px;background:#fff;border-radius:3px;box-shadow:0 1px 2px rgba(0,0,0,.18),0 0 0 .5px rgba(0,0,0,.12);position:relative;overflow:hidden;padding:${w*.14}px ${w*.12}px">
    <div style="height:${w*.09}px;width:70%;background:#2c2c2e;border-radius:1px;margin-bottom:${w*.07}px"></div>
    ${[90,100,80,95,60,85].map(p=>`<div style="height:${Math.max(1.5,w*.035)}px;width:${p}%;background:#d1d1d6;margin-bottom:${w*.05}px;border-radius:1px"></div>`).join('')}
    <div style="position:absolute;bottom:${w*.08}px;left:50%;transform:translateX(-50%);background:${color};color:#fff;font-size:${Math.max(6,w*.15)}px;font-weight:700;padding:1px 4px;border-radius:2px;letter-spacing:.02em">${label}</div></div>`;
}
function photoThumb(bg, w = 64, h = 48) {
  return `<div style="width:${w}px;height:${h}px;border-radius:4px;background:${bg};box-shadow:0 1px 2px rgba(0,0,0,.2),0 0 0 .5px rgba(0,0,0,.1)"></div>`;
}
const PHOTO1 = 'linear-gradient(160deg,#f6d365 0%,#fda085 45%,#7b4397 100%)';
const PHOTO2 = 'radial-gradient(circle at 70% 30%,#fff7d6 0 8%,transparent 9%),linear-gradient(180deg,#89c4f4 0%,#c9e3f6 55%,#5a8f5a 56%,#3e6e3e 100%)';
const PHOTO3 = 'linear-gradient(135deg,#355c7d,#6c5b7b 50%,#c06c84)';
function shotThumb(w = 64, h = 44) {
  return `<div style="width:${w}px;height:${h}px;border-radius:4px;background:linear-gradient(135deg,#a1c4fd,#c2e9fb);box-shadow:0 1px 2px rgba(0,0,0,.2);position:relative;overflow:hidden">
    <div style="position:absolute;left:10%;top:16%;width:80%;height:70%;background:#fff;border-radius:3px;box-shadow:0 1px 3px rgba(0,0,0,.2)">
      <div style="height:16%;background:#ececec;border-radius:3px 3px 0 0;display:flex;gap:2px;padding:1px 3px;align-items:center">${['#ff5f57','#febc2e','#28c840'].map(c=>`<i style="width:3px;height:3px;border-radius:50%;background:${c}"></i>`).join('')}</div>
      <div style="margin:4px;height:3px;width:60%;background:#d1d1d6"></div><div style="margin:4px;height:3px;width:40%;background:#d1d1d6"></div></div></div>`;
}
function videoThumb(w = 64, h = 40) {
  return `<div style="width:${w}px;height:${h}px;border-radius:4px;background:linear-gradient(135deg,#1d2b64,#f8cdda);box-shadow:0 1px 2px rgba(0,0,0,.25);display:flex;align-items:center;justify-content:center">
    <div style="width:16px;height:16px;border-radius:50%;background:rgba(255,255,255,.85);display:flex;align-items:center;justify-content:center">${ic('play',9,'#1d1d1f',2.5)}</div></div>`;
}
function iconTile(icon, color, bg, w = 50) {
  return `<div style="width:${w}px;height:${w}px;border-radius:${w*.22}px;background:${bg};display:flex;align-items:center;justify-content:center;box-shadow:0 0 0 .5px rgba(0,0,0,.08)">${ic(icon, w*.46, color, 1.7)}</div>`;
}
function folderThumb(w = 56) {
  return `<svg width="${w}" height="${w*.8}" viewBox="0 0 56 45"><path d="M3 8a4 4 0 0 1 4-4h13l4 4h25a4 4 0 0 1 4 4v27a4 4 0 0 1-4 4H7a4 4 0 0 1-4-4z" fill="#62b7f5"/><path d="M3 14a4 4 0 0 1 4-4h42a4 4 0 0 1 4 4v25a4 4 0 0 1-4 4H7a4 4 0 0 1-4-4z" fill="#8fd0ff"/></svg>`;
}

const WORK_ITEMS = [
  { name:'Pitch Deck v3.pdf', thumb:()=>docThumb('PDF','#ff3b30'), meta:'PDF document · 4.2 MB', added:'Today' },
  { name:'Moodboard.png', thumb:()=>photoThumb(PHOTO1), meta:'PNG image · 2.1 MB', added:'Today' },
  { name:'Brand Assets', thumb:()=>folderThumb(), meta:'Folder · 38 items', added:'Yesterday' },
  { name:'Budget 2027.xlsx', thumb:()=>docThumb('XLS','#1d8f4e'), meta:'Spreadsheet · 88 KB', added:'Yesterday' },
  { name:'Screenshot 2026-12-07 at 4.12 PM.png', short:'Screenshot 4.12 PM.png', thumb:()=>shotThumb(), meta:'PNG image · 640 KB', added:'Dec 7' },
  { name:'figma.com/file/launch', short:'Launch board', thumb:()=>iconTile('globe','#5e5ce6','#ecebff'), meta:'Link · figma.com', added:'Dec 7', link:true },
  { name:'Demo Recording.mov', thumb:()=>videoThumb(), meta:'QuickTime movie · 128 MB', added:'Dec 6' },
  { name:'Interview.m4a', thumb:()=>iconTile('music','#ff375f','#ffe8ee'), meta:'Audio · 18 MB', added:'Dec 6' },
  { name:'Contract Draft.docx', thumb:()=>docThumb('DOC','#2b6cd9'), meta:'Original file was moved to Trash', added:'Dec 5', missing:true },
  { name:'Meeting Notes.md', thumb:()=>docThumb('MD','#636366'), meta:'Markdown · 6 KB', added:'Dec 4' },
  { name:'Team Offsite.heic', thumb:()=>photoThumb(PHOTO2), meta:'HEIC image · 3.3 MB', added:'Dec 3' },
  { name:'Invoice-0423.pdf', thumb:()=>docThumb('PDF','#ff3b30'), meta:'PDF document · 210 KB', added:'Dec 2' },
];

// ---------- base css ----------
const CSS = `
*{box-sizing:border-box;margin:0;padding:0}
body{font-family:Inter,system-ui,sans-serif;-webkit-font-smoothing:antialiased;font-size:13px;letter-spacing:-.008em;color:#1d1d1f;font-feature-settings:"cv11","ss01"}
.wall{position:absolute;inset:0;background:
 radial-gradient(1200px 700px at 15% 85%,#f2b8a2 0%,transparent 60%),
 radial-gradient(900px 600px at 85% 15%,#9fb6e8 0%,transparent 60%),
 radial-gradient(800px 700px at 60% 75%,#c7a8d8 0%,transparent 60%),
 linear-gradient(135deg,#e9d6cf,#b9c6e6)}
.dark .wall{background:radial-gradient(1200px 700px at 15% 85%,#3a2a4a 0%,transparent 60%),radial-gradient(900px 600px at 85% 15%,#1f3a5a 0%,transparent 60%),linear-gradient(135deg,#1a1a2a,#232a3a)}
.menubar{position:absolute;top:0;left:0;right:0;height:28px;background:rgba(255,255,255,.35);backdrop-filter:blur(30px) saturate(180%);display:flex;align-items:center;padding:0 14px;gap:18px;font-size:13px;font-weight:500;color:#1d1d1f}
.menubar b{font-weight:700}
.menubar .right{margin-left:auto;display:flex;gap:16px;align-items:center}
.dock{position:absolute;bottom:8px;left:50%;transform:translateX(-50%);height:66px;padding:8px 10px;border-radius:20px;background:rgba(255,255,255,.32);backdrop-filter:blur(30px) saturate(180%);box-shadow:0 0 0 .5px rgba(0,0,0,.12),0 10px 30px rgba(0,0,0,.12);display:flex;gap:8px}
.dock i{width:50px;height:50px;border-radius:12px;display:block;box-shadow:0 1px 3px rgba(0,0,0,.15)}
.win{position:absolute;background:#fff;border-radius:12px;box-shadow:0 0 0 .5px rgba(0,0,0,.2),0 24px 60px rgba(0,0,0,.25);overflow:hidden}
.traffic{display:flex;gap:8px}.traffic i{width:12px;height:12px;border-radius:50%;display:block}
.glass{background:rgba(246,246,248,.80);backdrop-filter:blur(40px) saturate(190%);box-shadow:0 0 0 .5px rgba(0,0,0,.14),0 22px 60px rgba(0,0,0,.24),0 2px 8px rgba(0,0,0,.08)}
.dark .glass{background:rgba(40,40,44,.78);box-shadow:0 0 0 .5px rgba(255,255,255,.12),0 22px 60px rgba(0,0,0,.5)}
.tab{position:absolute;display:flex;align-items:center;justify-content:center;flex-direction:column;gap:5px;background:rgba(250,250,252,.72);backdrop-filter:blur(30px) saturate(190%);box-shadow:0 0 0 .5px rgba(0,0,0,.14),0 4px 14px rgba(0,0,0,.14)}
.badge{font-size:10px;font-weight:600;font-variant-numeric:tabular-nums;color:#6e6e73;line-height:1}
.seg{display:inline-flex;background:rgba(0,0,0,.06);border-radius:7px;padding:2px;gap:2px}
.seg span{padding:3px 8px;border-radius:5px;display:flex;align-items:center;gap:4px;font-size:12px;color:#3a3a3c}
.seg span.on{background:#fff;box-shadow:0 1px 2px rgba(0,0,0,.15),0 0 0 .5px rgba(0,0,0,.06);color:#1d1d1f;font-weight:500}
.ibtn{width:26px;height:24px;border-radius:6px;display:flex;align-items:center;justify-content:center;color:#3a3a3c}
.ibtn:hover{background:rgba(0,0,0,.06)}
.search{display:flex;align-items:center;gap:6px;height:28px;padding:0 9px;border-radius:7px;background:rgba(0,0,0,.055);color:#8e8e93;font-size:13px}
.chip{padding:4px 10px;border-radius:20px;font-size:12px;font-weight:500;color:#3a3a3c;background:rgba(0,0,0,.05);white-space:nowrap}
.chip.on{color:#fff}
.label{font-size:11px;font-weight:600;color:#86868b;text-transform:uppercase;letter-spacing:.04em}
.anno{position:absolute;font-size:13px;font-weight:600;color:#fff;background:#1d1d1f;padding:7px 11px;border-radius:9px;box-shadow:0 6px 20px rgba(0,0,0,.25);line-height:1.35;max-width:260px}
.anno small{display:block;font-weight:400;color:#d1d1d6;font-size:12px;margin-top:2px}
.num{display:inline-flex;width:20px;height:20px;border-radius:50%;background:#0a84ff;color:#fff;font-size:11px;align-items:center;justify-content:center;margin-right:6px;font-weight:700;vertical-align:-4px}
`;

// ---------- desktop ----------
const SW = 1440, SH = 900, MENU = 28, DOCK = 82;
function tabsGeometry(o) {
  const n = DRAWERS.length, L = o.len ?? 88, Th = o.th ?? 34, S = o.gap ?? 8, edge = o.edge ?? 'right';
  const total = n * L + (n - 1) * S;
  const vTop = MENU, vH = SH - MENU - DOCK;
  const y0 = vTop + (vH - total) / 2;
  return DRAWERS.map((d, i) => {
    if (edge === 'right') return { x: SW - Th, y: y0 + i * (L + S), w: Th, h: L };
    if (edge === 'left') return { x: 0, y: y0 + i * (L + S), w: Th, h: L };
    const x0 = (SW - total) / 2;
    return { x: x0 + i * (L + S), y: MENU, w: L, h: Th };
  });
}
function tabsHTML(o = {}) {
  const g = tabsGeometry(o), edge = o.edge ?? 'right', r = o.radius ?? 10;
  return DRAWERS.map((d, i) => {
    const t = g[i]; const open = o.open === i, hover = o.hover === i, drop = o.drop === i;
    const radius = edge === 'right' ? `${r}px 0 0 ${r}px` : edge === 'left' ? `0 ${r}px ${r}px 0` : `0 0 ${r}px ${r}px`;
    const shift = (open || hover || drop) ? (edge === 'right' ? -5 : 5) : 0;
    const w = t.w + Math.abs(shift);
    const bg = open ? d.tint : drop ? d.tint + '33' : (o.style === 'tinted' ? d.tint + '26' : 'rgba(250,250,252,.72)');
    const col = open ? '#fff' : d.tint;
    const extra = drop ? `outline:2px solid ${d.tint};outline-offset:-2px;` : '';
    return `<div class="tab" style="left:${edge==='right'?t.x+shift:t.x}px;top:${t.y}px;width:${edge==='top'?t.w:w}px;height:${t.h}px;border-radius:${radius};background:${bg};${extra}">
      ${ic(d.icon, 16, col, 2)}${o.counts !== false ? `<span class="badge" style="${open?'color:rgba(255,255,255,.85)':''}">${d.count}</span>` : ''}</div>`;
  }).join('');
}
function menubar() {
  return `<div class="menubar"><b>Finder</b><span>File</span><span>Edit</span><span>View</span><span>Go</span><span>Window</span><span>Help</span>
  <div class="right">${ic('inbox',16,'#1d1d1f',2)}${ic('wifi',16,'#1d1d1f',2)}${ic('battery-full',18,'#1d1d1f',1.8)}<span>Mon Dec 8&nbsp;&nbsp;8:14 PM</span></div></div>`;
}
function dock() {
  const c = ['linear-gradient(#6ec6ff,#1e88e5)','linear-gradient(#ffffff,#e5e5ea)','linear-gradient(#ffd54f,#ffa000)','linear-gradient(#81c784,#388e3c)','linear-gradient(#f48fb1,#d81b60)','linear-gradient(#b39ddb,#5e35b1)','linear-gradient(#90a4ae,#455a64)','linear-gradient(#ffab91,#f4511e)'];
  return `<div class="dock">${c.map(g=>`<i style="background:${g}"></i>`).join('')}</div>`;
}
function bgWindow() {
  // a generic document editor window to show the overlay floats over apps
  return `<div class="win" style="left:150px;top:90px;width:820px;height:600px">
    <div style="height:44px;background:#f6f6f6;border-bottom:.5px solid #d8d8d8;display:flex;align-items:center;padding:0 14px;gap:14px">
      <div class="traffic"><i style="background:#ff5f57"></i><i style="background:#febc2e"></i><i style="background:#28c840"></i></div>
      <span style="font-weight:600;color:#3a3a3c;margin-left:8px">Quarterly Plan</span></div>
    <div style="padding:46px 80px;color:#3a3a3c">
      <div style="font-size:26px;font-weight:700;color:#1d1d1f;margin-bottom:14px;letter-spacing:-.02em">Q1 Launch Plan</div>
      ${[100,96,92,98,60,0,94,99,88,70,0,97,90,85].map(p=>p?`<div style="height:9px;width:${p}%;background:#e5e5ea;border-radius:3px;margin-bottom:11px"></div>`:'<div style="height:16px"></div>').join('')}
    </div></div>`;
}

function itemTile(it, opts = {}) {
  const sel = opts.selected, hov = opts.hover;
  return `<div style="width:84px;padding:8px 2px 6px;border-radius:8px;display:flex;flex-direction:column;align-items:center;gap:6px;${sel?'background:rgba(94,92,230,.16)':hov?'background:rgba(0,0,0,.045)':''}">
    <div style="height:60px;display:flex;align-items:center;justify-content:center;position:relative;${it.missing?'filter:grayscale(1);opacity:.45':''}">${it.thumb()}</div>
    ${it.missing?`<div style="margin-top:-24px;margin-left:44px;width:18px;height:18px;border-radius:50%;background:#ffcc00;display:flex;align-items:center;justify-content:center;box-shadow:0 1px 3px rgba(0,0,0,.25);position:relative;z-index:2">${ic('triangle-alert',11,'#1d1d1f',2.4)}</div>`:''}
    <div style="font-size:11.5px;line-height:1.25;text-align:center;max-width:80px;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden;${sel?'color:#fff;background:#5e5ce6;border-radius:4px;padding:0 4px':''};${it.missing?'color:#8e8e93':''}">${it.short||it.name}</div></div>`;
}

function itemRow(it, opts = {}) {
  return `<div style="display:flex;align-items:center;gap:11px;padding:6px 10px;border-radius:7px;${opts.sel?'background:rgba(94,92,230,.14)':''}">
    <div style="width:38px;height:38px;display:flex;align-items:center;justify-content:center;transform:scale(.62);transform-origin:center;${it.missing?'filter:grayscale(1);opacity:.45':''}">${it.thumb()}</div>
    <div style="flex:1;min-width:0"><div style="font-weight:500;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;${it.missing?'color:#8e8e93':''}">${it.short||it.name}</div>
    <div style="font-size:11.5px;color:${it.missing?'#b07d00':'#86868b'};margin-top:1px;display:flex;align-items:center;gap:4px">${it.missing?ic('triangle-alert',11,'#d79b00',2.2):''}${it.meta}</div></div>
    <div style="font-size:11.5px;color:#86868b">${it.added}</div></div>`;
}

function panelHTML(o = {}) {
  const d = DRAWERS[1];
  const W = o.w ?? 404, H = o.h ?? 540;
  const list = o.layout === 'list';
  const body = list
    ? `<div style="padding:4px 6px;display:flex;flex-direction:column;gap:1px">${[0,1,8,2,3,4,5,6].map(k=>WORK_ITEMS[k]).map((it,i)=>itemRow(it,{sel:i===2})).join('')}</div>`
    : `<div style="display:grid;grid-template-columns:repeat(4,84px);justify-content:space-between;padding:6px 12px;row-gap:4px">${WORK_ITEMS.map((it,i)=>itemTile(it,{selected:i===0,hover:i===6})).join('')}</div>`;
  return `<div class="glass" style="position:absolute;left:${o.x}px;top:${o.y}px;width:${W}px;height:${H}px;border-radius:14px;overflow:hidden;display:flex;flex-direction:column">
    <div style="display:flex;align-items:center;gap:10px;padding:14px 14px 10px">
      <div style="width:30px;height:30px;border-radius:8px;background:${d.tint};display:flex;align-items:center;justify-content:center">${ic(d.icon,16,'#fff',2)}</div>
      <div style="flex:1"><div style="font-size:15px;font-weight:650;letter-spacing:-.015em">Work</div><div style="font-size:11.5px;color:#86868b">12 items · 1 missing</div></div>
      <div class="seg"><span class="${list?'':'on'}">${ic('layout-grid',13)}</span><span class="${list?'on':''}">${ic('list',13)}</span></div>
      <div class="ibtn">${ic('plus',16)}</div><div class="ibtn">${ic('ellipsis',16)}</div></div>
    <div style="padding:0 14px 10px"><div class="search">${ic('search',14,'#8e8e93')}<span>Search Work</span><span style="margin-left:auto;font-size:11px;color:#aeaeb2">⌘F</span></div></div>
    <div style="display:flex;gap:6px;padding:0 14px 12px">
      <span class="chip on" style="background:${d.tint}">All</span><span class="chip">Q1 Launch</span><span class="chip">Invoices</span><span class="chip">Notes</span><span class="chip" style="padding:4px 7px">${ic('plus',12,'#3a3a3c',2.2)}</span></div>
    <div style="height:.5px;background:rgba(0,0,0,.1)"></div>
    <div style="flex:1;overflow:hidden;padding-top:4px">${body}</div>
    <div style="height:.5px;background:rgba(0,0,0,.08)"></div>
    <div style="padding:8px 14px;font-size:11.5px;color:#86868b;display:flex;justify-content:space-between"><span>Drop files or links here to add them</span><span>⌃⌥2</span></div>
  </div>`;
}

function desktop(o = {}) {
  return `<div class="${o.dark?'dark':''}" style="position:relative;width:${SW}px;height:${SH}px;overflow:hidden">
    <div class="wall"></div>${o.noWindow?'':bgWindow()}${menubar()}${dock()}
    ${o.extra||''}${tabsHTML(o.tabs||{})}${o.panel?panelHTML(o.panel):''}${o.after||''}</div>`;
}
function miniDesktop(scale, o) {
  return `<div style="width:${SW*scale}px;height:${SH*scale}px;overflow:hidden;border-radius:8px;box-shadow:0 0 0 .5px rgba(0,0,0,.15)">
    <div style="transform:scale(${scale});transform-origin:0 0">${desktop(o)}</div></div>`;
}

function page(inner, w, h) {
  return `<!doctype html><html><head><meta charset="utf-8"><style>${CSS}</style></head><body style="width:${w}px;height:${h}px;overflow:hidden;position:relative">${inner}</body></html>`;
}

// ---------- 1: overlay explained ----------
const g = tabsGeometry({});
const stripTop = g[0].y - 10, stripBot = g[4].y + g[4].h + 10;
const p1 = desktop({
  tabs: { hover: 2 },
  after: `
  <div style="position:absolute;left:${SW-46}px;top:${stripTop}px;width:46px;height:${stripBot-stripTop}px;border:2px dashed rgba(10,132,255,.9);border-radius:12px;background:rgba(10,132,255,.06)"></div>
  <div class="anno" style="left:${SW-390}px;top:${stripTop-8}px"><span class="num">1</span>The overlay<small>A see-through strip on the screen edge. It stays above every app, even fullscreen ones, and doesn't steal focus.</small></div>
  <div class="anno" style="left:${SW-390}px;top:${g[2].y+8}px"><span class="num">2</span>Hover a tab<small>It nudges out a little. Click it, or hover if you prefer, to open the drawer.</small></div>
  <div class="anno" style="left:${SW-390}px;top:${stripBot-70}px"><span class="num">3</span>Item counts<small>Optional. Each tab has its own icon or name and its own color.</small></div>
  <div class="anno" style="left:420px;top:380px"><span class="num">4</span>Everything else is click-through<small>The rest of the overlay is invisible, so you keep working in your apps as usual.</small></div>`
});

// ---------- 2: expanded ----------
const wt = g[1];
const PW = 404, PH = 540;
const p2 = desktop({ tabs: { open: 1 }, panel: { x: SW - 34 - 10 - PW, y: Math.min(Math.max(wt.y + wt.h/2 - PH/2, MENU + 10), SH - DOCK - PH - 10), w: PW, h: PH } });

// ---------- 3: list + context menu + drag-in ----------
const p3panelY = Math.min(Math.max(wt.y + wt.h/2 - PH/2, MENU + 10), SH - DOCK - PH - 10);
const ctxX = SW - 34 - 10 - PW + 150, ctxY = p3panelY + 470;
const ctx = `<div class="glass" style="position:absolute;left:${ctxX-170}px;top:${ctxY-250}px;width:210px;border-radius:9px;padding:5px;font-size:13px">
  ${[['Locate Original…','folder-open',true],['Remove from Drawer','trash-2'],['—'],['Open','square-arrow-out-up-right',false,true],['Show in Finder','folder',false,true],['Rename…','pencil'],['Move to Collection','layers',false,false,true],['Move to Drawer','inbox',false,false,true]]
   .map(([t,i,hl,dis,sub])=>t==='—'?'<div style="height:.5px;background:rgba(0,0,0,.12);margin:5px 8px"></div>':`<div style="display:flex;align-items:center;gap:8px;padding:4px 8px;border-radius:5px;${hl?'background:#5e5ce6;color:#fff':''};${dis?'color:#b0b0b5':''}">${ic(i,14,hl?'#fff':dis?'#b0b0b5':'#3a3a3c')}<span style="flex:1">${t}</span>${sub?ic('chevron-right',12,'#8e8e93'):''}</div>`).join('')}</div>`;
// finder window with a file being dragged into the Images tab
const finder = `<div class="win" style="left:120px;top:130px;width:640px;height:420px">
  <div style="height:52px;background:#f6f6f6;border-bottom:.5px solid #d8d8d8;display:flex;align-items:center;padding:0 14px;gap:14px"><div class="traffic"><i style="background:#ff5f57"></i><i style="background:#febc2e"></i><i style="background:#28c840"></i></div><span style="font-weight:600;margin-left:60px">Downloads</span></div>
  <div style="display:grid;grid-template-columns:repeat(5,1fr);padding:24px;gap:22px">
   ${[photoThumb(PHOTO3,70,52),docThumb('PDF','#ff3b30',48),photoThumb(PHOTO1,70,52),folderThumb(62),docThumb('ZIP','#8e8e93',48),shotThumb(70,48),videoThumb(70,44),docThumb('DOC','#2b6cd9',48)].map((t,i)=>`<div style="display:flex;flex-direction:column;align-items:center;gap:6px;${i===0?'opacity:.35':''}"><div style="height:64px;display:flex;align-items:center">${t}</div><span style="font-size:11.5px">${['Sunset.jpg','Syllabus.pdf','Poster.png','Photos','Archive.zip','Screenshot.png','Clip.mov','Essay.docx'][i]}</span></div>`).join('')}
  </div></div>`;
const g3 = tabsGeometry({});
const drag = `<div style="position:absolute;left:${SW-112}px;top:${g3[3].y+14}px;opacity:.9;transform:rotate(-4deg)">${photoThumb(PHOTO3,70,52)}</div>
  <div style="position:absolute;left:${SW-56}px;top:${g3[3].y+52}px;width:18px;height:18px;border-radius:50%;background:#30d158;color:#fff;font-weight:700;font-size:13px;display:flex;align-items:center;justify-content:center;box-shadow:0 1px 3px rgba(0,0,0,.3)">+</div>
  <div class="anno" style="left:${SW-430}px;top:${g3[3].y+100}px"><span class="num">1</span>Drop a file on any tab<small>It's added without opening the drawer. Keep hovering and the drawer springs open.</small></div>`;
const p3 = desktop({ noWindow: true, extra: finder, tabs: { open: 1, drop: 3 }, panel: { x: SW - 34 - 10 - PW, y: 50, w: PW, h: 420, layout: 'list' },
  after: `${ctx.replace(`top:${ctxY-250}px`,`top:240px`).replace(`left:${ctxX-170}px`,`left:${SW-34-10-PW-180}px`)}${drag}
  <div class="anno" style="left:${SW-34-10-PW-470}px;top:250px"><span class="num">2</span>Missing files are flagged<small>If an original is deleted or its drive is ejected, Cubby says so and offers Locate or Remove.</small></div>` });

// ---------- dashboard shell ----------
function sidebar(sel) {
  const row = (icon, label, key, color, badge) => `<div style="display:flex;align-items:center;gap:8px;padding:5px 8px;border-radius:6px;${sel===key?'background:rgba(0,0,0,.08)':''}">${ic(icon,15,color||'#0a84ff',1.9)}<span style="flex:1">${label}</span>${badge!=null?`<span style="font-size:11.5px;color:#86868b;font-variant-numeric:tabular-nums">${badge}</span>`:''}</div>`;
  return `<div style="width:220px;flex:none;background:rgba(236,236,240,.92);border-right:.5px solid rgba(0,0,0,.1);padding:52px 10px 10px;display:flex;flex-direction:column;gap:1px;font-size:13px">
    ${row('layout-dashboard','Overview','overview')}
    <div class="label" style="padding:14px 8px 4px">Drawers</div>
    ${DRAWERS.map(d=>row(d.icon,d.name,d.name,d.tint,d.count)).join('')}
    <div class="label" style="padding:14px 8px 4px">Customize</div>
    ${row('paintbrush','Appearance','appearance')}${row('mouse-pointer-click','Behavior','behavior')}${row('command','Shortcuts','shortcuts')}${row('settings','General','general')}
    <div style="margin-top:auto;display:flex;align-items:center;gap:6px;padding:6px 8px;color:#3a3a3c">${ic('plus',15,'#3a3a3c')}New Drawer</div></div>`;
}
function dashWindow(sel, content, W = 1180, H = 760) {
  return `<div class="win" style="left:${(1360-W)/2}px;top:${(860-H)/2}px;width:${W}px;height:${H}px;display:flex">
    <div style="position:absolute;left:18px;top:18px" class="traffic"><i style="background:#ff5f57"></i><i style="background:#febc2e"></i><i style="background:#28c840"></i></div>
    ${sidebar(sel)}<div style="flex:1;min-width:0;position:relative;background:#fff">${content}</div></div>`;
}
const card = (inner, extra = '') => `<div style="background:#fbfbfd;border-radius:10px;box-shadow:0 0 0 .5px rgba(0,0,0,.12);${extra}">${inner}</div>`;

// ---------- 4: dashboard overview ----------
const recent = WORK_ITEMS.slice(0, 5).map((it, i) => ({ ...it, drawer: [DRAWERS[1],DRAWERS[3],DRAWERS[1],DRAWERS[0],DRAWERS[2]][i] }));
const overview = `<div style="padding:44px 32px 24px">
  <div style="display:flex;align-items:flex-end;justify-content:space-between;margin-bottom:20px">
   <div><div style="font-size:24px;font-weight:700;letter-spacing:-.022em">Overview</div><div style="color:#86868b;margin-top:3px">5 drawers on your desktop · 62 items · nothing copied</div></div>
   <div style="display:flex;gap:8px"><div style="padding:5px 12px;border-radius:7px;box-shadow:0 0 0 .5px rgba(0,0,0,.2),0 1px 1px rgba(0,0,0,.06);font-weight:500">Customize Look</div><div style="padding:5px 12px;border-radius:7px;background:#0a84ff;color:#fff;font-weight:500">New Drawer</div></div></div>
  <div style="display:flex;gap:16px;margin-bottom:22px">
   ${card(`<div style="padding:12px 14px 10px;display:flex;justify-content:space-between;align-items:center"><span style="font-weight:600">Your desktop</span><span style="font-size:11.5px;color:#86868b">Right edge · Click to open</span></div><div style="padding:0 14px 14px">${miniDesktop(0.405,{tabs:{open:1},panel:{x:SW-34-10-PW,y:150,w:PW,h:PH}})}</div>`,'flex:none')}
   <div style="flex:1;display:flex;flex-direction:column;gap:12px">
    ${[['62','Items stored','inbox','#0a84ff'],['5','Drawers','layers','#5e5ce6'],['1','Missing file','triangle-alert','#ff9f0a']].map(([n,l,i,c])=>card(`<div style="padding:14px 16px;display:flex;align-items:center;gap:12px">${iconTile(i,c,c+'1f',34)}<div><div style="font-size:22px;font-weight:700;font-variant-numeric:tabular-nums;letter-spacing:-.02em">${n}</div><div style="font-size:12px;color:#86868b">${l}</div></div></div>`,'flex:1')).join('')}
   </div></div>
  <div style="display:flex;gap:16px">
   <div style="flex:1.25"><div style="font-weight:600;margin-bottom:10px">Drawers</div>
    <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:10px">${DRAWERS.map((d,i)=>card(`<div style="padding:12px">
      <div style="display:flex;align-items:center;gap:8px;margin-bottom:10px"><div style="width:26px;height:26px;border-radius:7px;background:${d.tint};display:flex;align-items:center;justify-content:center">${ic(d.icon,14,'#fff',2)}</div><span style="font-weight:600;flex:1">${d.name}</span>${ic(i===4?'eye-off':'eye',14,'#aeaeb2')}</div>
      <div style="display:flex;gap:4px;height:30px;align-items:center">${[PHOTO1,PHOTO2,PHOTO3,'linear-gradient(#eee,#ddd)'].slice(0,(i%3)+2).map(b=>`<div style="width:30px;height:30px;border-radius:5px;background:${b};box-shadow:0 0 0 .5px rgba(0,0,0,.1)"></div>`).join('')}</div>
      <div style="font-size:11.5px;color:#86868b;margin-top:8px">${d.count} items${i===4?' · hidden':''}</div></div>`)).join('')}
      ${card(`<div style="height:100%;min-height:110px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:6px;color:#86868b">${ic('plus',18,'#86868b')}<span style="font-size:12px">New Drawer</span></div>`,'background:transparent;box-shadow:inset 0 0 0 1px rgba(0,0,0,.12);border:none')}
    </div></div>
   <div style="flex:1"><div style="font-weight:600;margin-bottom:10px">Recently added</div>
    ${card(recent.map((it,i)=>`<div style="display:flex;align-items:center;gap:10px;padding:8px 12px;${i?'border-top:.5px solid rgba(0,0,0,.07)':''}"><div style="width:32px;height:32px;display:flex;align-items:center;justify-content:center;transform:scale(.55)">${it.thumb()}</div><div style="flex:1;min-width:0"><div style="font-weight:500;white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${it.short||it.name}</div><div style="font-size:11.5px;color:#86868b">${it.added}</div></div><span style="font-size:11.5px;padding:2px 8px;border-radius:10px;background:${it.drawer.tint}1a;color:${it.drawer.tint};font-weight:600">${it.drawer.name}</span></div>`).join(''))}
   </div></div></div>`;
const p4 = `<div class="wall"></div>${dashWindow('overview', overview)}`;

// ---------- 5: appearance ----------
function frow(label, ctrl, last) { return `<div style="display:flex;align-items:center;justify-content:space-between;padding:8px 12px;min-height:38px;${last?'':'border-bottom:.5px solid rgba(0,0,0,.07)'}"><span>${label}</span><div style="display:flex;align-items:center;gap:8px">${ctrl}</div></div>`; }
function group(title, rows) { return `<div class="label" style="padding:14px 4px 6px">${title}</div>${card(rows.map((r,i)=>frow(r[0],r[1],i===rows.length-1)).join(''),'background:#f5f5f7')}`; }
const slider = (pct, val) => `<div style="width:150px;height:4px;border-radius:2px;background:#d1d1d6;position:relative"><div style="width:${pct}%;height:100%;background:#0a84ff;border-radius:2px"></div><div style="position:absolute;left:calc(${pct}% - 9px);top:-7px;width:18px;height:18px;border-radius:50%;background:#fff;box-shadow:0 0 0 .5px rgba(0,0,0,.2),0 1px 3px rgba(0,0,0,.25)"></div></div><span style="width:40px;text-align:right;color:#86868b;font-variant-numeric:tabular-nums;font-size:12px">${val}</span>`;
const seg = (opts, on) => `<div class="seg">${opts.map((o,i)=>`<span class="${i===on?'on':''}">${o}</span>`).join('')}</div>`;
const toggle = on => `<div style="width:32px;height:19px;border-radius:10px;background:${on?'#34c759':'#e5e5ea'};position:relative"><div style="position:absolute;top:1.5px;${on?'right:1.5px':'left:1.5px'};width:16px;height:16px;border-radius:50%;background:#fff;box-shadow:0 1px 2px rgba(0,0,0,.25)"></div></div>`;
const popup = t => `<div style="padding:3px 8px 3px 10px;border-radius:6px;box-shadow:0 0 0 .5px rgba(0,0,0,.2),0 1px 1px rgba(0,0,0,.06);background:#fff;display:flex;gap:6px;align-items:center">${t}<span style="color:#86868b;font-size:10px">⌃⌄</span></div>`;
const appearanceForm = `<div style="width:430px;flex:none;height:100%;overflow:hidden;padding:44px 24px 80px;border-right:.5px solid rgba(0,0,0,.08)">
  <div style="font-size:24px;font-weight:700;letter-spacing:-.022em;margin-bottom:2px">Appearance</div><div style="color:#86868b">Preview on the right, then apply.</div>
  ${group('Position',[['Screen edge',seg(['Left','Right','Top','Bottom'],1)],['Position along edge',slider(50,'Center')],['Distance from edge',slider(0,'0 pt')]])}
  ${group('Size',[['Tab width',slider(30,'34 pt')],['Tab height',slider(45,'88 pt')],['Space between tabs',slider(33,'8 pt')],['Corner radius',slider(50,'10 pt')],['Drawer size',`<span style="color:#86868b">404 × 540</span>`]])}
  ${group('Style',[['Tab style',seg(['Glass','Tinted','Solid','Outline'],1)],['Label',popup('Icon + count')],['Transparency',slider(72,'72%')],['Blur',toggle(true)],['Shadow',slider(55,'Soft')]])}
  ${group('Motion',[['Preset',seg(['Snappy','Smooth','Gentle','None'],1)],['Speed',slider(50,'1.0×')]])}
 </div>`;
const appearanceRight = `<div style="flex:1;padding:44px 26px 0;display:flex;flex-direction:column;gap:12px">
  <div style="display:flex;justify-content:space-between;align-items:center"><span style="font-weight:600">Live preview</span>${seg(['Light','Dark'],0)}</div>
  ${miniDesktop(0.33,{noWindow:true,tabs:{open:1,style:'tinted'},panel:{x:SW-34-10-PW,y:150,w:PW,h:PH}})}
  <div style="display:flex;gap:8px;align-items:center;color:#86868b;font-size:12px">${ic('play',13,'#0a84ff',2.2)}<span style="color:#0a84ff;font-weight:500">Replay open animation</span></div>
 </div>
 <div style="position:absolute;left:0;right:0;bottom:0;height:56px;border-top:.5px solid rgba(0,0,0,.1);background:rgba(250,250,252,.95);display:flex;align-items:center;padding:0 20px;gap:10px">
  <div style="width:8px;height:8px;border-radius:50%;background:#ff9f0a"></div><span style="color:#3a3a3c">3 changes not applied yet</span>
  <div style="margin-left:auto;padding:5px 14px;border-radius:7px;box-shadow:0 0 0 .5px rgba(0,0,0,.2),0 1px 1px rgba(0,0,0,.06);font-weight:500">Revert</div>
  <div style="padding:5px 14px;border-radius:7px;background:#0a84ff;color:#fff;font-weight:500">Apply to Desktop</div></div>`;
const p5 = `<div class="wall"></div>${dashWindow('appearance', `<div style="display:flex;height:100%">${appearanceForm}${appearanceRight}</div>`)}`;

(async () => {
  const out = process.argv[2];
  fs.mkdirSync(out, { recursive: true });
  const pages = [
    ['1-overlay-collapsed', p1, SW, SH], ['2-drawer-open', p2, SW, SH], ['3-drag-in-and-list', p3, SW, SH],
    ['4-dashboard-overview', p4, 1360, 860], ['5-dashboard-appearance', p5, 1360, 860],
  ];
  const browser = await chromium.launch();
  for (const [name, html, w, h] of pages) {
    const pg = await browser.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: 2 });
    fs.writeFileSync(path.join(__dirname, name + '.html'), page(html, w, h));
    await pg.goto('file://' + path.join(__dirname, name + '.html'));
    await pg.waitForTimeout(300);
    await pg.screenshot({ path: path.join(out, name + '.png') });
    await pg.close();
  }
  await browser.close();
})();
