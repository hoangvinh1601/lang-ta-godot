// Made by lang-ta-web/tools/export-world.mjs from src/game/camera.js: change it there.
(() => { const F = {};
F['game/daily.js'] = (() => { 
// Small goals for each day: three picked from the list by the date, 5 xu each and 5 more for all three.
// Kept inside the life save, so they reset on a new day and survive a reload.
const GOALS = {
  talk: ['Trò chuyện với 3 người trong làng', 3],
  fish: ['Câu hoặc bắt được 1 con cá', 1],
  harvest: ['Thu hoạch 1 lần ở vườn rau', 1],
  game: ['Chơi xong 1 ván trò chơi dân gian', 1],
  gift: ['Tặng quà cho 1 người', 1],
  stones: ['Nhặt 10 viên sỏi', 10],
};
const KINDS = Object.keys(GOALS);
const today = (d = new Date()) => `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()}`;

function pick(day) {
  let h = 0; for (const c of day) h = (h * 31 + c.charCodeAt(0)) >>> 0;
  const out = [];
  while (out.length < 3) { const k = KINDS[h % KINDS.length]; if (!out.includes(k)) out.push(k); h = (h * 1103515245 + 12345) >>> 0; }
  return out;
}

// The goals of the day, with progress; a new day starts fresh.
function dailyGoals(life, day = today()) {
  if (life.daily?.day !== day) life.daily = { day, kinds: pick(day), n: {}, paid: false };
  return life.daily.kinds.map((k) => ({ kind: k, text: GOALS[k][0], need: GOALS[k][1], have: Math.min(life.daily.n[k] || 0, GOALS[k][1]) }));
}

// Count an action. Returns the xu earned now (0 if nothing finished) and a line to say.
function progress(life, kind, by = 1, day = today()) {
  const goals = dailyGoals(life, day), g = goals.find((x) => x.kind === kind);
  if (!g || g.have >= g.need) return { xu: 0 };
  life.daily.n[kind] = (life.daily.n[kind] || 0) + by;
  if (life.daily.n[kind] < g.need) return { xu: 0 };
  let xu = 5, line = `Xong việc hôm nay: ${g.text.toLowerCase()}. +5 xu`;
  if (!life.daily.paid && dailyGoals(life, day).every((x) => x.have >= x.need)) { life.daily.paid = true; xu += 5; line += ', thêm 5 xu vì xong cả ba!'; }
  life.xu += xu;
  return { xu, line };
}

function normalizeDaily(d) {
  if (!d || typeof d.day !== 'string' || !Array.isArray(d.kinds)) return undefined;
  const n = {}; for (const k of KINDS) if (Number.isInteger(d.n?.[k])) n[k] = d.n[k];
  return { day: d.day, kinds: d.kinds.filter((k) => GOALS[k]).slice(0, 3), n, paid: !!d.paid };
}

return { GOALS, today, dailyGoals, progress, normalizeDaily }; })();
F['game/life.js'] = (() => { const { normalizeDaily } = F['game/daily.js'];

// Village life: money (xu), a bag of items, garden plots, fishing, selling at the market, gifts.
// Pure data so it is testable; the screen saves it on this device.
const ITEMS = {
  'hat-rau': { name: 'Hạt rau muống', price: 1 }, 'hat-bi': { name: 'Hạt bí đỏ', price: 2 },
  'rau-muong': { name: 'Rau muống', price: 3 }, 'bi-do': { name: 'Bí đỏ', price: 7 },
  'ca-ro': { name: 'Cá rô', price: 2 }, 'ca-tre': { name: 'Cá trê', price: 3 }, 'ca-loc': { name: 'Cá lóc', price: 5 },
  'banh-bo': { name: 'Bánh bò', price: 2 },
  soi: { name: 'Sỏi', keep: true }, 'da-quan': { name: 'Đá quan', keep: true }, // Ô ăn quan pieces, not for sale
  'trai-xoai': { name: 'Xoài chín', price: 3 }, 'bao': { name: 'Tờ báo', keep: true },
  // things for your house
  'ban-ghe': { name: 'Bộ bàn ghế gỗ', price: 8, decor: 'giua' }, 'chong-tre': { name: 'Chõng tre', price: 6, decor: 'goc-trai' },
  'ban-tho': { name: 'Bàn thờ', price: 10, decor: 'tuong-sau' }, 'tranh-dong-ho': { name: 'Tranh Đông Hồ', price: 5, decor: 'tuong-trai' },
  'binh-hoa': { name: 'Bình hoa sen', price: 3, decor: 'goc-phai' }, 'den-dau': { name: 'Đèn dầu', price: 2, decor: 'ban' },
};
const DECOR_SLOTS = { giua: 'Giữa nhà', 'goc-trai': 'Góc trái', 'goc-phai': 'Góc phải', 'tuong-sau': 'Tường sau', 'tuong-trai': 'Tường trái', ban: 'Trên bàn' };
// Where each slot is in the room, in the house's own frame: x, height above the floor, z, turn. The lamp stands on the table, or on the floor without one.
const SLOT_AT = { giua: [0.5, 0, -0.5, 0], 'goc-trai': [-2.0, 0, 0.5, Math.PI / 2], 'goc-phai': [2.4, 0, 1.4, 0], 'tuong-sau': [0.4, 0, -1.65, 0], 'tuong-trai': [-2.72, 1.7, -0.9, Math.PI / 2], ban: [0.9, 0.91, -0.5, 0] };
const placed = (decor) => Object.entries(decor).map(([slot, item]) => { const [x, y, z, turn] = SLOT_AT[slot]; return { item, x, y: slot === 'ban' && !decor.giua ? 0 : y, z, turn }; });
// To play Ô ăn quan you bring your own set: 50 small stones and 2 big ones.
const OAQ_SET = { soi: 50, 'da-quan': 2 };
const hasOaqSet = (l) => Object.entries(OAQ_SET).every(([k, n]) => (l.bag[k] || 0) >= n);
const PILE_REGROW = 30; // seconds before a pebble pile can be picked again
const CROPS = { 'hat-rau': { grows: 'rau-muong', seconds: 40 }, 'hat-bi': { grows: 'bi-do', seconds: 90 } };
const SHOP = ['hat-rau', 'hat-bi', 'banh-bo', 'ban-ghe', 'chong-tre', 'ban-tho', 'tranh-dong-ho', 'binh-hoa', 'den-dau']; // what Cô Lan sells
const FISH = [['ca-ro', 0.4], ['ca-tre', 0.25], ['ca-loc', 0.12]]; // the rest is a miss

// Places to do things. kind: plot (garden), fish (riverbank / pond edge). rot: which way you face there; post: where its sign stands.
const SPOTS = [
  ...[[-24, 18], [-21.5, 18], [-24, 20.5], [-21.5, 20.5]].map(([x, z], i) => ({ id: `plot-${i}`, kind: 'plot', x, z })),
  { id: 'fish-river', kind: 'fish', x: 36.6, z: 24, rot: Math.PI / 2 }, { id: 'fish-pond', kind: 'fish', x: 4, z: -37.8, rot: Math.PI },
  // pebble piles (5 sỏi each, grow back) and two big stones (1 đá quan each, once)
  ...[[29, -5], [35.5, -13], [36.5, 9], [36.5, -24], [18, -20], [13.5, -16]].map(([x, z], i) => ({ id: `pile-${i}`, kind: 'pile', x, z })),
  ...[[28.5, -18], [36.5, 27.5]].map(([x, z], i) => ({ id: `big-${i}`, kind: 'big', x, z })),
  // jobs and pastimes (see jobs.js)
  { id: 'plough', kind: 'plough', x: -36, z: 8.6, rot: -Math.PI / 2, post: [1.6, -1.6] }, { id: 'transplant', kind: 'transplant', x: -48, z: 15, rot: -Math.PI / 2, post: [-2.5, -1.4] },
  { id: 'buffalo', kind: 'ride', x: -31, z: 24.5 }, { id: 'paper', kind: 'paper', x: -4, z: 56 },
  { id: 'dance', kind: 'dance', x: 55, z: 10.9, rot: 0, post: [1.4, 5.1] }, { id: 'catch', kind: 'catch', x: -2.6, z: -44 },
  { id: 'rent', kind: 'rent', x: -6.2, z: 22.3 }, { id: 'build', kind: 'build', x: -31, z: -9.6 },
];
const SPOT_NAME = {
  plot: 'Vườn rau', fish: 'Câu cá', pile: 'Đống sỏi', big: 'Đá quan', plough: 'Cày ruộng', transplant: 'Cấy lúa', ride: 'Cưỡi trâu',
  paper: 'Nhận báo đi giao', dance: 'Múa trên sân khấu', catch: 'Bắt cá bằng tay', rent: 'Nhà cho thuê', build: 'Đất xây nhà',
};
const SPOT_RANGE = 1.8;

const newLife = () => ({ xu: 10, bag: { 'hat-rau': 2 }, plots: {}, friends: {}, picked: {}, home: null, route: null });

function normalizeLife(l) {
  const out = newLife();
  if (!l || typeof l !== 'object') return out;
  const d = normalizeDaily(l.daily); if (d) out.daily = d;
  if (Number.isFinite(l.xu) && l.xu >= 0) out.xu = Math.floor(l.xu);
  out.bag = {};
  for (const [k, v] of Object.entries(l.bag || {})) if (ITEMS[k] && Number.isInteger(v) && v > 0) out.bag[k] = v;
  for (const [k, v] of Object.entries(l.plots || {})) if (SPOTS.some((s) => s.id === k) && CROPS[v?.seed] && Number.isFinite(v.at)) out.plots[k] = { seed: v.seed, at: v.at };
  for (const [k, v] of Object.entries(l.friends || {})) if (Number.isInteger(v)) out.friends[k] = v;
  for (const [k, v] of Object.entries(l.picked || {})) if (Number.isFinite(v)) out.picked[k] = v;
  const h = l.home;
  if (h && (h.kind === 'rent' || h.kind === 'built') && Number.isFinite(h.at)) {
    out.home = { kind: h.kind, at: h.at, decor: {} };
    for (const [slot, item] of Object.entries(h.decor || {})) if (DECOR_SLOTS[slot] && ITEMS[item]?.decor === slot) out.home.decor[slot] = item;
  }
  if (Array.isArray(l.route?.left)) out.route = { left: l.route.left.filter((x) => typeof x === 'string').slice(0, 5), done: l.route.done | 0 };
  return out;
}

const take = (l, item, n = 1) => { if ((l.bag[item] || 0) < n) return false; l.bag[item] -= n; if (!l.bag[item]) delete l.bag[item]; return true; };
const give = (l, item, n = 1) => { l.bag[item] = (l.bag[item] || 0) + n; };

function buy(l, item) {
  if (!SHOP.includes(item) || l.xu < ITEMS[item].price) return { ok: false, reason: 'Không đủ xu' };
  l.xu -= ITEMS[item].price; give(l, item);
  return { ok: true };
}

// Is a pile or big stone there to pick? Returns seconds to wait (0 = ready, Infinity = gone for good).
function stoneWait(l, spot, now) {
  const at = l.picked[spot.id];
  if (at === undefined) return 0;
  return spot.kind === 'big' ? Infinity : Math.max(0, PILE_REGROW - (now - at));
}

function pickStones(l, spot, now) {
  const wait = stoneWait(l, spot, now);
  if (wait === Infinity) return { ok: false, reason: 'Hòn đá này nhặt rồi' };
  if (wait > 0) return { ok: false, reason: `Đống sỏi này hết rồi, ${Math.ceil(wait)} giây nữa quay lại nhé` };
  const item = spot.kind === 'big' ? 'da-quan' : 'soi', n = spot.kind === 'big' ? 1 : 5;
  give(l, item, n); l.picked[spot.id] = now;
  return { ok: true, item, n };
}

function sell(l, item) {
  if (ITEMS[item]?.keep) return { ok: false, reason: 'Món này giữ lại để chơi' };
  if (!take(l, item)) return { ok: false, reason: 'Không có món này' };
  l.xu += ITEMS[item].price;
  return { ok: true, xu: ITEMS[item].price };
}

// now = seconds (wall clock), so crops keep growing while you are away.
function plotState(l, id, now) {
  const p = l.plots[id];
  if (!p) return { stage: 'empty' };
  const left = CROPS[p.seed].seconds - (now - p.at);
  return left > 0 ? { stage: 'growing', left, seed: p.seed } : { stage: 'ripe', seed: p.seed };
}

function plant(l, id, seed, now) {
  if (plotState(l, id, now).stage !== 'empty') return { ok: false, reason: 'Ô đất đang có cây' };
  if (!CROPS[seed] || !take(l, seed)) return { ok: false, reason: 'Chưa có hạt giống, mua ở chợ nhé' };
  l.plots[id] = { seed, at: now };
  return { ok: true };
}

function harvest(l, id, now) {
  const st = plotState(l, id, now);
  if (st.stage !== 'ripe') return { ok: false, reason: st.stage === 'growing' ? `Còn ${Math.ceil(st.left)} giây nữa mới thu hoạch được` : 'Ô đất trống' };
  const crop = CROPS[st.seed].grows;
  give(l, crop, 2); delete l.plots[id];
  return { ok: true, item: crop, n: 2 };
}

function fish(l, rand = Math.random) {
  let r = rand();
  for (const [item, p] of FISH) { if (r < p) { give(l, item); return { ok: true, item }; } r -= p; }
  return { ok: false, reason: 'Cá sẩy mất rồi!' };
}

// A gift makes a villager like you more; every third gift they give you something back.
function gift(l, npcId, item) {
  if (ITEMS[item]?.keep) return { ok: false, reason: 'Món này giữ lại để chơi' };
  if (!take(l, item)) return { ok: false, reason: 'Không có món này' };
  l.friends[npcId] = (l.friends[npcId] || 0) + 1;
  const back = l.friends[npcId] % 3 === 0;
  if (back) l.xu += 5;
  return { ok: true, friend: l.friends[npcId], back };
}

const reward = (l, xu) => { l.xu += xu; };

const KEY = 'langta.life';
function loadLife(storage = globalThis.localStorage) { try { return normalizeLife(JSON.parse(storage?.getItem(KEY) || 'null')); } catch { return newLife(); } }
function saveLife(l, storage = globalThis.localStorage) { storage?.setItem(KEY, JSON.stringify(l)); }

return { ITEMS, DECOR_SLOTS, SLOT_AT, placed, OAQ_SET, hasOaqSet, CROPS, SHOP, SPOTS, SPOT_NAME, SPOT_RANGE, newLife, normalizeLife, take, give, buy, stoneWait, pickStones, sell, plotState, plant, harvest, fish, gift, reward, loadLife, saveLife }; })();
F['game/village.js'] = (() => { const { SPOTS } = F['game/life.js'];

// Village map (1975–2000 countryside): layout, villagers, their daily activities, collisions.
// Pure data + maths so it runs in tests and in every client. World units are metres; x east, z south.
const RADIUS = 86;            // how far you can walk
const LAND = 104;             // the island itself: the bamboo ring grows on the strip nobody walks, so the camera behind you never stands in it
const SPAWN = { x: 0, z: 46, face: Math.PI }; // just inside the gate, looking down the main road
const TALK_RANGE = 4;
const SPEED = 4.2; // a chibi's jog: the run clip at 2.1x keeps the feet planted
const SPRINT = 5.8; // holding Shift
const BODY = 0.7;             // radius of a person
const RIVER = { x0: 38, x1: 44, bridge: 2.2 }; // river band, bridge at z in [-bridge, bridge]

// Roads as straight segments [x1, z1, x2, z2, width].
const ROADS = [
  [0, 58, 0, -17.5, 3.5], [0, 0, 38, 0, 3], [44, 0, 82, 0, 3.5], [0, 53, -50, 48, 3], [0, 53, 20, 51, 3], [20, 51, 42, 68, 3], [-36, 0, 0, 0, 2.5],
];
const LOA = { x: -6, z: -18 };

// A house stands on its own plot, 12.4 m wide: a brick yard in front, a hibiscus hedge round the back, bananas and areca
// palms behind the house. You walk up to it from the front only; past the hedge there is always room for the camera.
const PLOT = { hw: 6.2, back: -5.1, side: 2.7, front: 7 };
const E = Math.PI / 2, S = Math.PI;
const house = ([x, z, rot, roof, more]) => ({ kind: 'house', x, z, rot, roof, r: 3.4, ...more });

// Everything that stands in the village. r = collision radius (0 = walk over it).
// Box obstacles use w/d instead of r. The renderer builds each kind; collisions read the same list.
const PROPS = [
  { kind: 'gate', x: 0, z: 58, r: 0 },
  { kind: 'dinh', x: 0, z: -26, r: 6.5 },
  { kind: 'yard', x: 0, z: -10, r: 0, size: 11 },
  { kind: 'caro-table', x: -4, z: -6.5, r: 0.9 },
  { kind: 'bench', x: 9, z: -6, r: 1.1, rot: -0.6 },
  { kind: 'banyan', x: 24, z: -14, r: 1.7 },
  { kind: 'banyan', x: -13.5, z: 59.5, r: 1.7 }, // cây đa đầu làng, beside the gate
  { kind: 'oaq-board', x: 24, z: -10.5, r: 0.8 },
  { kind: 'loa', x: LOA.x, z: LOA.z, r: 0.5 },
  { kind: 'well', x: -6.5, z: 8.5, r: 1.4 },
  { kind: 'stove', x: -7, z: 12.6, r: 0.8 },
  { kind: 'school', x: -30, z: 34, r: 5.5, rot: 0.5 },
  { kind: 'flag', x: -21, z: 41, r: 0.4 },
  { kind: 'chua', x: 22, z: -40, r: 5.8, rot: 1.07 }, // One Pillar Pagoda, stairs toward the village
  { kind: 'terrace', x: -74, z: 6, r: 8.5, rot: 0.2 }, // rice terraces on the west hill
  { kind: 'pond', x: 4, z: -44, r: 0, water: 5.5 }, // shallow: wade in up to the knees
  { kind: 'river', x: 41, z: 0, r: 0 },
  { kind: 'bridge', x: 41, z: 0, r: 0 },
  { kind: 'field', x: -44, z: -6, r: 0, w: 22, d: 52 },
  ...[[23, 17, 0], [27.5, 22, 1.6], [32, 17, 3.1], [27.5, 12, 4.7]].map(([x, z, rot]) => ({ kind: 'stall', x, z, rot, r: 1.6 })),
  // along the main road, then the lane west of the yard, the market, the north and across the river
  ...[[-11, 38, E, 'thatch'], [-11, 22.3, E, 'tile', { rent: true }], [11, 39.5, -E, 'tile'], [11, 20, -E, 'thatch'], [-20, 8.6, S, 'tile'], [-18.4, -8.4, 0, 'thatch'],
    [28, 36, S, 'tile'], [15, -57, 0, 'thatch'], [-14, -46, 0, 'tile'], [56, -25, 0, 'tile'],
    // Làng Bên to the south-west round its little square, Xóm Chài by the water
    [-61, 27, 0, 'tile'], [-65, 42, E, 'thatch'], [-42, 61.5, S, 'tile'], [22, 66, E, 'thatch']].map(house),
  ...[[-21, 48], [12.5, 56.5], [-41, 38], [35, 4], [15, 30], [-8.5, -34], [31, -24]].map(([x, z]) => ({ kind: 'haystack', x, z, r: 1.3 })),
  ...[[48, -34], [52, 27], [60, 23], [68, -28], [48, 36], [-28, -42], [-38, 27], [72, 25], [76, -22]].map(([x, z]) => ({ kind: 'fruit-tree', x, z, r: 0.9 })),
  // Đường làng nghề across the bridge: try a craft at each station
  { kind: 'sign', x: 47, z: -3.5, r: 0.4, text: 'ĐƯỜNG LÀNG NGHỀ' },
  { kind: 'kiln', x: 55, z: -9.5, r: 2.2 }, { kind: 'pots', x: 50, z: -5.5, r: 1.2 },
  { kind: 'stage', x: 55, z: 10, r: 3.2 },
  { kind: 'build-plot', x: -31, z: -14, r: 3.4 },                         // land to build your own house
  { kind: 'calligraphy', x: 66, z: -8, r: 1.6 },
  { kind: 'code-stall', x: 66, z: 8, r: 1.6 },
  { kind: 'hat-rack', x: 77, z: -8, r: 1.4 },
  { kind: 'painting-stall', x: 77, z: 8, r: 1.6 },
  { kind: 'sign', x: -44, z: 45.5, r: 0.4, text: 'LÀNG BÊN' },
  { kind: 'mieu', x: -56, z: 56, r: 2.6 },
  { kind: 'sign', x: 38, z: 60, r: 0.4, text: 'XÓM CHÀI' },
  ...[[42.6, 63, 0.1], [41, -9, -0.15], [40.8, 73, -0.4]].map(([x, z, rot]) => ({ kind: 'boat', x, z, rot, r: 2 })),
  // things to use: a swing, the pagoda's bell, bamboo beds to sit on, a bamboo fence round the vegetable garden
  { kind: 'swing', x: -14, z: -23, rot: 0.3, r: 0 },
  { kind: 'bell', x: 31, z: -33, rot: 1.07, r: 1.4 },
  ...[[-10, 56, 0.2], [20.5, -12, -0.5], [5.2, 29.6, 0]].map(([x, z, rot]) => ({ kind: 'chong', x, z, rot, r: 0 })),
  { kind: 'fence', x: -22.75, z: 19.25, w: 6.5, d: 6.5, gap: 'n', r: 0 },
];

// Buildings you can walk into: wall size (outside), door width in the front wall (+z before turning).
// Their walls collide as a row of thin posts, so the door stays open; the roof hides while you are inside.
const WALLED = { house: { w: 6.0, d: 4.4, door: 1.6 }, school: { w: 12.0, d: 5.0, door: 1.8 }, dinh: { w: 11.0, d: 7.0, door: 3.2 } };
WALLED.home = WALLED.house; // the house you build yourself: no hedge round it (settle, below)
const PORCH = { house: [-3.2, -1, 1, 3.2], home: [-3.2, -1, 1, 3.2], school: [-5.9, -2.9, 0, 2.9, 5.9] }; // the porch's posts, 1.1 m before the front wall
const POST = 0.18;   // radius of one wall post
const WALL_GAP = 0.4; // how close a body comes to a wall post (the slim chibi, not the hat brim)
const local = (p, x, z) => { const c = Math.cos(p.rot || 0), s = Math.sin(p.rot || 0), dx = x - p.x, dz = z - p.z; return { x: dx * c - dz * s, z: dx * s + dz * c }; };
const world = (p, lx, lz) => { const c = Math.cos(p.rot || 0), s = Math.sin(p.rot || 0); return { x: p.x + lx * c + lz * s, z: p.z - lx * s + lz * c }; };
// posts every 0.4 m along a wall from (ax, az) to (bx, bz) in the building's own frame
function postsAlong(p, ax, az, bx, bz, out) {
  const n = Math.max(1, Math.round(Math.hypot(bx - ax, bz - az) / 0.4));
  for (let i = 0; i <= n; i++) {
    const w = world(p, ax + (bx - ax) * i / n, az + (bz - az) * i / n);
    if (!out.some((o) => Math.hypot(o.x - w.x, o.z - w.z) < 0.05)) out.push({ kind: 'wall', x: w.x, z: w.z, r: POST, thin: true }); // corners once
  }
}
function wallPosts(p) {
  const out = [];
  if (p.kind === 'fence') { // four sides of a w x d square, with a gate gap on one side
    const hw = p.w / 2, hd = p.d / 2;
    postsAlong(p, -hw, -hd, hw, -hd, out); postsAlong(p, -hw, -hd, -hw, hd, out); postsAlong(p, hw, -hd, hw, hd, out);
    postsAlong(p, -hw, hd, -0.9, hd, out); postsAlong(p, 0.9, hd, hw, hd, out); return out;
  }
  if (p.kind === 'stage') { // up by the steps in front, and nowhere else over the edge
    postsAlong(p, -3.4, -2.4, 3.4, -2.4, out); for (const k of [-1, 1]) { postsAlong(p, k * 3.4, -2.4, k * 3.4, 2.4, out); postsAlong(p, k * 3.4, 2.4, k * 1.5, 2.4, out); }
    return out;
  }
  const W = WALLED[p.kind]; if (!W) return out;
  if (p.kind === 'house') { // the hedge: back and sides, and in to the front corners of the house
    const { hw, back, side } = PLOT;
    postsAlong(p, -hw, back, hw, back, out); for (const k of [-1, 1]) { postsAlong(p, k * hw, back, k * hw, side, out); postsAlong(p, k * hw, side, k * 3.6, side, out); }
  }
  for (const x of PORCH[p.kind] || []) { const w = world(p, x, W.d / 2 + 1.1); out.push({ kind: 'post', x: w.x, z: w.z, r: 0.1, thin: true }); }
  const hw = W.w / 2 - 0.1, hd = W.d / 2 - 0.1, door = W.door / 2 + 0.05;
  postsAlong(p, -hw, -hd, hw, -hd, out);                                  // back
  postsAlong(p, -hw, -hd, -hw, hd, out); postsAlong(p, hw, -hd, hw, hd, out); // sides
  postsAlong(p, -hw, hd, -door, hd, out); postsAlong(p, door, hd, hw, hd, out); // front, either side of the door
  return out;
}
// Everything you can stand on, once, in its own frame: [x from, to, z from, to, height]. With two more, a slope: the height
// at the far edge, and along which side it runs. You, the villagers and the ring at your feet all read it through groundY.
const FLOORS = {
  house: [[-3.5, 3.5, -3.4, 3.4, 0.35], [-1.1, 1.1, 3.4, 3.9, 0.35, 0, 'z']], dinh: [[-6, 6, -4.7, 4.7, 0.73], [-2, 2, 4.7, 5.6, 0.73, 0, 'z']], school: [[-6.5, 6.5, -3.7, 3.7, 0.5]],
  bridge: [[-4.5, 4.5, -2.2, 2.2, 0.475], [4.5, 5.6, -2.2, 2.2, 0.475, 0, 'x'], [-5.6, -4.5, -2.2, 2.2, 0, 0.475, 'x']], stage: [[-3.5, 3.5, -2.5, 2.5, 1], [-1.2, 1.2, 2.5, 3.75, 1, 0, 'z']],
  fish: [[-0.6, 0.6, -0.2, 1.4, 0.175]], plot: [[-1, 1, -1, 1, 0.24]], // piers; the soil of a garden bed
};
FLOORS.home = FLOORS.house;
const stands = [...PROPS, ...SPOTS].filter((p) => FLOORS[p.kind]);
function groundY(x, z) {
  for (const p of stands) {
    if (Math.abs(x - p.x) > 9 || Math.abs(z - p.z) > 9) continue; const q = local(p, x, z);
    for (const [x0, x1, z0, z1, y, to, along] of FLOORS[p.kind]) if (q.x >= x0 && q.x <= x1 && q.z >= z0 && q.z <= z1) return along ? y + (to - y) * (along === 'x' ? (q.x - x0) / (x1 - x0) : (q.z - z0) / (z1 - z0)) : y;
  }
  return 0;
}
// How the ground lies under a ring 1.4 m wide: its middle height and how steeply it rises along x and z, so on a flight of
// steps the ring lies on them and does not cut into them
function groundLie(x, z) {
  const R = 0.7, [e, w, s, n] = [groundY(x + R, z), groundY(x - R, z), groundY(x, z + R), groundY(x, z - R)], dx = (e - w) / (2 * R), dz = (s - n) / (2 * R);
  return { y: Math.max(groundY(x, z), (e + w) / 2, (s + n) / 2) + 0.2 * Math.hypot(dx, dz), dx, dz };
}
// the walled building the point is inside, if any (a little inside the walls)
function insideOf(x, z) {
  return PROPS.find((p) => { const W = WALLED[p.kind]; if (!W) return false; const q = local(p, x, z); return Math.abs(q.x) < W.w / 2 - 0.25 && Math.abs(q.z) < W.d / 2 - 0.25; }) || null;
}

// Villagers. activity: busy seconds, free seconds; they only chat when free. game: opens that game's modes.
const NPCS = [
  { id: 'ti-lem', name: 'Tí Lém', look: { outfit: 'ba-lo', shirt: 0x3fae4f, hat: 'none', hairStyle: 'dinh', mouth: 'ha' }, move: { type: 'still', x: -4, z: -8.5 }, game: 'caro',
    lines: ['Ê, làm ván caro không? Chơi bàn giấy hay ra sân đối kháng đều được!'] },
  { id: 'ba-nam', name: 'Bà Năm', look: { body: 'nu', outfit: 'ba-ba', shirt: 0x8e5aa8, hair: 0xdddddd, old: true, hairStyle: 'bui', hat: 'khan', scarf: 0x5b3a6e }, move: { type: 'still', x: 24, z: -9 }, game: 'o-an-quan',
    lines: ['Ngồi xuống gốc đa chơi ô ăn quan với bà nghen cháu!'] },
  { id: 'be-sen', name: 'Bé Sen', look: { outfit: 'ao-dai', shirt: 0xff8fb1, hat: 'none', body: 'nu', hairStyle: 'bim', mouth: 'ha' }, move: { type: 'still', x: 7.6, z: 52 }, jump: true, game: 'nhay-day',
    activity: { name: 'nhảy dây', busy: 14, free: 9 }, wait: 'Đợi tụi em nhảy xong lượt này đã nha!',
    lines: ['Nhảy dây với tụi em hông? Tới số mười là thắng!'] },
  { id: 'ong-tu', name: 'Ông Tư', look: { outfit: 'ba-ba', shirt: 0xf2f2f2, pants: 0x3a3a3a, hat: 'none', hair: 0xcccccc, beard: 0xeeeeee, old: true, brows: 'rau', hairStyle: 'ngan' }, move: { type: 'still', x: 9, z: -7.3 }, paper: true,
    activity: { name: 'đọc báo', busy: 12, free: 10, offset: 5 }, wait: 'Ông đọc hết trang này đã nghen.', game: 'co-ganh',
    lines: ['Đọc báo xong rồi, làm ván cờ gánh với ông không?'] },
  { id: 'ba-ba', name: 'Bà Ba', look: { body: 'nu', outfit: 'ba-ba', shirt: 0x4f8f5a, hat: 'khan', hairStyle: 'bui', scarf: 0x3f3a40 }, move: { type: 'still', x: -7, z: 14, face: Math.PI }, cooking: true,
    activity: { name: 'nấu cơm', busy: 16, free: 10, offset: 3 }, wait: 'Nồi cơm sắp chín rồi, đợi bà chút xíu.',
    lines: ['Cơm chín rồi nè, ở lại ăn với bà không con?'] },
  { id: 'ong-bay', name: 'Ông Bảy', look: { outfit: 'ba-ba', shirt: 0x6d5a3d, pants: 0x2b2b2b, hat: 'la', beard: 0x9a9a9a, old: true, hair: 0x6e6a66 }, move: { type: 'line', ax: -50, az: -24, bx: -50, bz: 11, speed: 1 }, buffalo: true,
    activity: { name: 'cày ruộng', busy: 30, free: 12 }, wait: 'Cày xong luống này đã con.',
    lines: ['Trâu ơi ta bảo trâu này, trâu ra ngoài ruộng trâu cày với ta.', 'Mùa này lúa trổ đều lắm con.'] },
  { id: 'cu-teo', name: 'Cu Tèo', look: { outfit: 'ba-lo', shirt: 0xffd54a, hat: 'none', mouth: 'ha' }, move: { type: 'still', x: -26, z: -36 }, kite: true, game: 'nem-con',
    lines: ['Diều em bay cao chưa nè! Gió chiều nay mát rượi.'] },
  { id: 'be-na', name: 'Bé Na', look: { body: 'nu', outfit: 'ba-ba', shirt: 0x4cc3e8, hat: 'la', hairStyle: 'bim' }, move: { type: 'still', x: 35.8, z: 14, face: Math.PI / 2 }, fishing: true,
    activity: { name: 'câu cá', busy: 15, free: 8, offset: 7 }, wait: 'Suỵt, cá sắp cắn câu rồi, đợi chút.',
    lines: ['Câu được con cá rô to chưa nè!'] },
  { id: 'co-hai', name: 'Cô Hai', look: { body: 'nu', outfit: 'ba-ba', shirt: 0xf2f2f2, pants: 0x222222, hat: 'la', hairStyle: 'bui' }, move: { type: 'line', ax: 1.6, az: 44, bx: 1.6, bz: 8, speed: 1.2 }, carryPole: true,
    activity: { name: 'gánh hàng', busy: 25, free: 8 }, wait: 'Cô đang gánh nặng, đợi cô để gánh xuống đã.',
    lines: ['Ai mua bánh bò, bánh da lợn hông? Ngọt lắm nè!'] },
  { id: 'chu-tu', name: 'Chú Tư', look: { outfit: 'ba-ba', shirt: 0x2f6f9e, hat: 'coi' }, move: { type: 'line', ax: 4, az: 0, bx: 36, bz: 0, speed: 4 }, bicycle: true,
    activity: { name: 'giao báo', busy: 40, free: 8 }, wait: 'Chú đang giao báo, chạy xong vòng này nha!',
    lines: ['Báo đây báo đây! Kính coong!'] },
  { id: 'tun', name: 'Tũn', look: { outfit: 'ba-lo', shirt: 0xeb4b3d, hat: 'none', scale: 0.85, hairStyle: 'dinh', mouth: 'ha', brows: 'rau' }, move: { type: 'loop', cx: 8, cz: 5.6, r: 2.6, speed: 2.6 }, dogChase: true, game: 'keo-co',
    lines: ['Đuổi bắt nè! Chạy lẹ lên!'] },
  // craft villages
  { id: 'bac-gom', name: 'Bác Gốm', look: { outfit: 'ba-ba', shirt: 0xb5652e, hat: 'khan', beard: 0x5a4030, scarf: 0x7a4a2a, brows: 'rau' }, move: { type: 'still', x: 52, z: -10, face: Math.PI / 2 }, craft: 'pottery',
    activity: { name: 'nặn gốm', busy: 14, free: 10 }, wait: 'Bàn xoay đang chạy, đợi bác nặn xong cái bình đã.',
    lines: ['Đất sét sông Hồng dẻo lắm. Lại đây bác chỉ cách nặn bình nè!'] },
  { id: 'lien-anh', name: 'Liền anh', look: { body: 'nam', outfit: 'ao-dai', shirt: 0x2b2b3a, hat: 'khan', scarf: 0x1f1d26, pants: 0xf5f0e4 }, move: { type: 'still', x: 53.7, z: 9.6 }, singing: true,
    activity: { name: 'hát quan họ', busy: 16, free: 9, offset: 4 }, wait: 'Đang hát dở câu, nghe hết bài rồi mình nói chuyện nha.',
    lines: ['Quan họ là hát đối đáp: liền anh hát một câu, liền chị đáp một câu.'] },
  { id: 'lien-chi', name: 'Liền chị', look: { outfit: 'tu-than', hat: 'quai-thao', hairStyle: 'dai', eyes: 'dai', shirt: 0x9a4a2f }, move: { type: 'still', x: 56.3, z: 9.6 }, singing: true,
    activity: { name: 'hát quan họ', busy: 16, free: 9, offset: 4 }, wait: 'Chị đang đáp câu hát, đợi chị chút nghen.',
    lines: ['Người ơi người ở đừng về… à, câu này để lần sau chị dạy em hát nha!'] },
  { id: 'ong-do', name: 'Ông Đồ', look: { body: 'nam', outfit: 'ao-dai', shirt: 0x6d4c8a, hat: 'khan', hair: 0xdddddd, beard: 0xf2f2f2, old: true, scarf: 0x1f1d26 }, move: { type: 'still', x: 66, z: -5.5 }, craft: 'calligraphy',
    activity: { name: 'viết thư pháp', busy: 12, free: 10, offset: 2 }, wait: 'Nét chữ phải liền một hơi, đợi ông viết xong chữ này.',
    lines: ['Cháu muốn xin chữ gì? Chữ Phúc, chữ Lộc hay chữ Nhẫn?'] },
  { id: 'anh-code', name: 'Anh Tèo Code', look: { outfit: 'ba-lo', shirt: 0x2f80ed, hat: 'none', hairStyle: 'ngan', eyes: 'dai' }, move: { type: 'still', x: 66, z: 5.5 }, craft: 'code',
    activity: { name: 'gõ code', busy: 10, free: 10, offset: 6 }, wait: 'Đang chạy test, xanh hết rồi anh nói chuyện!',
    lines: ['Làng code truyền thống: viết bằng bút lông, chạy bằng cơm nắm, lỗi thì sửa bằng nước chè!', 'Ha ha, code nào cũng phải có test nha em.'] },
  { id: 'co-non', name: 'Cô Nón', look: { body: 'nu', outfit: 'ba-ba', shirt: 0xf3d27a, hat: 'la', hairStyle: 'bui' }, move: { type: 'still', x: 77, z: -5.5 }, craft: 'hat',
    activity: { name: 'chằm nón', busy: 12, free: 10, offset: 3 }, wait: 'Cô đang khâu vành nón, đợi cô xíu.',
    lines: ['Một chiếc nón lá phải qua mười mấy công đoạn đó con.'] },
  { id: 'chu-tranh', name: 'Chú Tranh', look: { outfit: 'ba-ba', shirt: 0xe8432f, hat: 'none', brows: 'rau' }, move: { type: 'still', x: 77, z: 5.5 }, craft: 'painting',
    activity: { name: 'in tranh', busy: 12, free: 10, offset: 8 }, wait: 'Đợi chú ép xong tờ tranh này đã.',
    lines: ['Tranh dân gian in bằng ván gỗ, màu từ lá, từ sỏi, từ vỏ sò đó.'] },
  { id: 'bac-chai', name: 'Bác Chài', look: { outfit: 'ba-ba', shirt: 0x4f6f8f, hat: 'la', beard: 0x6b6b6b, old: true }, move: { type: 'still', x: 46.5, z: 70 },
    activity: { name: 'vá lưới', busy: 14, free: 10 }, wait: 'Bác vá xong mắt lưới này đã nha.',
    lines: ['Sáng mai bác ra khơi, con muốn theo bác đi đánh cá hông?'] },
  { id: 'ba-sau', name: 'Bà Sáu', look: { body: 'nu', outfit: 'ba-ba', shirt: 0x8a5a2b, hat: 'khan', hair: 0xdddddd, old: true, hairStyle: 'bui', scarf: 0x6b4a2a }, move: { type: 'still', x: -53, z: 45 },
    lines: ['Làng Bên chào cháu! Miếu làng này có từ hồi bà còn nhỏ xíu.'] },
  { id: 'co-lan', name: 'Cô Lan', look: { outfit: 'ao-dai', shirt: 0xffffff, hat: 'la', hairStyle: 'dai' }, move: { type: 'still', x: 27.5, z: 17 }, shop: true,
    lines: ['Chợ quê có đủ thứ nè! Bán cá, bán rau, mua hạt giống thì lại đây.'] },
];

const ANNOUNCEMENTS = [
  'A lô a lô! Chiều nay bà con ra sân đình xem đấu caro nghen!',
  'Loa xã thông báo: tối nay có chiếu phim ngoài sân kho.',
  'Bà con nhớ tưới rau, phơi lúa cho kịp nắng nghen!',
  'Chợ phiên sáng mai có kẹo kéo, bánh ít, bà con nhớ ghé!',
];

// Busy/free cycle. Returns { busy, left } where left is seconds until free.
function activity(npc, t) {
  const a = npc.activity;
  if (!a) return { busy: false, left: 0 };
  const c = (t + (a.offset || 0)) % (a.busy + a.free);
  return c < a.busy ? { busy: true, left: a.busy - c } : { busy: false, left: 0 };
}

// Moving villagers only move while busy; on their break they stop where they are.
function workTime(npc, t) {
  const a = npc.activity;
  if (!a) return t;
  const cyc = a.busy + a.free, k = t + (a.offset || 0), n = Math.floor(k / cyc);
  return n * a.busy + Math.min(k - n * cyc, a.busy);
}

function npcPos(npc, t) {
  const m = npc.move;
  if (m.type === 'still') return { x: m.x, z: m.z, face: m.face || 0 };
  const w = workTime(npc, t);
  if (m.type === 'loop') {
    const a = (w * m.speed) / m.r;
    return { x: m.cx + Math.cos(a) * m.r, z: m.cz + Math.sin(a) * m.r, face: Math.atan2(-Math.sin(a), Math.cos(a)) };
  }
  const len = Math.hypot(m.bx - m.ax, m.bz - m.az), d = (w * m.speed) % (2 * len), k = d < len ? d / len : 2 - d / len;
  const dir = d < len ? 1 : -1;
  return { x: m.ax + (m.bx - m.ax) * k, z: m.az + (m.bz - m.az) * k, face: Math.atan2((m.bx - m.ax) * dir, (m.bz - m.az) * dir) };
}

const isMoving = (npc, t) => npc.move.type !== 'still' && (!npc.activity || activity(npc, t).busy);

const HAT = 1.0;
const ROPE = 2.6; // radius of the turning rope around the jumper
function pushOut(p, x, z, min) {
  const dx = p.x - x, dz = p.z - z, d = Math.hypot(dx, dz);
  if (d >= min) return false;
  const k = d > 1e-6 ? min / d : 1;
  p.x = x + (d > 1e-6 ? dx * k : min); p.z = z + (d > 1e-6 ? dz * k : 0);
  return true;
}

// Move the player one step: walls, props, people, river, the island's edge, and the jump rope.
// p: { x, z, face, kx?, kz? } (kx/kz = knock-back velocity). Returns the new p and an event, if any.
// Trees, bamboo, bushes and rocks scattered off roads and buildings. Data here so the
// renderer draws exactly what the player collides with.
const distSeg = (px, pz, x1, z1, x2, z2) => {
  const dx = x2 - x1, dz = z2 - z1, k = Math.max(0, Math.min(1, ((px - x1) * dx + (pz - z1) * dz) / (dx * dx + dz * dz)));
  return Math.hypot(px - x1 - dx * k, pz - z1 - dz * k);
};
const inPlot = (x, z, m) => PROPS.some((p) => { if (p.kind !== 'house') return false; const q = local(p, x, z); return Math.abs(q.x) < PLOT.hw + m && q.z > PLOT.back - m && q.z < PLOT.front + m; });
const isFree = (x, z) => !PROPS.some((p) => p.kind !== 'house' && (p.r || p.water) && Math.hypot(p.x - x, p.z - z) < (p.r || p.water) + 3) && !inPlot(x, z, 2.6)
  && !SPOTS.some((p) => Math.hypot(p.x - x, p.z + (p.post ? p.post[1] : 0) - z) < 4)
  && !ROADS.some(([x1, z1, x2, z2, w]) => distSeg(x, z, x1, z1, x2, z2) < w / 2 + 1.8)
  && !PROPS.some((p) => p.size && Math.hypot(p.x - x, p.z - z) < p.size + 1)
  && !(x > RIVER.x0 - 2 && x < RIVER.x1 + 2)
  && !(x < -31 && x > -60 && z > -33 && z < 21) // the rice field and its canal
  && !(x < -18 && x > -27 && z > 14 && z < 24); // the vegetable garden
const NATURE_R = { dua: 0.4, tron: 0.45, bui: 0.75, mon: 0, da: 0.75, tre: 0.45 }; // trunk / base radius at scale 1
// near a villager's daily walk (nothing may grow there)
const onPath = (x, z) => NPCS.some(({ move: m }) => m.type === 'line' ? distSeg(x, z, m.ax, m.az, m.bx, m.bz) < 2.5
  : m.type === 'loop' ? Math.abs(Math.hypot(x - m.cx, z - m.cz) - m.r) < 2.5 : Math.hypot(x - m.x, z - m.z) < 2.5);
const awayFrom = (x, z, d) => ROADS.every(([a, b, c, e, w]) => distSeg(x, z, a, b, c, e) > d + w / 2) && !inPlot(x, z, 3.5);
const NATURE = (() => {
  const out = []; let seed = 7; const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
  const put = (kind, x, z, scale) => out.push({ kind, x, z, rot: rnd() * 6.28, scale, r: NATURE_R[kind] * scale });
  for (let i = 0; i < 420; i++) {
    const a = rnd() * Math.PI * 2, r = 8 + Math.sqrt(rnd()) * (RADIUS - 10), x = Math.cos(a) * r, z = Math.sin(a) * r, k = rnd();
    // Palms carry their leaves above the camera, so they may stand near a road; round trees keep well away from roads and yards.
    const kind = k < 0.16 ? 'dua' : k < 0.34 ? 'tron' : k < 0.66 ? 'bui' : k < 0.88 ? 'mon' : 'da';
    if (!isFree(x, z) || onPath(x, z) || (kind === 'tron' && !awayFrom(x, z, 7)) || out.some((n) => Math.hypot(n.x - x, n.z - z) < (kind === 'dua' || kind === 'tron' ? (n.kind === 'dua' || n.kind === 'tron' ? 8 : 3) : 3.2))) continue;
    put(kind, x, z, 0.85 + rnd() * 0.35);
  }
  // lũy tre: the bamboo hedge ringing the island beyond where you can walk, open where the road and the river leave
  for (const [rr, step, off] of [[RADIUS + 9.5, 4, 0], [RADIUS + 13.5, 6, 0.5]]) {
    const n = Math.floor((2 * Math.PI * rr) / step);
    for (let i = 0; i < n; i++) {
      const a = ((i + off) / n) * Math.PI * 2 + (rnd() - 0.5) * 0.012, x = Math.cos(a) * rr, z = Math.sin(a) * rr;
      if (x > RIVER.x0 - 3 && x < RIVER.x1 + 3) continue;
      put('tre', x, z, 0.85 + rnd() * 0.35);
    }
  }
  return out;
})();
// Everything solid: props with a radius, the two gate pillars, and nature.
const gate = PROPS.find((p) => p.kind === 'gate');
const COLLIDERS = [
  ...PROPS.filter((o) => o.r && !wallPosts(o).length),
  ...PROPS.flatMap(wallPosts),
  ...(gate ? [-2.6, 2.6].map((dx) => ({ x: gate.x + dx, z: gate.z, r: 0.55 })) : []),
  ...NATURE.filter((n) => n.r && n.kind !== 'tre'),
];

// Only what stands close by is looked at: solid things sorted into 6 m squares, each square also holding its neighbours' edges.
const GRID = 6, grid = new Map();
const mind = (o) => { for (let i = Math.floor((o.x - o.r - 2) / GRID); i <= Math.floor((o.x + o.r + 2) / GRID); i++) for (let j = Math.floor((o.z - o.r - 2) / GRID); j <= Math.floor((o.z + o.r + 2) / GRID); j++) { const k = i * 1000 + j; (grid.get(k) || grid.set(k, []).get(k)).push(o); } };
COLLIDERS.forEach(mind);
const solidNear = (x, z) => grid.get(Math.floor(x / GRID) * 1000 + Math.floor(z / GRID)) || [];
const behindHedge = (x, z) => PROPS.some((p) => { if (p.kind !== 'house') return false; const q = local(p, x, z); return Math.abs(q.x) < PLOT.hw && q.z > PLOT.back && q.z < PLOT.side && !(Math.abs(q.x) < 2.6 && q.z > -1.8); }); // shut in by the hedge: nobody can stand there
// Your own house stands: the bare plot becomes a building like the others, with walls, a floor and a door to go in at.
function settle(P) {
  if (P.kind === 'home') return; for (const l of grid.values()) if (l.includes(P)) l.splice(l.indexOf(P), 1); COLLIDERS.splice(COLLIDERS.indexOf(P), 1);
  P.kind = 'home'; stands.push(P); for (const o of wallPosts(P)) { COLLIDERS.push(o); mind(o); }
}
const WATERS = PROPS.filter((o) => o.water);

// How fast you can go now, m/s: swimming and wading are slow, the buffalo is quick.
const topSpeed = (p) => (p.sprint ? SPRINT : SPEED) * (p.swim || p.wade ? 0.55 : p.ride ? 1.5 : 1);

function stepPlayer(p, mx, mz, dt, t = 0) {
  const q = { ...p };
  let event = null;
  const len = Math.hypot(mx, mz);
  if (len > 1) { mx /= len; mz /= len; }
  if (len > 0.05) q.face = Math.atan2(mx, mz);
  const speed = topSpeed(p);
  q.x += (mx * speed + (q.kx || 0)) * dt; q.z += (mz * speed + (q.kz || 0)) * dt;
  q.kx = (q.kx || 0) * Math.max(0, 1 - dt * 5); q.kz = (q.kz || 0) * Math.max(0, 1 - dt * 5);
  const d0 = Math.hypot(q.x, q.z);
  if (d0 > RADIUS) { q.x *= RADIUS / d0; q.z *= RADIUS / d0; } // the shore first, so the bamboo ring can still push you off it
  for (const o of solidNear(q.x, q.z)) pushOut(q, o.x, o.z, o.r + (o.thin ? WALL_GAP : HAT)); // hat brim is ~1 wide, keep it clear of trunks; walls with doors only push the body
  for (const n of NPCS) {
    const s = npcPos(n, t);
    if (n.jump && activity(n, t).busy && Math.hypot(q.x - s.x, q.z - s.z) < ROPE) {
      const dx = q.x - s.x, dz = q.z - s.z, d = Math.hypot(dx, dz) || 1;
      pushOut(q, s.x, s.z, ROPE);
      q.kx = (dx / d) * 9; q.kz = (dz / d) * 9;
      event = { type: 'rope', npc: n.id };
      continue;
    }
    pushOut(q, s.x, s.z, BODY * 2);
  }
  // river: walk over the bridge, or swim across anywhere else (a buffalo will not go in)
  q.swim = q.x > RIVER.x0 && q.x < RIVER.x1 && Math.abs(q.z) > RIVER.bridge;
  q.wade = WATERS.some((o) => Math.hypot(q.x - o.x, q.z - o.z) < o.water - 0.6);
  if (q.swim && q.ride) { q.x = p.x; q.z = p.z; q.swim = false; }
  const d = Math.hypot(q.x, q.z);
  if (d > RADIUS) { q.x *= RADIUS / d; q.z *= RADIUS / d; }
  return { p: q, event };
}

// One frame of walking, however long the frame took: the pace eases in and out (vx, vz), and a slow frame is walked in
// short steps, so a slow machine covers the same ground as a quick one and never skips through a wall.
function walk(p, mx, mz, dt, t = 0) {
  const n = Math.max(1, Math.ceil(dt / 0.05)), h = dt / n, k = 1 - Math.exp(-h * (Math.hypot(mx, mz) > 0.05 ? 14 : 18)); // quick to start, quicker to stop
  let event = null;
  for (let i = 0; i < n; i++) {
    const vx = (p.vx || 0) + (mx - (p.vx || 0)) * k, vz = (p.vz || 0) + (mz - (p.vz || 0)) * k, r = stepPlayer(p, vx, vz, h, t);
    p = { ...r.p, vx, vz }; event ||= r.event;
  }
  return { p, event };
}

function nearestNpc(p, t) {
  let best = null, bd = TALK_RANGE;
  for (const n of NPCS) {
    const q = npcPos(n, t), d = Math.hypot(q.x - p.x, q.z - p.z);
    if (d < bd) { bd = d; best = n; }
  }
  return best;
}
// Which side of its front yard a house has its vegetable bed on; the other side has a flowering bush, or its FOR RENT sign.
const bedSide = (P) => (PROPS.filter((q) => q.kind === 'house').indexOf(P) % 2 ? 1 : -1);

return { RADIUS, LAND, SPAWN, TALK_RANGE, SPEED, SPRINT, BODY, RIVER, ROADS, LOA, PLOT, PROPS, WALLED, PORCH, POST, WALL_GAP, wallPosts, FLOORS, groundY, groundLie, insideOf, NPCS, ANNOUNCEMENTS, activity, npcPos, isMoving, distSeg, isFree, NATURE, COLLIDERS, solidNear, behindHedge, settle, topSpeed, stepPlayer, walk, nearestNpc, bedSide }; })();
F['game/camera.js'] = (() => { const { PROPS, NATURE, WALLED, bedSide } = F['game/village.js'];const { SPOTS } = F['game/life.js'];
// The third-person camera. It stands behind you, and when a roof, a wall, a tree or a sign comes near its view it goes
// and finds another angle by itself: a little to the side, higher, or closer. Nothing around you ever turns see-through.
// How it stays calm: it looks half a second ahead of your steps, moves on soft springs, stays with an angle that works,
// and gives way at once when you turn the view by hand. Your walking direction is not its business (ui/input.js).
// Pure numbers, tested without a screen; the Godot build reads SOLIDS from village.json and does the same sums.



const VIEW = { d: 8.4, tilt: 0.6, eye: 1.3, fov: 50, near: 0.45 }; // metres back, looking down 34°, height of the look-at point, lens, how close to a solid
const ROOM = { d: 7, tilt: 0.68 };                                 // in a room (game/door.js): from above, over the walls on your side

// ---- what the camera must mind: convex shapes given by planes [nx, ny, nz, c] (inside: n·p <= c) and upright cylinders
const local = (P, ox, oz) => { const c = Math.cos(P.rot || 0), s = Math.sin(P.rot || 0); return [P.x + ox * c + oz * s, P.z - ox * s + oz * c, c, s]; };
function planes(P, list) { // planes given in the prop's own frame (x along its front, z out of its door)
  const c = Math.cos(P.rot || 0), s = Math.sin(P.rot || 0);
  return list.map(([x, y, z, d]) => { const n = Math.hypot(x, y, z), nx = (x * c + z * s) / n, nz = (-x * s + z * c) / n; return [nx, y / n, nz, d / n + nx * P.x + nz * P.z]; });
}
const box = (P, hx, hz, y0, y1, ox = 0, oz = 0) => planes(P, [[1, 0, 0, hx + ox], [-1, 0, 0, hx - ox], [0, 0, 1, hz + oz], [0, 0, -1, hz - oz], [0, 1, 0, y1], [0, -1, 0, -y0]]);
// a gable roof: two sloping slabs, the ridge along x at height h, the edges at z = front / -back, height e, and what the
// walls (wx, wz: half their size) close in below them. Under the eaves there is air, so the camera may stand there.
const roof = (P, hx, wy, h, e, front, back, wx, wz) => { const f = (h - e), slab = (k, len) => planes(P, [[1, 0, 0, hx], [-1, 0, 0, hx], [0, 0, k, len], [0, 0, -k, 0], [0, len, k * f, len * h], [0, -len, -k * f, -len * (h - 0.3)]]);
  return [slab(1, front), slab(-1, back), ...(wx ? [planes(P, [[1, 0, 0, wx], [-1, 0, 0, wx], [0, 0, 1, wz], [0, 0, -1, wz], [0, -1, 0, -wy], [0, front, f, front * h], [0, back, -f, back * h]])] : [])]; };
const BUILT = { // the kit's own measures (lang-ta-godot/tools/village_kit.py)
  house: (P) => [box(P, 3.0, 2.2, 0, 2.95), ...roof(P, 4.1, 2.9, 5.05, 2.95, 3.75, 3.3, 3, 2.2)],
  dinh: (P) => [box(P, 5.5, 3.5, 0, 3.93), ...roof(P, 7.2, 3.9, 6.7, 4.5, 5.1, 5.1, 5.5, 3.5)],
  school: (P) => [box(P, 6, 2.5, 0, 3.5), ...roof(P, 7.3, 3.4, 5.5, 3.6, 3.8, 3.8, 6, 2.5)],
  gate: (P) => [box(P, 0.7, 0.7, 0, 4.5, -2.6), box(P, 0.7, 0.7, 0, 4.5, 2.6), box(P, 3.8, 1.2, 4.3, 6.1)],
  mieu: (P) => [box(P, 1.1, 1.0, 0, 2.4), ...roof(P, 1.6, 2.4, 3.6, 2.6, 1.5, 1.5, 1.1, 1)],
  stage: (P) => [box(P, 3.3, 0.1, 1, 4.2, 0, -2.45), ...roof(P, 4.1, 4.2, 6.3, 4.6, 3.1, 3.1)],
  bell: (P) => [box(P, 0.5, 0.5, 1.9, 3.2), ...roof(P, 1.5, 3.2, 4.4, 3.45, 1.5, 1.5)],
  chua: (P) => [box(P, 0.8, 0.8, 0, 3), box(P, 2.4, 2.4, 2.9, 5.3), box(P, 0.95, 1.75, 0, 2.4, 0, 4.15), planes(P, [[0, -1, 0, -5.1], ...[[1, 0], [-1, 0], [0, 1], [0, -1]].map(([x, z]) => [2 * x, 2.9, 2 * z, 2.9 * 7.3])])],
  stall: (P) => [box(P, 1.7, 1.25, 1.9, 2.35)],
  flag: (P) => [box(P, 0.7, 0.1, 4.9, 5.9, 0.72)],
};
BUILT.home = BUILT.house;
for (const k of ['calligraphy', 'code-stall', 'hat-rack', 'painting-stall']) BUILT[k] = BUILT.stall;
// Upright things: [radius, from, to] of trunk and crown, as the models have them. What is lower than 1.2 m never matters.
const UPRIGHT = {
  dua: (s) => [[0.3, 0, 6 * s], [2.3 * s, 6.1 * s, 8.6 * s]], tron: (s) => [[0.35, 0, 2.5 * s], [2 * s, 2.5 * s, 5.8 * s]], tre: (s) => [[0.8 * s, 0, 3 * s], [2 * s, 3 * s, 8 * s]],
  banyan: () => [[1.5, 0, 6.2], [5.2, 6.2, 11.3]], 'fruit-tree': () => [[0.35, 0, 3.5], [2.05, 3.5, 6.7]], chuoi: (s) => [[1.5 * s, 0.4 * s, 3.3 * s]], cau: (s) => [[0.16, 0, 4.1 * s], [1.3 * s, 4.4 * s, 5.9 * s]],
  haystack: () => [[1.3, 0, 2.8]], kiln: () => [[1.9, 0, 3]], terrace: () => [[8, 0, 4.6]], well: () => [[1.2, 0, 2.6]], loa: () => [[0.15, 0, 6]],
};
const upright = (kind, x, z, s = 1) => UPRIGHT[kind](s).map(([r, y0, y1]) => ({ x, z, r, y0, y1 }));
const board = (P, half, y, ox = 0, oz = 0) => { const [x, z] = local(P, ox, oz); return { x, z, r: half, small: true, h: box(P, half, 0.12, y - 0.55, y + 0.55, ox, oz) }; }; // a board on a post
// What grows on a house's plot, in its own frame: [kind, x, z, size]. The renderer plants the same list.
const YARD = [['chuoi', -4.9, -3.6, 0.95], ['chuoi', 5.0, -1.2, 0.8], ['cau', -4.9, 0.4, 1], ['cau', 3.9, -4.1, 1.06]];
const signAt = (s) => { const [a, b] = s.post || [1.4, 0]; return [s.x + a, s.z + b]; };
const JOBS = ['plough', 'transplant', 'ride', 'paper', 'dance', 'catch']; // places with a signpost

const built = (P, id) => (BUILT[P.kind]?.(P) || []).map((h) => ({ x: P.x, z: P.z, r: ['dinh', 'school', 'chua'].includes(P.kind) ? 9 : 5.6, id, h }));
const SOLIDS = [ // id: its place in PROPS, for buildings
  ...PROPS.flatMap(built),
  ...PROPS.flatMap((P) => (P.kind === 'sign' ? [board(P, 1.7, 2.4)] : P.kind === 'build-plot' ? [board(P, 1.9, 2.2, 0, 4.2)] : P.rent ? [board(P, 1.3, 1.5, -bedSide(P) * 4.8, 7.3)] : [])),
  ...SPOTS.filter((s) => JOBS.includes(s.kind)).map((s) => { const [x, z] = signAt(s); return board({ x, z }, 1.4, 2.1); }),
  ...PROPS.filter((P) => UPRIGHT[P.kind]).flatMap((P) => upright(P.kind, P.x, P.z)),
  ...PROPS.filter((P) => P.kind === 'house').flatMap((P) => YARD.flatMap(([kind, x, z, s]) => upright(kind, ...local(P, x, z).slice(0, 2), s))),
  ...NATURE.filter((n) => UPRIGHT[n.kind]).flatMap((n) => upright(n.kind, n.x, n.z, n.scale)),
];
// Thin things (porch posts, areca trunks, poles): you stay visible past them, so they are only a small reason to look elsewhere.
const POSTS = { house: [[-3.2, -1, 1, 3.2], 3.3], home: [[-3.2, -1, 1, 3.2], 3.3], dinh: [[-5.8, -3.48, -1.16, 1.16, 3.48, 5.8], 4.4], school: [[-5.9, -2.9, 0, 2.9, 5.9], 3.6] };
const posts = (P, id) => { const [xs, z] = POSTS[P.kind] || [[]]; return xs.map((x) => ({ x: local(P, x, z)[0], z: local(P, x, z)[1], r: 0.14, y0: 0, y1: 3.2, id })); }, known = (S) => { S.id ??= -1; S.thin = !S.h && S.r < 0.2; };
SOLIDS.push(...PROPS.flatMap(posts)); SOLIDS.forEach(known);
// Your own house stands (village.js settle): the camera minds it like the others, and the board on the bare plot is gone.
function raise(P) { const id = PROPS.indexOf(P), mine = [...built(P, id), ...posts(P, id)]; mine.forEach(known); for (let i = SOLIDS.length; i--;) if (SOLIDS[i].small && Math.hypot(SOLIDS[i].x - P.x, SOLIDS[i].z - P.z) < 5) SOLIDS.splice(i, 1); SOLIDS.push(...mine); }

// Where the ray from o (unit direction d) enters the solid, Infinity when it misses. The solid is grown by m, but never past o.
function hit(S, o, d, m) {
  let t0 = 0, t1 = Infinity;
  if (S.h) {
    for (const [nx, ny, nz, c] of S.h) {
      let s = nx * o.x + ny * o.y + nz * o.z - c; s -= Math.min(m, Math.max(0, s - 0.01));
      const v = nx * d.x + ny * d.y + nz * d.z;
      if (Math.abs(v) < 1e-9) { if (s > 0) return Infinity; continue; }
      const t = -s / v; if (v < 0) t0 = Math.max(t0, t); else t1 = Math.min(t1, t);
      if (t0 > t1) return Infinity;
    }
    return t0;
  }
  const x = o.x - S.x, z = o.z - S.z, far = Math.hypot(x, z), r = S.r + Math.min(m, Math.max(0, far - S.r - 0.01));
  const a = d.x * d.x + d.z * d.z, b = x * d.x + z * d.z, q = b * b - a * (x * x + z * z - r * r);
  if (a > 1e-9) { if (q < 0) return Infinity; const k = Math.sqrt(q); t0 = Math.max(t0, (-b - k) / a); t1 = Math.min(t1, (-b + k) / a); } else if (far > r) return Infinity;
  for (let [s, v] of [[o.y - S.y1, d.y], [S.y0 - o.y, -d.y]]) {
    s -= Math.min(m, Math.max(0, s - 0.01));
    if (Math.abs(v) < 1e-9) { if (s > 0) return Infinity; continue; }
    const t = -s / v; if (v < 0) t0 = Math.max(t0, t); else t1 = Math.min(t1, t);
  }
  return t0 <= t1 ? t0 : Infinity;
}
const between = (S, a, b, m) => { const x = b.x - a.x, y = b.y - a.y, z = b.z - a.z, n = Math.hypot(x, y, z) || 1; return hit(S, a, { x: x / n, y: y / n, z: z / n }, m) < n; };
const inside = (S, c, m) => (S.h ? S.h.every(([x, y, z, k]) => x * c.x + y * c.y + z * c.z - k < m) : Math.hypot(c.x - S.x, c.z - S.z) < S.r + m && c.y > S.y0 - m && c.y < S.y1 + m);
const BODY = [[1.75, 0], [0.95, 0.38], [0.95, -0.38], [0.2, 0]]; // what must be seen of you: [height, to the side] of hat, both arms, feet
const spot = (p, yaw, tilt, d) => ({ x: p.x - Math.sin(yaw) * Math.cos(tilt) * d, y: p.y + VIEW.eye + Math.sin(tilt) * d, z: p.z - Math.cos(yaw) * Math.cos(tilt) * d });
const nearBy = (p, room) => (room ? [] : SOLIDS.filter((S) => (S.x - p.x) ** 2 + (S.z - p.z) ** 2 < (VIEW.d + S.r + 2) ** 2)); // in a room there is nothing but the room
// In a doorway you are seen through it, though the camera's simple house has none: it takes you as standing just in front.
const doorway = (p) => { for (const P of PROPS) { const W = WALLED[P.kind]; if (!W || Math.abs(p.x - P.x) > 7 || Math.abs(p.z - P.z) > 7) continue; const c = Math.cos(P.rot || 0), s = Math.sin(P.rot || 0), dx = p.x - P.x, dz = p.z - P.z, z = dx * s + dz * c, over = W.d / 2 + 0.32 - z; if (over > 0 && over < W.d && Math.abs(dx * c - dz * s) < W.door / 2 + 0.3) return { x: p.x + s * over, y: p.y, z: p.z + c * over }; } return p; };

// The tilt it likes best here: in front of a house a lower one, or half the picture is roof; from lower down you see its front.
const rest = (p) => { for (const P of PROPS) { const W = WALLED[P.kind]; if (!W || Math.abs(p.x - P.x) > 11 || Math.abs(p.z - P.z) > 11) continue; const c = Math.cos(P.rot || 0), s = Math.sin(P.rot || 0), dx = p.x - P.x, dz = p.z - P.z, z = dx * s + dz * c - W.d / 2; if (z > 0 && z < 6 && Math.abs(dx * c - dz * s) < W.w / 2 - 1) return VIEW.tilt - 0.36 * Math.min(1, (6 - z) / 4); } return VIEW.tilt; };

// How bad the view from this angle is. 0: the usual place with nothing near; 10 or more: you are hidden or the camera is in something.
const RAYS = []; // across the picture, for "something large hangs in front": [to the side, up] at the edges and corners
for (const x of [-0.45, 0, 0.45]) for (const y of [-0.49, -0.3, 0, 0.38]) if (x || y) RAYS.push([x, y]);
const through = (yaw, tilt, a, b) => { // the direction in which the camera sees the point (a, b) of the picture, -0.5 to 0.5 from its middle
  const k = 0.932, sy = Math.sin(yaw), cy = Math.cos(yaw), st = Math.sin(tilt), ct = Math.cos(tilt), x = sy * ct - cy * a * k * 1.78 + sy * st * b * k, y = -st + ct * b * k, z = cy * ct + sy * a * k * 1.78 + cy * st * b * k, n = Math.hypot(x, y, z); return { x: x / n, y: y / n, z: z / n }; };
// How much of the picture is taken by solid things right in front of the lens, 0 to 1
function crowded(c, p, list = nearBy(p, c.room), far = 4, part = 0.7) {
  let n = 0; for (let i = 0; i < 7; i++) for (let j = 0; j < 7; j++) { const r = through(c.yaw, c.look, i / 6 - 0.5, j / 6 - 0.5); if (list.some((S) => hit(S, c, r, 0) < Math.min(far, c.real * part))) n++; } return n / 49; }
function cost(list, p, yaw, tilt, d, base, best = rest(p)) {
  const c = spot(p, yaw, tilt, d), side = { x: Math.cos(yaw), z: -Math.sin(yaw) };
  let hidden = 0, crossed = 0;
  for (const [y, w] of BODY) { const o = { x: p.x + side.x * w, y: p.y + y, z: p.z + side.z * w }; let solid = false; for (const S of list) if (!(S.thin ? crossed > 2 : solid) && between(S, o, c, S.thin ? 0.05 : 0.12)) { if (S.thin) crossed++; else solid = true; } if (solid) hidden++; }
  if (list.some((S) => !S.thin && inside(S, c, VIEW.near))) hidden += 3; // the lens itself is in something, or scrapes along it
  if (hidden) return 9 + hidden + Math.abs(yaw - base) * 0.1 + d * 0.03; // nothing is clear: the least bad, rather close
  let full = 0; // how much of the picture is taken by things nearer than you
  for (const [a, b] of RAYS) { const r = through(yaw, tilt, a, b); let t = Infinity; for (const S of list) t = Math.min(t, hit(S, c, r, 0)); if (t < d - 0.8) full += (b < 0 ? 0.6 : 1) * (t < 4 ? 4 : 1); } // right under the lens is worst
  let trunk = 0; // a trunk right by the lens looks like a wall (it counts by how wide it looks), worst in the middle of the picture
  for (const S of list) if (S.thin && c.y < S.y1) { const x = S.x - c.x, z = S.z - c.z, n = Math.hypot(x, z), mid = (x * Math.sin(yaw) + z * Math.cos(yaw)) / n; if (n < 4.5 && mid > 0.6) trunk += Math.min(2, 2.4 / n - 0.53) * (mid > 0.88 ? 1.3 : 0.6); }
  return trunk + full * 0.22 + crossed * 0.4 + Math.abs(yaw - base) * 0.95 + Math.abs(tilt - best) * 0.9 + (1 - d / VIEW.d) * 0.9;
}
const blocked = (list, c, p) => list.some((S) => !S.thin && between(S, { x: p.x, y: p.y + VIEW.eye, z: p.z }, c, 0.2));
const far = ([o, t, d]) => Math.abs(o) * 0.95 + Math.abs(t - VIEW.tilt) * 0.9 + (1 - d / VIEW.d) * 0.9;
const TURNS = [0, 0.3, -0.3, 0.62, -0.62, 1, -1, 1.45, -1.45, 2.1, -2.1, 2.7, -2.7], POSES = [[0, 1], [0.12, 1], [0, 0.72], [0.12, 0.76], [0.1, 0.5], [-0.3, 0.82], [-0.24, 0.55], [-0.44, 0.42], [-0.36, 0.96]];
const ANGLES = TURNS.flatMap((t) => POSES.map(([a, k]) => [t, VIEW.tilt + a, VIEW.d * k])).sort((a, b) => far(a) - far(b)); // every angle it may choose from, the usual ones first

// a spring without overshoot: v is its speed, kept in s[k + 'V']
function spring(s, k, to, time, top, dt) {
  const w = 2 / time, x = w * dt, e = 1 / (1 + x + 0.48 * x * x + 0.235 * x * x * x), most = top * time, off = Math.max(-most, Math.min(most, s[k] - to)), v = s[k + 'V'] || 0, q = (v + w * off) * dt;
  s[k + 'V'] = (v - w * q) * e; s[k] = s[k] - off + (off + q) * e;
}

// One step of the camera. c keeps its own state between calls; p: the player's feet {x, y, z}, speed {x, z} and, climbing, y; yaw: the
// direction you chose; held: seconds since you last turned the view by hand. Afterwards c holds the camera's place (x, y, z),
// what it looks at (tx, ty, tz) and its real direction (yaw). room: the building whose room you are in, if any; coming in or
// out it starts afresh, in the dark.
function follow(c, p, yaw, dt, { vel = { x: 0, z: 0 }, held = 9, room = null } = {}) {
  const first = c.d === undefined || c.room !== room; c.room = room;
  if (first) Object.assign(c, { x: undefined, last: undefined, offV: 0, tiltV: 0, dV: 0, rush: 0, look: undefined, off: 0, tilt: VIEW.tilt, d: VIEW.d, real: VIEW.d, aim: [0, room ? ROOM.tilt : rest(doorway(p)), VIEW.d], score: 0, since: 0, sweep: 0, best: null, up: p.y, side: 0, sideFor: 9 });
  c.up += (p.y - c.up) * Math.min(1, dt * 8); // a step up onto a floor is not a jump
  const here = { x: p.x, y: c.up, z: p.z }, at = c.at = c.room ? here : doorway(here), list = nearBy(at, c.room); c.look ??= VIEW.tilt;
  if (c.room) { c.aim = [0, ROOM.tilt, ROOM.d]; c.best = null; c.sweep = 0; c.score = 0; } else {
    // where you will be in 0.6 and 1.2 seconds; standing still, where you would get to by setting off. Not through a wall.
    const go = Math.hypot(vel.x, vel.y || 0, vel.z) > 0.5 ? vel : { x: Math.sin(yaw) * 1.6, z: Math.cos(yaw) * 1.6 }, chest = { x: at.x, y: at.y + 1, z: at.z };
    const soon = [0.6, 1.2].map((t) => doorway({ x: at.x + go.x * t, y: at.y + (vel.y || 0) * t, z: at.z + go.z * t })).filter((q) => !list.some((S) => !S.thin && between(S, chest, { x: q.x, y: at.y + 1, z: q.z }, 0.25))); c.since += dt; c.sideFor += dt;
    const then = (k) => ({ x: at.x + vel.x * k * 0.8, y: at.y, z: at.z + vel.z * k * 0.8 }); // where you are when that much of a swing is done
    const best = rest(at), judge = ([o, t, d], limit = Infinity) => { // limit: the best so far; what cannot beat it is not worked out. Starting afresh there is no way to go and nothing to pass
      const move = first ? 0 : Math.abs(o - c.aim[0]) * 0.22 + (Math.abs(o - c.aim[0]) > 0.7 ? 0.2 : 0) + (o * c.side < 0 ? (c.sideFor < 2.5 ? 1 : 0.3) : 0) + Math.abs(t - c.aim[1]) * 0.15, least = move + Math.abs(o) * 0.95 + Math.abs(t - best) * 0.9 + (1 - d / VIEW.d) * 0.9; if (least >= limit) return least;
      const now = cost(list, at, yaw + o, t, d, yaw, best); if (now > 9) return now + 3; if (now + move >= limit) return now + move;
      let next = now; for (const q of soon) next = Math.max(next, cost(list, q, yaw + o, t, d, yaw, best)); if (next > 9) return next; // it would be lost in a moment: time to go before that happens
      const way = first || o === c.aim[0] ? 0 : [0.35, 0.7].reduce((n, k) => n + (blocked(list, spot(then(k), yaw + c.off + (o - c.off) * k, c.tilt + (t - c.tilt) * Math.min(1, k * 1.8), Math.max(2.5, c.d + (d - c.d) * k)), then(k)) ? 0.6 : 0), 0); // on the way there, while you walk on, it would run into something
      const to = spot(at, yaw + o, t, d), ex = to.x - c.x, ez = to.z - c.z, e2 = ex * ex + ez * ez; let brush = 0; // and it does not pass through a trunk to get there
      if (!first && e2 > 0.3) for (const S of list) if (S.thin) { const k = Math.max(0, Math.min(1, ((S.x - c.x) * ex + (S.z - c.z) * ez) / e2)); if (Math.hypot(c.x + ex * k - S.x, c.z + ez * k - S.z) < 0.6) brush = 0.8; }
      return next + way + brush + move; };
    const turn = Math.abs(yaw - (c.last ?? yaw)) > 1e-4, hand = turn || held < (c.score >= 10 ? 0.25 : 0.9); c.last = yaw;
    if (hand) { c.off *= Math.exp(-dt * 5); c.aim = [0, c.aim[1], c.aim[2]]; c.best = null; c.sweep = 0; } // your hand on the view: no swinging of its own, only closer or higher
    const n = first ? ANGLES.length : c.score >= 10 ? 26 : 13; // a few angles a frame: the whole round takes an eighth of a second, half that when you are hidden
    if (c.sweep === 0) { c.best = null; c.score = judge(c.aim); }
    for (let i = 0; i < n && c.sweep < ANGLES.length; i++, c.sweep++) {
      const A = ANGLES[c.sweep]; if (hand && A[0]) continue;
      const k = judge(A, c.best?.[0]); if (!c.best || k < c.best[0]) c.best = [k, A];
    }
    if (c.sweep >= ANGLES.length) { // round done: change only for something clearly better, and not twice in a moment unless you are hidden
      if (c.best && (first ? c.best[0] < c.score : c.score >= 10 ? c.best[0] < 9 || (c.best[0] < c.score - 1.5 && c.since > 0.7) : c.best[0] < c.score - 0.16 && c.since > 0.8)) { c.aim = c.best[1]; c.since = 0; const side = Math.sign(c.aim[0]); if (side && side !== c.side) { c.side = side; c.sideFor = 0; } }
      c.sweep = 0;
    }
  }
  if (c.score >= 10 || c.close) c.rush = 0.6; else c.rush = Math.max(0, (c.rush || 0) - dt);
  const hurry = c.rush ? 0.26 : 0.55;
  if (first) { c.off = c.aim[0]; c.tilt = c.aim[1]; c.d = c.aim[2]; } else { spring(c, 'off', c.aim[0], hurry, c.rush ? 4 : 2.2, dt); spring(c, 'tilt', c.aim[1], hurry * 0.6, c.rush ? 3 : 1.2, dt); spring(c, 'd', c.aim[2], hurry, 9, dt); }
  c.yaw = yaw + c.off;
  // the promise: whatever the springs do, the camera is on your side of everything
  const to = spot(at, c.yaw, c.tilt, 1), o = { x: at.x, y: at.y + VIEW.eye, z: at.z }, dir = { x: to.x - o.x, y: to.y - o.y, z: to.z - o.z };
  let free = Infinity; for (const S of list) if (!S.thin && !S.small) free = Math.min(free, hit(S, o, dir, 0.2));
  const most = Math.max(0.2, Math.min(c.d, free - 0.1)); c.real = most < c.real || first ? most : Math.min(most, c.real + dt * (2 + (most - c.real) * 4));
  Object.assign(c, spot(at, c.yaw, c.tilt, c.real)); c.close = c.real < 1.9; // you turned your back to a wall: no room behind you, so you look out past your own head (it is not drawn) until your hand lets go and a better angle is found
  const ahead = c.room ? 0 : 2.6 * (c.real / VIEW.d); // you stand a little below the middle, with more of the way ahead
  const lx = at.x + Math.sin(c.yaw) * ahead, ly = at.y + VIEW.eye + (c.room ? -0.15 : 0.25), lz = at.z + Math.cos(c.yaw) * ahead; c.look = Math.atan2(c.y - ly, Math.hypot(lx - c.x, lz - c.z)); // look: how far down the picture really points
  c.tx = lx; c.ty = ly; c.tz = lz;
  return c;
}
// Which walls of the room stand between you and the camera, and are left out: [right, left, front with the porch, back]
function openWalls(c) { const r = c.room.rot || 0, dx = -Math.sin(c.yaw), dz = -Math.cos(c.yaw), x = dx * Math.cos(r) - dz * Math.sin(r), z = dx * Math.sin(r) + dz * Math.cos(r); return [x > 0.3, x < -0.3, z > 0.3, z < -0.3]; }
// Are you in plain view: straight lines from hat, body and feet to the camera, free of everything
const sees = (c, q) => { const p = c.room ? q : doorway(q), list = nearBy(p, c.room); return BODY.every(([y]) => list.every((S) => S.thin || !between(S, { x: p.x, y: p.y + y, z: p.z }, c, 0))); };

return { VIEW, ROOM, BUILT, YARD, signAt, JOBS, SOLIDS, raise, hit, crowded, cost, ANGLES, follow, openWalls, sees }; })();
const { follow, raise } = F['game/camera.js'], { PROPS, settle } = F['game/village.js']; let c = {};
// one step; the answer as numbers in a row: place, look-at point, own angle, whether it is right at your head. room: the place in PROPS of the building whose room you are in, or -1
window.langtaCam = { reset() { c = {}; }, raise(id) { settle(PROPS[id]); raise(PROPS[id]); }, settle() { const o = c.off || 0; if (c.last !== undefined) { c.last += o; c.off = c.offV = 0; c.aim = [0, c.aim[1], c.aim[2]]; } return o; },
 step(x, y, z, yaw, dt, vx, vy, vz, held, room) { follow(c, { x, y, z }, yaw, dt, { vel: { x: vx, y: vy, z: vz }, held, room: PROPS[room] || null }); return [c.x, c.y, c.z, c.tx, c.ty, c.tz, c.off, +c.close].map((v) => +v.toFixed(5)).join(); } }; })();
