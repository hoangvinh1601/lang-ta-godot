// Made by lang-ta-web/tools/export-world.mjs from src/game/camera.js: change it there.
(() => { const F = {};
F['game/drift.js'] = (() => { 
// What comes and goes along the river and over the village by itself, the same in both builds: where each thing is, not how it looks.
const BOATS = [{ x: 41, z: 33, len: 34, r: 1.1, speed: 1.1, from: 8, hull: 'thuyen-1', look: { body: 'nu', outfit: 'ba-ba', shirt: 0xb5478a, hat: 'la' } }, { x: 41, z: -37, len: 38, r: 1.1, speed: 0.9, from: 50, hull: 'thuyen-2', look: { outfit: 'ba-ba', shirt: 0x2f6f9e, pants: 0x2b2b2b, hat: 'la' } }];
const DUCKS = { x: 39.7, z: 9, len: 7, r: 0.55, speed: 0.42, n: 6, gap: 0.62 };
const EGRETS = { x: 14, z: 2, r: 46, h: 13, speed: 4.6, n: 7 };
const FLAGS = [-1, 1].flatMap((s) => [-1, 1].map((e) => [41 + s * 4.5, 2.2 * e])).map(([x, z], i) => ({ x, z, rot: (z > 0 ? -1 : 1) * Math.PI / 2 + (i - 1.5) * 0.12 })); // poles at the four corners of the bridge, the cloth blown out from it, never over who walks on it

// Kites over the paddies, each on a line held from (x, z); wheels of coloured paper on sticks, five to a stand.
const KITES = [{ x: -31.5, z: -16, dx: -9, dz: -12, y: 9.5, color: 0 }, { x: -30.5, z: 6, dx: -13, dz: -5, y: 11, color: 1 }, { x: -29, z: 28.5, dx: -12, dz: -9, y: 8, color: 2 }];
const WHEELS = [[84.6, 0, -1.57], [21.2, 11, -0.4], [-19.8, 44.4, 0.3]]; // x, z, which way they look
function kite(K, t) { const a = t * 0.5 + K.color * 2.1; return { x: K.x + K.dx + Math.sin(a) * 1.8, y: K.y + Math.sin(a * 1.7) * 0.9, z: K.z + K.dz + Math.cos(a * 0.8) * 1.4, roll: Math.sin(a * 1.3) * 0.3 }; }

// d metres along a course: up one side, round the end, down the other side, round again. A step is as long everywhere.
function lap({ x, z, len, r }, d) {
  const L = len / 2, turn = Math.PI * r; d %= 2 * (len + turn); if (d < 0) d += 2 * (len + turn);
  const back = d >= len + turn, s = back ? -1 : 1; if (back) d -= len + turn;
  if (d < len) return { x: x + s * r, z: z + s * (d - L), face: back ? Math.PI : 0 };
  const a = (d - len) / r; return { x: x + s * Math.cos(a) * r, z: z + s * (L + Math.sin(a) * r), face: (back ? Math.PI : 0) - a };
}
const duckling = (i, t) => lap(DUCKS, t * DUCKS.speed - i * DUCKS.gap - (i ? 0.25 : 0)); // the first is their mother
// Ducks are nobody's wall: they paddle out of your way, clear of you from head (AHEAD of your middle as you swim, by the clip in chibi.glb) to foot, and never up the bank.
const AHEAD = 0.62, CLEAR = 0.95;
function shy(q, you) {
  const s = Math.sin(you.face || 0), c = Math.cos(you.face || 0), k = Math.max(0, Math.min(AHEAD, (q.x - you.x) * s + (q.z - you.z) * c)), x = you.x + s * k, z = you.z + c * k, dx = q.x - x, dz = q.z - z, d = Math.hypot(dx, dz);
  if (d >= CLEAR) return q; const to = d > 1e-3 ? x + dx / d * CLEAR : x + CLEAR, at = Math.max(38.45, Math.min(43.55, to)), side = Math.sqrt(Math.max(0, CLEAR ** 2 - (at - x) ** 2));
  return { ...q, x: at, z: z + (dz < 0 ? -side : side) };
}
// How far each boat has been rowed. It waits for who swims in its way.
const rowed = BOATS.map((B) => B.from);
const boatAt = (i) => ({ ...lap(BOATS[i], rowed[i]), d: rowed[i] });
const row = (dt, you) => BOATS.forEach((B, i) => { const q = boatAt(i); if (!(you.wet && Math.hypot(q.x - you.x, q.z - you.z) < 4)) rowed[i] += B.speed * dt; });
// A hull as discs along its keel, [metres from its middle, radius]: the rowed ones, and those tied up (village.js)
const SAMPAN = [[-1.9, 0.5], [-1.3, 0.65], [-0.6, 0.68], [0.1, 0.67], [0.8, 0.62], [1.4, 0.48], [2, 0.34], [2.5, 0.15]];
const MOORED = [[0, 0.96], [0.7, 0.92], [1.4, 0.8], [2, 0.6], [2.35, 0.35]].flatMap(([z, r]) => (z ? [[0, z, r], [0, -z, r]] : [[0, z, r]]));
// What floats by near you just now, as solid as what stands (village.js, stepPlayer)
function afloat(x, z) {
  const out = []; if (Math.abs(x - 41) > 5) return out;
  BOATS.forEach((_, i) => { const q = boatAt(i); if (Math.abs(q.z - z) < 5) for (const [k, r] of SAMPAN) out.push({ kind: 'boat', x: q.x + Math.sin(q.face) * k, z: q.z + Math.cos(q.face) * k, r, thin: true }); });
  return out;
}
// the birds fly in a wedge round the village: i counts from the one in front
function egret(i, t) {
  const E = EGRETS, side = i % 2 ? 1 : -1, row = Math.ceil(i / 2), a = (t * E.speed - row * 1.5) / E.r, r = E.r + side * row * 1.1;
  return { x: E.x + Math.cos(a) * r, y: E.h + Math.sin(a * 3) * 1.4 - row * 0.12, z: E.z + Math.sin(a) * r, face: -a };
}

return { BOATS, DUCKS, EGRETS, FLAGS, KITES, WHEELS, kite, lap, duckling, AHEAD, shy, boatAt, row, MOORED, afloat, egret }; })();
F['game/village.js'] = (() => { const { KITES, WHEELS, MOORED, AHEAD, afloat } = F['game/drift.js'];
// Village map (1975–2000 countryside): layout, villagers, their daily activities, collisions.
// Pure data + maths so it runs in tests and in every client. World units are metres; x east, z south.

const RADIUS = 86;            // how far you can walk
const LAND = 104;             // the island itself: the bamboo ring grows on the strip nobody walks, so the camera behind you never stands in it
const SPAWN = { x: 0, z: 46, face: Math.PI }; // just inside the gate, looking down the main road
const TALK_RANGE = 4;
const SPEED = 4.2; // a chibi's jog: the run clip at 2.1x keeps the feet planted
const SPRINT = 6.4; // holding Shift, or Chạy pressed on a phone
const JUMP = { up: 5.4, fall: 14 }; // m/s off the ground, m/s2 back down: a metre high, 3 m far at a jog, 5 m at a run
const BODY = 0.7;             // radius of a person
const RIVER = { x0: 38, x1: 44, bridge: 2.2 }; // river band, bridge at z in [-bridge, bridge]

// Roads as straight segments [x1, z1, x2, z2, width].
const ROADS = [
  [0, 58, 0, -17.5, 3.5], [0, 0, 38, 0, 3], [44, 0, 82, 0, 3.5], [0, 53, -50, 48, 3], [0, 53, 20, 51, 3], [20, 51, 42, 68, 3], [-31.3, 0, 0, 0, 2.5], // up to the bank of the paddies
  [-7.5, -15.5, -10.8, -22, 2], [-10.8, -22, -10.8, -37, 2], // past the side of the đình to the houses behind it
];
// Bare ground where people gather, joined to the roads: discs [x, z, radius, paved in the middle] and the ways that lead to them.
// Only looks: you walk on them as on any earth, and no grass grows there.
const GROUNDS = [[27.5, 17, 9, 6.4], [55, 17, 4.4, 3.2], [51, -8.4, 4.2], [66, -7.6, 2.9], [66, 7.6, 2.9], [77, -7.6, 2.9], [77, 7.6, 2.9], [83, 0, 3.6, 2.2], [-6.5, 8.5, 2.6, 2.1], [-56, 56, 4]];
const LANES = [[27.5, 0, 27.5, 10, 2.4], [55, 0, 55, 14, 2.2], [51, 0, 51, -6, 2.2], [66, 0, 66, -7, 1.6], [66, 0, 66, 7, 1.6], [77, 0, 77, -7, 1.6], [77, 0, 77, 7, 1.6], [0, 8.5, -5, 8.5, 1.5], [-56, 56, -47.5, 48.3, 1.8]];
// Lines of little flags from pole to pole: the middle [x, z], which way it runs, how long, how high.
const GARLANDS = [[0, 31.3, 0, 9.4, 3.9], [27.5, 12.6, 0.35, 15, 3.9], [27.5, 21.4, -0.35, 15, 3.9], [49.3, 16.5, 1.57, 8.4, 3.7]]; // beside who watches the stage, never before it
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
  { kind: 'caro-table', x: -3, z: -6.5, r: 0.9 }, // beside the road: who walks in from the gate meets the first game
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
  { kind: 'pond', x: 4, z: -44, r: 0, water: 5.5 },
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
  { kind: 'kiln', x: 51.6, z: -11, r: 2.2 }, { kind: 'pots', x: 50, z: -5.5, r: 1.2 },
  { kind: 'stage', x: 55, z: 10, r: 3.2 },
  { kind: 'build-plot', x: -28.1, z: -18.5, r: 3.4 },                         // land to build your own house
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
const HOUSES = PROPS.filter((p) => p.kind === 'house' && !p.rent).map((p, i) => ({ id: `house-${i}`, x: p.x, z: p.z, rot: p.rot || 0 })); // the village's own, on a paper round
// What makes each of them somebody's home, beside the bed, the altar and the chest that all have: [thing, x, height over the
// floor, z, turn] in the house's own frame. The things: render/furniture3d.js; what stands on the floor is in your way (FOOT):
// 0.7 m clear of the bed or the chest, and either right by the front wall or as far from it, so nobody gets stuck between.
const LEFT = Math.PI / 2, RIGHT = -LEFT; // hung on that wall, facing the room
const HAS = [
  [['gom', -2.3, 0, 1.3, LEFT], ['binh-hoa', 2.5, 0, 1.65, 0]],                                    // the potter
  [['non', -2.7, 0, 0.95, LEFT], ['ro', 2.45, 0, 1.65, 0]],                                       // who sews hats
  [['cau-doi', -2.72, 0, 1.1, LEFT], ['ban-viet', -2.35, 0, 1.25, LEFT]],                         // the scholar
  [['can-cau', -2.35, 0, 0.6, 0], ['ro', -2.45, 0, 1.65, 0], ['ro', 2.45, 0, 1.65, 1]],             // who fishes
  [['binh-hoa', -2.45, 0, 0.85, 0], ['binh-hoa', -1.95, 0, 0.85, 1], ['binh-hoa', 2.5, 0, 1.65, 2], ['tranh-dong-ho', -2.72, 1.7, 0.7, LEFT]], // flowers
  [['dieu', -2.68, 1.8, 0.8, LEFT], ['dieu', 2.68, 1.8, 1.1, RIGHT], ['chong-chong', -1.95, 0, 0.84, 0]], // children
  [['trong', -2.25, 0, 1.45, 0.5], ['co-hoi', 2.45, 0, 1.5, 0]],                                   // the drummer
  [['lua', -2.4, 0, 0.85, 0], ['lua', -1.85, 0, 0.85, 1], ['lua', -2.4, 0, 1.6, 2], ['lua', -1.85, 0, 1.6, 3], ['ro', 2.45, 0, 1.65, 0]], // rice just in
  [['ban-caro', -2.15, 0, 1.25, LEFT]],                                                         // who plays caro
  [['o-rom', -1.9, 0, 0.9, 0], ['vit', -2, 0.14, 0.85, 0.6], ['vit', -1.2, 0, 1.35, 2.2], ['vit', 2.2, 0, 1.4, -2]], // ducks
  [['o-quan', -2.25, 0, 1.2, LEFT], ['tranh-dong-ho', -2.72, 1.7, 0.95, LEFT]],                // who plays ô ăn quan
  [['vai', -2.35, 0, 1.25, LEFT], ['ro', 2.45, 0, 1.65, 0]],                                       // the weaver
  [['chong-tre', -2.05, 0, 0.85, LEFT], ['den-dau', -2.05, 0.57, 0.3, 0]],                      // room for a guest
];
HOUSES.forEach((h, i) => { PROPS.find((p) => p.x === h.x && p.z === h.z).has = HAS[i].map(([item, x, y, z, turn]) => ({ item, x, y, z, turn })); });

// Places to do things. kind: plot (garden), fish (riverbank / pond edge).
const SPOTS = [
  ...[[-24, 18], [-21.5, 18], [-24, 20.5], [-21.5, 20.5]].map(([x, z], i) => ({ id: `plot-${i}`, kind: 'plot', x, z })),
  { id: 'fish-river', kind: 'fish', x: 36.6, z: 24, rot: Math.PI / 2 }, { id: 'fish-pond', kind: 'fish', x: 4, z: -37.8, rot: Math.PI },
  // pebble piles (5 sỏi each, grow back) and two big stones (1 đá quan each, once)
  ...[[29, -5], [35.5, -13], [36.5, 9], [36.5, -24], [18, -20], [13.5, -16]].map(([x, z], i) => ({ id: `pile-${i}`, kind: 'pile', x, z })),
  ...[[28.5, -18], [36.5, 27.5]].map(([x, z], i) => ({ id: `big-${i}`, kind: 'big', x, z })),
  // jobs and pastimes (see jobs.js)
  { id: 'plough', kind: 'plough', x: -36, z: 8.6, rot: -Math.PI / 2, post: [1.6, -1.6] }, { id: 'transplant', kind: 'transplant', x: -48, z: 15, rot: -Math.PI / 2, post: [-2.5, -1.4] },
  { id: 'buffalo', kind: 'ride', x: -31, z: 24.5 }, { id: 'paper', kind: 'paper', x: -4, z: 56 },
  { id: 'dance', kind: 'dance', x: 55, z: 10.9, rot: 0, post: [4.7, 2.4] }, { id: 'catch', kind: 'catch', x: -2.6, z: -44 },
  { id: 'rent', kind: 'rent', x: -6.2, z: 22.3 }, { id: 'build', kind: 'build', x: -28.1, z: -14.1 },
];
const SPOT_NAME = {
  plot: 'Vườn rau', fish: 'Câu cá', pile: 'Đống sỏi', big: 'Đá quan', plough: 'Cày ruộng', transplant: 'Cấy lúa', ride: 'Cưỡi trâu',
  paper: 'Nhận báo đi giao', dance: 'Múa trên sân khấu', catch: 'Bắt cá bằng tay', rent: 'Nhà cho thuê', build: 'Đất xây nhà',
};
const SPOT_RANGE = 1.8;
// Where in front of the đình each game is played: clear ground, with something of the village behind it.
const GREEN = { 'nem-con': [3, -13], 'nhay-day': [3, -14], 'keo-co': [3, -13], 'o-an-quan': [12, -14], 'co-ganh': [12, -14] };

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
  if (p.kind === 'bridge') { for (const k of [-1, 1]) postsAlong(p, -4.4, k * 2.1, 4.4, k * 2.1, out); return out.map((o) => ({ ...o, kind: 'rail' })); } // a rail on both sides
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
// Furniture stands in your way like a wall: rows of posts, in its own frame, w and d its
// half sizes. What the buildings come with (lang-ta-godot/tools/village_kit.py; what stands by a wall reaches to it), and
// what you can buy (life.js SLOT_AT says where it goes).
const row = (w, d) => { const r = Math.min(0.3, w, d), spread = (half, gap) => { const n = Math.ceil(2 * half / gap); return Array.from({ length: n + 1 }, (_, i) => (n ? half * (2 * i / n - 1) : 0)); }; return spread(d - r, 0.8).flatMap((z) => spread(w - r, 0.25).map((x) => [x, z, r])); };
const FOOT = { gom: row(0.8, 0.5), 'ban-viet': row(0.6, 0.35), 'ban-caro': row(0.7, 0.55), 'o-quan': row(0.65, 0.4), trong: row(0.5, 0.45), vai: row(0.6, 0.35), lua: row(0.3, 0.3), ro: row(0.3, 0.3), 'chong-chong': row(0.35, 0.35),
   'ban-ghe': row(1.6, 0.55), 'chong-tre': row(1.1, 0.65), 'ban-tho': row(0.95, 0.4), 'binh-hoa': row(0.25, 0.25) };
const FURNISHED = { house: [[row(1.25, 0.9), -1.75, -1.15], [row(1.2, 0.3), 1.75, -1.75], [row(0.6, 0.25), 2.3, 0.2]], dinh: [[row(1.8, 0.7), 0, -2.75], [row(0.55, 0.5), 3.9, -2]],
  school: [-3, 0, 3].flatMap((x) => [0.4, -0.8].map((z) => [row(0.65, 0.44), x, z + 0.19])),
  boat: [[MOORED, 0, 0]], chong: [[row(1, 0.5), 0, 0]], bench: [[row(1, 0.5), 0, 0]], swing: [-1.2, 1.2].map((x) => [[-0.6, -0.3, 0, 0.3, 0.6].map((z) => [0, z, 0.12]), x, 0]) }; // and what stands outdoors on legs of its own
const feet = (list) => list.map(({ item, x, z, turn }) => [FOOT[item] || [], x, z, turn]);
const things = (p, list) => list.flatMap(([foot, x, z, turn = 0]) => foot.map(([a, b, r]) => ({ kind: WALLED[p.kind] ? 'thing' : p.kind, ...world(p, x + a * Math.cos(turn) + b * Math.sin(turn), z - a * Math.sin(turn) + b * Math.cos(turn)), r, thin: true, of: PROPS.indexOf(p) })));
// Everything you can stand on, once, in its own frame: [x from, to, z from, to, height]. With two more, a slope: the height
// at the far edge, and along which side it runs. You, the villagers and the ring at your feet all read it through groundY.
const FLOORS = {
  house: [[-3.5, 3.5, -3.4, 3.4, 0.35], [-1.1, 1.1, 3.4, 3.9, 0.35, 0, 'z']], dinh: [[-6, 6, -4.7, 4.7, 0.73], [-2, 2, 4.7, 5.6, 0.73, 0, 'z']], school: [[-6.5, 6.5, -3.7, 3.7, 0.5]],
  bridge: [[-4.5, 4.5, -2.2, 2.2, 0.475], [4.5, 5.6, -2.2, 2.2, 0.475, 0, 'x'], [-5.6, -4.5, -2.2, 2.2, 0, 0.475, 'x']], stage: [[-3.5, 3.5, -2.5, 2.5, 1], [-1.2, 1.2, 2.5, 3.75, 1, 0, 'z']],
  fish: [[-0.6, 0.6, -0.2, 1.4, 0.175]], boat: [[-0.7, 0.7, -1.8, 1.8, 0.12]], // piers, and the bottom of a boat
};
FLOORS.home = FLOORS.house;
const stands = [...PROPS, ...SPOTS].filter((p) => FLOORS[p.kind]);
// The floor over the ground at a point: { kind, y }, or null
function floorAt(x, z) {
  for (const p of stands) {
    if (Math.abs(x - p.x) > 9 || Math.abs(z - p.z) > 9) continue; const q = local(p, x, z);
    for (const [x0, x1, z0, z1, y, to, along] of FLOORS[p.kind]) if (q.x >= x0 && q.x <= x1 && q.z >= z0 && q.z <= z1) return { kind: p.kind, y: along ? y + (to - y) * (along === 'x' ? (q.x - x0) / (x1 - x0) : (q.z - z0) / (z1 - z0)) : y };
  }
  return null;
}
// Which side of its front yard a house has its vegetable bed on; the other side has a flowering bush, or its FOR RENT sign.
const bedSide = (P) => (PROPS.filter((q) => q.kind === 'house').indexOf(P) % 2 ? 1 : -1);

// What the ground is, once. All that is not plain earth is a patch here: the renderer draws it from this list, you walk, wade,
// swim and trample by it, it sounds by it, and the Godot build reads it from village.json. So there is no water you can walk on.
// y: how far your feet are from the ground's level there; pace: how fast you get on; soft: what grows there goes flat under you.
const SOIL = {
  plank: { y: 0.31 }, bank: { y: 0.26 }, // earth banks between the paddies and along the water
  deep: { y: -0.45, pace: 0.55, water: true }, shallow: { y: -0.1, pace: 0.55, water: true }, // over your head: swim; up to the knees: wade
  bed: { y: 0.13, pace: 0.6, soft: true }, rice: { y: 0, pace: 0.65, soft: true }, mud: { y: 0, pace: 0.65 },
};
// Upright rectangles (hw, hd: half sizes, rot) and discs (r); the first one that holds a point has it. c: its colour, when it is a plain block.
const FIELD = PROPS.find((p) => p.kind === 'field'), TEAM = { x: -50, from: -29, to: 13, hw: 0.9 }; // Ông Bảy's own furrow: his buffalo goes straight through the banks
const field = (() => { // paddies between earth banks (bờ ruộng), ripe gold to the north, young green to the south, a canal on the west
  const { x, z, w, d } = FIELD, rows = Math.round(d / 6.5), step = d / rows, cx = x - w / 2 - 1.8, at = (i) => z - d / 2 + i * step, out = [], c = 0xa98555;
  const work = (i, right) => SPOTS.find((s) => (s.kind === 'plough' || s.kind === 'transplant') && s.x > x === right && Math.floor((s.z - at(0)) / step) === i)?.kind;
  out.push({ kind: 'plank', x: cx, z, hw: 1.4, hd: 0.7, c: 0xa36f3c });
  for (let i = 0; i <= rows; i++) for (const [a, b] of at(i) > TEAM.from && at(i) < TEAM.to ? [[x - w / 2, TEAM.x - TEAM.hw], [TEAM.x + TEAM.hw, x + w / 2]] : [[x - w / 2, x + w / 2]]) out.push({ kind: 'bank', x: (a + b) / 2, z: at(i), hw: (b - a) / 2, hd: 0.25, c });
  for (const k of [-1, 0, 1]) out.push({ kind: 'bank', x: x + k * w / 2, z, hw: k ? 0.3 : 0.225, hd: d / 2, y: 0.28, c });
  for (const k of [-1, 1]) out.push({ kind: 'bank', x: cx + k * 1.15, z, hw: 0.25, hd: d / 2 + 1, y: 0.15, c: 0xc9ab72 });
  out.push({ kind: 'shallow', x: cx, z, hw: 0.9, hd: d / 2 + 1 });
  for (let i = 0; i < rows; i++) for (const right of [false, true]) { const job = work(i, right); out.push({ kind: job ? 'mud' : 'rice', x: x + (right ? 1 : -1) * w / 4, z: at(i + 0.5), hw: w / 4, hd: step / 2, ripe: i < rows / 2, ...(job && { job }) }); }
  return out;
})();
const PATCHES = [
  ...field, ...[-1, 1].map((k) => ({ kind: 'bank', x: (RIVER.x0 + RIVER.x1) / 2 + k * 3.4, z: 0, hw: 0.45, hd: LAND, y: 0.11, c: 0xf3dfae })),
  { kind: 'deep', x: (RIVER.x0 + RIVER.x1) / 2, z: 0, hw: (RIVER.x1 - RIVER.x0) / 2, hd: LAND },
  ...PROPS.filter((p) => p.water).map((p) => ({ kind: 'shallow', x: p.x, z: p.z, r: p.water, rim: 0.8 })), ...PROPS.filter((p) => p.kind === 'chua').map((p) => ({ kind: 'shallow', x: p.x, z: p.z, r: 4.6, rim: 0.9 })),
  ...PROPS.filter((p) => p.kind === 'house').map((p) => ({ kind: 'bed', ...world(p, bedSide(p) * 4.8, 4.9), hw: 1.15, hd: 1.6, rot: p.rot, c: 0x8f6242, of: PROPS.indexOf(p) })),
  ...SPOTS.filter((s) => s.kind === 'plot').map((s) => ({ kind: 'bed', x: s.x, z: s.z, hw: 1, hd: 1, y: 0.24, plot: s.id })),
];
// What grows on them, plant by plant: [model, x, y, z, turn, size]
const PLANTED = PATCHES.flatMap((p) => {
  if (p.kind === 'bed' && !p.plot) return Array.from({ length: 15 }, (_, i) => { const r = Math.floor(i / 5), c = i % 5, q = world(p, (r - 1) * 0.75, (c - 2) * 0.65); return [r === 1 ? 'rau-2' : 'rau-1', q.x, 0.1, q.z, c * 1.3 + r, 1.05]; });
  if (p.kind !== 'rice' && p.job !== 'transplant') return []; const out = [], job = SPOTS.find((s) => s.kind === p.job); // where you transplant, half of it is still bare
  for (let i = 0; i < 10; i++) for (let j = 0; j < 5; j++) { const x = p.x - p.hw + 0.8 + i, z = p.z - 2.2 + j * 1.1; if (Math.abs(x - FIELD.x) < 0.5 || Math.abs(x - FIELD.x) > FIELD.w / 2 - 0.4 || (Math.abs(x - TEAM.x) < TEAM.hw && z < TEAM.to) || (job && x < job.x + 0.4)) continue; out.push([p.ripe ? 'lua-chin' : 'lua-non', x, 0, z, x * 7 + z, 1.05]); }
  return out;
});
const patchAt = (x, z) => PATCHES.find((p) => { if (p.r) return Math.hypot(x - p.x, z - p.z) < p.r; const m = p.hw + p.hd; if (Math.abs(x - p.x) > m || Math.abs(z - p.z) > m) return false; const q = p.rot ? local(p, x, z) : { x: x - p.x, z: z - p.z }; return Math.abs(q.x) < p.hw && Math.abs(q.z) < p.hd; }) || null;
// swim: you are in the water already, so what stands over it does not carry you: you go under the bridge, not up on it
const soilAt = (x, z, swim = false) => (swim || !floorAt(x, z) ? patchAt(x, z) : null); // the patch your feet are on, if any: not when a floor carries you over it
const level = (p) => (p ? p.y ?? SOIL[p.kind].y : 0);
const groundY = (x, z, swim = false) => { const f = floorAt(x, z); return f && !swim ? f.y : level(patchAt(x, z)) - (f ? 0.75 : 0); }; // how high your feet are, everywhere; lower down when you dive under a floor
// How the ground lies under a ring 1.4 m wide: its middle height and how steeply it rises along x and z, so on a flight of
// steps the ring lies on them and does not cut into them. A slope is half way up at half the way; the edge of a floor is not, and there it stays level.
function groundLie(x, z) {
  const R = 0.7, y = groundY(x, z), to = (a, b) => { const far = groundY(x + a * R, z + b * R); return Math.abs(groundY(x + a * R / 2, z + b * R / 2) - (y + far) / 2) < 0.12 ? far : y; }, [e, w, s, n] = [to(1, 0), to(-1, 0), to(0, 1), to(0, -1)], dx = (e - w) / (2 * R), dz = (s - n) / (2 * R);
  return { y: Math.max(y, (e + w) / 2, (s + n) / 2) + 0.2 * Math.hypot(dx, dz), dx, dz };
}
// the walled building the point is inside, if any (a little inside the walls)
function insideOf(x, z) {
  return PROPS.find((p) => { const W = WALLED[p.kind]; if (!W) return false; const q = local(p, x, z); return Math.abs(q.x) < W.w / 2 - 0.25 && Math.abs(q.z) < W.d / 2 - 0.25; }) || null;
}

// Villagers. activity: busy seconds, free seconds; they only chat when free. game: opens that game's modes.
const NPCS = [
  { id: 'ti-lem', name: 'Tí Lém', look: { outfit: 'ba-lo', shirt: 0x3fae4f, hat: 'none', hairStyle: 'dinh', mouth: 'ha' }, move: { type: 'still', x: -3, z: -8.5 }, game: 'caro',
    lines: ['Ê, làm ván caro không? Chơi bàn giấy hay ra sân đối kháng đều được!'] },
  { id: 'ba-nam', name: 'Bà Năm', look: { body: 'nu', outfit: 'ba-ba', shirt: 0x8e5aa8, hair: 0xc9c5bd, old: true, hairStyle: 'bui', hat: 'khan', scarf: 0x5b3a6e }, move: { type: 'still', x: 24, z: -9 }, game: 'o-an-quan',
    lines: ['Ngồi xuống gốc đa chơi ô ăn quan với bà nghen cháu!'] },
  { id: 'be-sen', name: 'Bé Sen', look: { outfit: 'ao-dai', shirt: 0xff8fb1, hat: 'none', body: 'nu', hairStyle: 'bim', mouth: 'ha' }, move: { type: 'still', x: 7.6, z: 52 }, jump: true, game: 'nhay-day',
    activity: { name: 'nhảy dây', busy: 14, free: 9 }, wait: 'Đợi tụi em nhảy xong lượt này đã nha!',
    lines: ['Nhảy dây với tụi em hông? Tới số mười là thắng!'] },
  { id: 'ong-tu', name: 'Ông Tư', look: { outfit: 'ba-ba', shirt: 0xf2f2f2, pants: 0x3a3a3a, hat: 'none', hair: 0xcccccc, beard: 0xeeeeee, old: true, brows: 'rau', hairStyle: 'ngan' }, move: { type: 'still', x: 8.59, z: -6.28, face: 2.54 }, paper: true,
    activity: { name: 'đọc báo', busy: 12, free: 10, offset: 5 }, wait: 'Ông đọc hết trang này đã nghen.', game: 'co-ganh',
    lines: ['Đọc báo xong rồi, làm ván cờ gánh với ông không?'] },
  { id: 'ba-ba', name: 'Bà Ba', look: { body: 'nu', outfit: 'ba-ba', shirt: 0x4f8f5a, hat: 'khan', hairStyle: 'bui', scarf: 0x3f3a40 }, move: { type: 'still', x: -7, z: 14, face: Math.PI }, cooking: true,
    activity: { name: 'nấu cơm', busy: 16, free: 10, offset: 3 }, wait: 'Nồi cơm sắp chín rồi, đợi bà chút xíu.',
    lines: ['Cơm chín rồi nè, ở lại ăn với bà không con?'] },
  { id: 'ong-bay', name: 'Ông Bảy', look: { outfit: 'ba-ba', shirt: 0x6d5a3d, pants: 0x2b2b2b, hat: 'la', beard: 0x9a9a9a, old: true, hair: 0x6e6a66 }, move: { type: 'line', ax: -50, az: -24, bx: -50, bz: 8.2, speed: 1 }, buffalo: true,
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
  { id: 'bac-gom', name: 'Bác Gốm', look: { outfit: 'ba-ba', shirt: 0xb5652e, hat: 'khan', beard: 0x5a4030, scarf: 0x7a4a2a, brows: 'rau' }, move: { type: 'still', x: 51.5, z: -6.5 }, craft: 'pottery',
    activity: { name: 'nặn gốm', busy: 14, free: 10 }, wait: 'Bàn xoay đang chạy, đợi bác nặn xong cái bình đã.',
    lines: ['Đất sét sông Hồng dẻo lắm. Lại đây bác chỉ cách nặn bình nè!'] },
  { id: 'lien-anh', name: 'Liền anh', look: { body: 'nam', outfit: 'ao-dai', shirt: 0x2b2b3a, hat: 'khan', scarf: 0x1f1d26, pants: 0xf5f0e4 }, move: { type: 'still', x: 53.7, z: 9.6 }, singing: true,
    activity: { name: 'hát quan họ', busy: 16, free: 9, offset: 4 }, wait: 'Đang hát dở câu, nghe hết bài rồi mình nói chuyện nha.',
    lines: ['Quan họ là hát đối đáp: liền anh hát một câu, liền chị đáp một câu.'] },
  { id: 'lien-chi', name: 'Liền chị', look: { outfit: 'tu-than', hat: 'quai-thao', hairStyle: 'dai', eyes: 'dai', shirt: 0x9a4a2f }, move: { type: 'still', x: 56.3, z: 9.6 }, singing: true,
    activity: { name: 'hát quan họ', busy: 16, free: 9, offset: 4 }, wait: 'Chị đang đáp câu hát, đợi chị chút nghen.',
    lines: ['Người ơi người ở đừng về… à, câu này để lần sau chị dạy em hát nha!'] },
  { id: 'ong-do', name: 'Ông Đồ', look: { body: 'nam', outfit: 'ao-dai', shirt: 0x6d4c8a, hat: 'khan', hair: 0xc9c5bd, beard: 0xf2f2f2, old: true, scarf: 0x1f1d26 }, move: { type: 'still', x: 66, z: -5.5 }, craft: 'calligraphy',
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
  { id: 'ba-sau', name: 'Bà Sáu', look: { body: 'nu', outfit: 'ba-ba', shirt: 0x8a5a2b, hat: 'khan', hair: 0xc9c5bd, old: true, hairStyle: 'bui', scarf: 0x6b4a2a }, move: { type: 'still', x: -53, z: 45 },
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

// Whoever is on their way stops for you when you stand in front of them, and goes on when the way is free: their day stands
// still meanwhile. late: by how many seconds, waits: who waits just now.
const late = new Map(), waits = new Set(), dayOf = (n, t) => Math.max(0, t - (late.get(n.id) || 0));
const inFront = (n) => BODY * 2 + 0.5 + (n.buffalo ? 3.9 : n.bicycle ? 0.9 : 0); // how far ahead they look: the buffalo and the front wheel go before them
function makeWay(p, t, dt) { // returns who is waiting
  const out = [];
  for (const n of NPCS) {
    if (n.move.type === 'still' || !activity(n, t).busy && n.activity) { waits.delete(n.id); continue; }
    const q = npcPos(n, t), dx = p.x - q.x, dz = p.z - q.z, s = Math.sin(q.face), c = Math.cos(q.face), ahead = dx * s + dz * c, aside = Math.abs(dx * c - dz * s);
    if (!(ahead > 0 && ahead < inFront(n) && aside < BODY * 2)) { waits.delete(n.id); continue; }
    out.push(n.id); waits.add(n.id); late.set(n.id, (late.get(n.id) || 0) + dt);
  }
  return out;
}

// Busy/free cycle. Returns { busy, left } where left is seconds until free.
function activity(npc, t) {
  const a = npc.activity;
  if (!a) return { busy: false, left: 0 };
  const c = (dayOf(npc, t) + (a.offset || 0)) % (a.busy + a.free);
  return c < a.busy ? { busy: true, left: a.busy - c } : { busy: false, left: 0 };
}

// Moving villagers only move while busy; on their break they stop where they are.
function workTime(npc, t) {
  const a = npc.activity;
  t = dayOf(npc, t); if (!a) return t;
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

const isMoving = (npc, t) => !waits.has(npc.id) && npc.move.type !== 'still' && (!npc.activity || activity(npc, t).busy);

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
// Every way on the ground, [x1, z1, x2, z2, width, how its edge wanders]: the roads, a footpath from each yard to the nearest road, the lanes, the way to the school.
const PATHS = [...ROADS.map((r, i) => [...r, i]),
  ...PROPS.filter((p) => p.kind === 'house').flatMap((P, i) => {
    const f = world(P, 0, PLOT.front - 0.4), [best] = ROADS.map(([x1, z1, x2, z2]) => { const dx = x2 - x1, dz = z2 - z1, k = Math.max(0, Math.min(1, ((f.x - x1) * dx + (f.z - z1) * dz) / (dx * dx + dz * dz))), x = x1 + dx * k, z = z1 + dz * k; return { x, z, d: Math.hypot(x - f.x, z - f.z) }; }).sort((a, b) => a.d - b.d);
    return best.d < 26 ? [[f.x, f.z, best.x, best.z, 1.5, i + 9]] : [];
  }),
  ...LANES.map((l, i) => [...l, i + 40]), ...PROPS.filter((p) => p.kind === 'school').map((P) => { const q = world(P, 0, 10.5); return [q.x, q.z, -24.5, 50.4, 2, 60]; })];
const YARDS = { house: [3.3, 3.5, 7], school: [6.2, 3.4, 11] }; // before the door: half as wide, from, to
// Beaten earth or brick, or nearer to it than m: nothing grows there.
const paved = (x, z, m = 0) => PATHS.some(([a, b, c, d, w]) => distSeg(x, z, a, b, c, d) < w / 2 + 0.3 + m) || GROUNDS.some(([a, b, r]) => Math.hypot(x - a, z - b) < r + 0.22 + m)
  || PROPS.some((p) => { if (p.kind === 'yard') return Math.hypot(p.x - x, p.z - z) < p.size + m; const Y = YARDS[p.kind]; if (!Y) return false; const q = local(p, x, z); return Math.abs(q.x) < Y[0] + 0.2 + m && q.z > Y[1] - m && q.z < Y[2] + 0.2 + m; });
const NATURE = (() => {
  const out = []; let seed = 7; const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
  const put = (kind, x, z, scale) => out.push({ kind, x, z, rot: rnd() * 6.28, scale, r: NATURE_R[kind] * scale, ...(kind === 'dua' && { look: `dua-${1 + out.length % 2}` }) });
  for (let i = 0; i < 420; i++) {
    const a = rnd() * Math.PI * 2, r = 8 + Math.sqrt(rnd()) * (RADIUS - 10), x = Math.cos(a) * r, z = Math.sin(a) * r, k = rnd();
    // Palms carry their leaves above the camera, so they may stand near a road; round trees keep well away from roads and yards.
    const kind = k < 0.16 ? 'dua' : k < 0.34 ? 'tron' : k < 0.66 ? 'bui' : k < 0.88 ? 'mon' : 'da';
    if (!isFree(x, z) || onPath(x, z) || (kind === 'tron' && !awayFrom(x, z, 7)) || out.some((n) => Math.hypot(n.x - x, n.z - z) < (kind === 'dua' || kind === 'tron' ? (n.kind === 'dua' || n.kind === 'tron' ? 8 : 3) : 3.2))) continue;
    put(kind, x, z, (0.85 + rnd() * 0.35) * (kind === 'tron' ? 1.3 : 1)); // a round tree is big enough to climb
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
  return out.filter((n) => (n.kind === 'tre' || !paved(n.x, n.z, (n.r || 0.6) + 0.2)) && !PROPS.some((p) => !WALLED[p.kind] && FURNISHED[p.kind] && Math.hypot(p.x - n.x, p.z - n.z) < 1.8 + (n.r || 0))); // nothing grows up through a bed or a swing, or where people gather
})();
// Every tree stout enough to climb: where its leaves begin (crown: your hat stays just under them) and where its trunk is on the way, [height, x, z] in its own frame,
// as the models have it (lang-ta-godot/tools/plants_build.py); thick: the trunk's radius there.
const TRUNK = {
  'dua-1': { crown: 6.1, thick: 0.2, lean: [[0, 0, 0], [2, 0.07, 0.11], [4, 0.26, 0.07], [5.5, 0.54, -0.07], [7, 0.77, -0.12]] }, 'dua-2': { crown: 6.1, thick: 0.2, lean: [[0, 0, 0], [2, 0.13, 0.11], [3.5, 0.33, 0.1], [5, 0.61, 0.03], [6.5, 0.95, -0.07]] },
  tron: { crown: 2.5, thick: 0.2, lean: [[0, 0, 0.06], [2.5, 0.07, -0.04]] }, 'fruit-tree': { crown: 3.5, thick: 0.2, lean: [[0, 0, 0.06], [2.5, 0.07, -0.04]] }, banyan: { crown: 4.6, thick: 0.95, lean: [[0, 0, 0], [4, 0.1, 0]] },
};
// Grass and flowers in little groups, more of them beside hedges and roads: only looks, so only the renderer asks for them.
function meadow() {
  const out = []; let seed = 23; const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647), KINDS = ['co-1', 'co-1', 'co-2', 'co-1', 'hoa-vang', 'hoa-hong', 'hoa-trang'];
  const clear = (x, z) => !paved(x, z, 0.35) && (isFree(x, z) || (!PROPS.some((p) => Math.hypot(p.x - x, p.z - z) < (p.kind === 'house' ? 9.2 : p.kind === 'field' ? 34 : (p.r || p.water || p.size || 1) + 1.2)) && !(x > RIVER.x0 - 1.2 && x < RIVER.x1 + 1.2)));
  for (let i = 0; i < 900; i++) {
    const t = rnd() * 6.283, r = 6 + Math.sqrt(rnd()) * (RADIUS + 4), x = Math.cos(t) * r, z = Math.sin(t) * r, kind = KINDS[Math.floor(rnd() * 7)], m = 4 + Math.floor(rnd() * 5); if (!clear(x, z)) continue;
    for (let k = 0; k < m; k++) { const w = 0.25 + k * 0.17, a = k * 2.4 + i, gx = x + Math.cos(a) * w, gz = z + Math.sin(a) * w; if (clear(gx, gz)) out.push({ kind: k ? kind : 'co-1', x: gx, z: gz, rot: rnd() * 6.28, scale: 1 + rnd() * 0.6 }); }
  }
  return out;
}
const TREES = [...PROPS.filter((p) => TRUNK[p.kind]).map((p) => ({ ...p, rot: p.x, scale: 1 })), ...NATURE.filter((n) => TRUNK[n.look || n.kind])].map(({ kind, look, x, z, rot, scale, r }) => { const { crown, ...T } = TRUNK[look || kind]; return { kind, x, z, rot, k: scale, r, ...T, top: crown * scale - 2.2 }; });
const treeNear = (p) => TREES.find((t) => Math.hypot(t.x - p.x, t.z - p.z) < t.r + 1.7) || null;
// The middle of the trunk at a height
function trunkAt({ x, z, rot, k, lean }, y) {
  let i = 1; while (i < lean.length - 1 && lean[i][0] * k < y) i++; const [a, b] = [lean[i - 1], lean[i]], f = Math.max(0, Math.min(1, (y / k - a[0]) / (b[0] - a[0]))), dx = (a[1] + (b[1] - a[1]) * f) * k, dz = (a[2] + (b[2] - a[2]) * f) * k;
  return world({ x, z, rot }, dx, dz);
}
// Everything solid: props with a radius, the two gate pillars, and nature.
const gate = PROPS.find((p) => p.kind === 'gate');
const COLLIDERS = [
  ...PROPS.filter((o) => o.r && !(FURNISHED[o.kind] && !WALLED[o.kind]) && !wallPosts(o).length),
  ...PROPS.flatMap((p) => things(p, [...(FURNISHED[p.kind] || []), ...feet(p.has || [])])), ...PROPS.flatMap(wallPosts), // the walls have the last word
  ...(gate ? [-2.6, 2.6].map((dx) => ({ x: gate.x + dx, z: gate.z, r: 0.55 })) : []),
  ...NATURE.filter((n) => n.r && n.kind !== 'tre'),
  ...[...GARLANDS.flatMap(([x, z, turn, long]) => [-1, 1].map((s) => [x + s * Math.cos(turn) * long / 2, z - s * Math.sin(turn) * long / 2])), ...KITES.map((K) => [K.x, K.z]), ...WHEELS].map(([x, z]) => ({ kind: 'post', x, z, r: 0.12, thin: true })),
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
// Your room holds what you put in it (life.js placed) and nothing else.
function furnish(P, decor) {
  const id = PROPS.indexOf(P); for (const l of [COLLIDERS, ...grid.values()]) for (let i = l.length; i--;) if (l[i].of === id) l.splice(i, 1);
  for (const o of things(P, feet(decor))) { COLLIDERS.push(o); mind(o); }
}

// How fast you can go now, m/s: slow in water and among crops, quick on the buffalo.
// Somebody at another place, standing (or in the water) there and nothing else
const placeAt = (p, x, z, swim = false) => { const on = soilAt(x, z, swim)?.kind ?? null; return { ...p, x, z, vx: 0, vz: 0, kx: 0, kz: 0, air: null, up: null, on, swim: on === 'deep', wade: on === 'shallow' }; };
// Where you cannot go for what you do: the buffalo not into the river nor under a roof, a swimmer not into the bank a bridge stands on
const shut = (p, x, z) => (p.ride ? soilAt(x, z)?.kind === 'deep' || ROOFED.has(floorAt(x, z)?.kind) : !!p.swim && floorAt(x, z)?.kind === 'bridge' && soilAt(x, z, true)?.kind !== 'deep');
const ROOFED = new Set([...Object.keys(WALLED), 'stage']);
const topSpeed = (p) => (p.sprint ? SPRINT : SPEED) * (SOIL[p.on]?.pace ?? 1) * (p.ride ? 1.5 : 1);

// p.hop: jump now. While in the air p.air is how high your feet are and p.up how fast they rise. p.on: the ground under you
// (a SOIL), p.swim and p.wade say it of water; p.hit: what you walked into: { npc } or { kind, x, z }.
function stepPlayer(p, mx, mz, dt, t = 0) {
  const q = { ...p, hop: false, hit: null };
  let event = null;
  const len = Math.hypot(mx, mz);
  if (len > 1) { mx /= len; mz /= len; }
  if (len > 0.05) q.face = Math.atan2(mx, mz);
  const speed = topSpeed(p), into = (o) => { if (len > 0.3) q.hit = o; };
  if (p.hop && p.air == null && !p.swim && !p.ride) { q.air = Math.max(0, groundY(p.x, p.z)); q.up = JUMP.up * (p.wade ? 0.75 : 1); }
  q.x += (mx * speed + (q.kx || 0)) * dt; q.z += (mz * speed + (q.kz || 0)) * dt;
  const drag = Math.max(0, 1 - dt * (q.air == null ? 5 : 1)); q.kx = (q.kx || 0) * drag; q.kz = (q.kz || 0) * drag; // feet on the ground stop you, air hardly does
  const d0 = Math.hypot(q.x, q.z);
  if (d0 > RADIUS) { q.x *= RADIUS / d0; q.z *= RADIUS / d0; } // the shore first, so the bamboo ring can still push you off it
  for (const o of solidNear(q.x, q.z)) if (!(p.swim && o.kind === 'rail') && pushOut(q, o.x, o.z, o.r + (o.thin ? WALL_GAP : HAT))) into(o); // hat brim is ~1 wide, keep it clear of trunks; walls with doors only push the body
  for (const n of NPCS) {
    const s = npcPos(n, t);
    if (n.jump && activity(n, t).busy && Math.hypot(q.x - s.x, q.z - s.z) < ROPE) {
      const dx = q.x - s.x, dz = q.z - s.z, d = Math.hypot(dx, dz) || 1;
      pushOut(q, s.x, s.z, ROPE);
      q.kx = (dx / d) * 9; q.kz = (dz / d) * 9;
      event = { type: 'rope', npc: n.id };
      continue;
    }
    if (pushOut(q, s.x, s.z, BODY * 2)) into({ npc: n.id });
  }
  const d = Math.hypot(q.x, q.z);
  if (d > RADIUS) { q.x *= RADIUS / d; q.z *= RADIUS / d; }
  if (p.swim) for (const o of [...solidNear(q.x, q.z), ...afloat(q.x, q.z)]) if (o.kind !== 'rail') for (const k of [0, AHEAD]) { // you lie in the water, your head ahead of you: what stops it stops all of you
    const h = { x: q.x + Math.sin(q.face) * k, z: q.z + Math.cos(q.face) * k }, { x, z } = h; if (pushOut(h, o.x, o.z, o.r + 0.45)) { q.x += h.x - x; q.z += h.z - z; into(o); }
  }
  if (shut(p, q.x, q.z)) { if (!shut(p, q.x, p.z)) q.z = p.z; else if (!shut(p, p.x, q.z)) q.x = p.x; else { q.x = p.x; q.z = p.z; } } // along it, where that is free
  if (q.air != null) { q.up -= JUMP.fall * dt; q.air += q.up * dt; if (q.up < 0 && q.air <= Math.max(0, groundY(q.x, q.z))) q.air = q.up = null; }
  q.on = q.air == null ? (p.swim && soilAt(q.x, q.z, true)?.kind === 'deep' ? 'deep' : soilAt(q.x, q.z)?.kind ?? null) : null;
  q.swim = q.on === 'deep'; q.wade = q.on === 'shallow';
  return { p: q, event };
}

// One frame of walking, however long the frame took: the pace eases in and out (vx, vz), and a slow frame is walked in
// short steps, so a slow machine covers the same ground as a quick one and never skips through a wall.
function walk(p, mx, mz, dt, t = 0) {
  const n = Math.max(1, Math.ceil(dt / 0.05)), h = dt / n, k = 1 - Math.exp(-h * (Math.hypot(mx, mz) > 0.05 ? 14 : 18)); // quick to start, quicker to stop
  let event = null, hit = null;
  for (let i = 0; i < n; i++) {
    const vx = (p.vx || 0) + (mx - (p.vx || 0)) * k, vz = (p.vz || 0) + (mz - (p.vz || 0)) * k, r = stepPlayer(p, vx, vz, h, t);
    p = { ...r.p, vx, vz }; event ||= r.event; hit ||= p.hit;
  }
  p.hit = hit; return { p, event };
}

function nearestNpc(p, t) {
  let best = null, bd = TALK_RANGE;
  for (const n of NPCS) {
    const q = npcPos(n, t), d = Math.hypot(q.x - p.x, q.z - p.z);
    if (d < bd) { bd = d; best = n; }
  }
  return best;
}

return { RADIUS, LAND, SPAWN, TALK_RANGE, SPEED, SPRINT, JUMP, BODY, RIVER, ROADS, GROUNDS, LANES, GARLANDS, LOA, PLOT, PROPS, HOUSES, SPOTS, SPOT_NAME, SPOT_RANGE, GREEN, WALLED, PORCH, POST, WALL_GAP, wallPosts, FOOT, FLOORS, bedSide, SOIL, PATCHES, PLANTED, soilAt, groundY, groundLie, insideOf, NPCS, ANNOUNCEMENTS, makeWay, activity, npcPos, isMoving, distSeg, isFree, PATHS, YARDS, paved, NATURE, meadow, TREES, treeNear, trunkAt, COLLIDERS, solidNear, behindHedge, settle, furnish, placeAt, topSpeed, stepPlayer, walk, nearestNpc }; })();
F['game/camera.js'] = (() => { const { PROPS, NATURE, TREES, trunkAt, WALLED, bedSide, SPOTS, GARLANDS } = F['game/village.js'];const { FLAGS } = F['game/drift.js'];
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
  tron: (s) => [[0.35, 0, 2.5 * s], [2 * s, 2.5 * s, 5.8 * s]], tre: (s) => [[0.8 * s, 0, 3 * s], [2 * s, 3 * s, 8 * s]],
  banyan: () => [[1.25, 0, 5], [5.2, 5, 11.3]], 'fruit-tree': () => [[0.35, 0, 3.5], [2.05, 3.5, 6.7]], chuoi: (s) => [[1.5 * s, 0.4 * s, 3.3 * s]], cau: (s) => [[0.16, 0, 4.1 * s], [1.3 * s, 4.4 * s, 5.9 * s]],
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
  ...FLAGS.map((F) => board(F, 0.6, 2.5, 0.6)), // the cloth on its pole (render/drift3d.js festival)
  ...GARLANDS.flatMap(([x, z, rot, long, h]) => [{ ...board({ x, z, rot }, long / 2, h - 0.5), thin: true }, ...[-1, 1].map((s) => { const [px, pz] = local({ x, z, rot }, s * long / 2, 0); return { x: px, z: pz, r: 0.12, y0: 0, y1: h }; })]), // a line of little flags, mostly air, and what it hangs from
  ...PROPS.filter((P) => UPRIGHT[P.kind]).flatMap((P) => upright(P.kind, P.x, P.z)),
  ...PROPS.filter((P) => P.kind === 'house').flatMap((P) => YARD.flatMap(([kind, x, z, s]) => upright(kind, ...local(P, x, z).slice(0, 2), s))),
  ...NATURE.filter((n) => UPRIGHT[n.kind]).flatMap((n) => upright(n.kind, n.x, n.z, n.scale)),
  ...TREES.filter((t) => t.kind === 'dua').flatMap((t) => [[0.3, 0, 2], [0.3, 2, 4], [0.3, 4, 6.1], [2.3, 6.1, 8.6]].map(([r, y0, y1]) => ({ ...trunkAt(t, (y0 + y1) / 2 * t.k), r: y1 > 7 ? r * t.k : r, y0: y0 * t.k, y1: y1 * t.k }))), // a coconut palm leans: length by length
];
// Thin things (porch posts, areca trunks, poles): you stay visible past them, so they are a reason to look elsewhere, never a wall.
const POSTS = { house: [[-3.2, -1, 1, 3.2], 3.3], home: [[-3.2, -1, 1, 3.2], 3.3], dinh: [[-5.8, -3.48, -1.16, 1.16, 3.48, 5.8], 4.4], school: [[-5.9, -2.9, 0, 2.9, 5.9], 3.6], stage: [[-3.3, 3.3], 2.3, 4.2], stall: [[-1.4, 1.4], [-0.9, 0.9], 2.1] };
const posts = (P, id) => { const [xs, z, y1 = 3.2] = POSTS[P.kind] || [[]]; return xs.flatMap((x) => [z].flat().map((oz) => { const [px, pz] = local(P, x, oz); return { x: px, z: pz, r: 0.14, y0: 0, y1, id }; })); }, known = (S) => { S.id ??= -1; S.thin ??= !S.h && S.r < 0.2; };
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
const within = (p) => SOLIDS.filter((S) => (S.x - p.x) ** 2 + (S.z - p.z) ** 2 < (VIEW.d + S.r + 2) ** 2); // near enough to matter
// Of a clump you stand among only its heart is a wall, as far as you are from it: the camera stays on your side of it.
const among = (list, p) => list.map((S) => { if (!S.y1 || S.thin || p.y + 1 < S.y0 || p.y + 1 > S.y1) return S; const n = Math.hypot(S.x - p.x, S.z - p.z); return n < S.r + 0.1 ? { ...S, r: Math.max(0.1, n - 0.3) } : S; });
// A villager who stands there, from the chest to the hat: what hides you when they are right behind you or right before the lens.
const body = (q) => ({ x: q.x, z: q.z, r: 0.6, y0: q.y + 0.9, y1: q.y + 1.95, small: true });
const nearBy = (p, room) => (room ? [] : among(within(p), p)); // in a room there is nothing but the room
// In a doorway you are seen through it, though the camera's simple house has none: it takes you as standing just in front.
const doorway = (p) => { for (const P of PROPS) { const W = WALLED[P.kind]; if (!W || Math.abs(p.x - P.x) > 7 || Math.abs(p.z - P.z) > 7) continue; const c = Math.cos(P.rot || 0), s = Math.sin(P.rot || 0), dx = p.x - P.x, dz = p.z - P.z, z = dx * s + dz * c, over = W.d / 2 + 0.32 - z; if (over > 0 && over < W.d && Math.abs(dx * c - dz * s) < W.door / 2 + 0.3) return { x: p.x + s * over, y: p.y, z: p.z + c * over }; } return p; };

// The tilt it likes best here: round a house, on any side of it, a lower one, or half the picture is roof; from lower down you see its walls.
const rest = (p) => { for (const P of PROPS) { const W = WALLED[P.kind]; if (!W || Math.abs(p.x - P.x) > 11 || Math.abs(p.z - P.z) > 11) continue; const c = Math.cos(P.rot || 0), s = Math.sin(P.rot || 0), dx = p.x - P.x, dz = p.z - P.z, off = Math.hypot(Math.max(0, Math.abs(dx * c - dz * s) - W.w / 2), Math.max(0, Math.abs(dx * s + dz * c) - W.d / 2)); if (off > 0 && off < 6) return VIEW.tilt - 0.36 * Math.min(1, (6 - off) / 4); } return VIEW.tilt; };

// How bad the view from this angle is. 0: the usual place with nothing near; 10 or more: you are hidden or the camera is in something.
const RAYS = []; // across the picture, for "something large hangs in front": [to the side, up] at the edges and corners
for (const x of [-0.45, -0.25, 0, 0.25, 0.45]) for (const y of [-0.49, -0.3, 0, 0.38]) if (x || y) RAYS.push([x, y]);
const through = (yaw, tilt, a, b) => { // the direction in which the camera sees the point (a, b) of the picture, -0.5 to 0.5 from its middle
  const k = 0.932, sy = Math.sin(yaw), cy = Math.cos(yaw), st = Math.sin(tilt), ct = Math.cos(tilt), x = sy * ct - cy * a * k * 1.78 + sy * st * b * k, y = -st + ct * b * k, z = cy * ct + sy * a * k * 1.78 + cy * st * b * k, n = Math.hypot(x, y, z); return { x: x / n, y: y / n, z: z / n }; };
// How much of the picture is taken by solid things right in front of the lens, 0 to 1
function crowded(c, p, list = nearBy(p, c.room), far = 4, part = 0.7) {
  let n = 0; for (let i = 0; i < 7; i++) for (let j = 0; j < 7; j++) { const r = through(c.yaw, c.look, i / 6 - 0.5, j / 6 - 0.5); if (list.some((S) => hit(S, c, r, 0) < Math.min(far, c.real * part))) n++; } return n / 49; }
function cost(list, p, yaw, tilt, d, base, best = rest(p), post = 1) { // post: what a thin trunk before you counts for, less where you only may get to
  const c = spot(p, yaw, tilt, d), side = { x: Math.cos(yaw), z: -Math.sin(yaw) };
  let hidden = 0, crossed = 0;
  for (const [y, w] of BODY) { const o = { x: p.x + side.x * w, y: p.y + y, z: p.z + side.z * w }; let solid = false; for (const S of list) if (!(S.thin ? crossed > 2 : solid) && between(S, o, c, S.thin ? 0.2 : 0.12)) { if (S.thin) crossed++; else solid = true; } if (solid) hidden++; }
  if (list.some((S) => !S.thin && inside(S, c, VIEW.near))) hidden += 3; // the lens itself is in something, or scrapes along it
  if (hidden) return 9 + hidden + Math.abs(yaw - base) * 0.1 + d * 0.03; // nothing is clear: the least bad, rather close
  let full = 0; // how much of the picture is taken by things nearer than you; a sign, a flag or a villager only when right before the lens
  for (const [a, b] of RAYS) { const r = through(yaw, tilt, a, b); const flat = r.x * r.x + r.z * r.z; let t = Infinity; for (const S of list) { const side = r.x * (S.z - c.z) - r.z * (S.x - c.x); if (side * side > S.r * S.r * flat) continue; const h = hit(S, c, r, 0); if (h < (S.small ? 4 : t)) t = Math.min(t, h); if (t < 4) break; } if (t < d - 0.8) full += (b < 0 ? 0.6 : 1) * (t < 4 ? 4 : 1); } // right under the lens is worst
  let trunk = 0; // a trunk right by the lens looks like a wall (it counts by how wide it looks), worst in the middle of the picture
  for (const S of list) if (S.thin && c.y < S.y1) { const x = S.x - c.x, z = S.z - c.z, n = Math.hypot(x, z), mid = (x * Math.sin(yaw) + z * Math.cos(yaw)) / n; if (n < 4.5 && mid > 0.6) trunk += Math.min(2, 2.4 / n - 0.53) * (mid > 0.88 ? 1.3 : 0.6); }
  return trunk + full * 0.4 + crossed * post + Math.abs(yaw - base) * 0.95 + Math.abs(tilt - best) * 0.9 + (1 - d / VIEW.d) * 0.9;
}
// How much of the others who perform with you is missing: behind a roof, behind you, or past the side of the picture.
const TALL = 1.75, HALF = 0.7; // a head, and half a hat with its room
function missing(list, cast, p, yaw, tilt, d, wide) {
  const c = spot(p, yaw, tilt, d), edge = Math.tan(VIEW.fov * Math.PI / 360) * wide; let n = 0;
  for (const q of cast) {
    const x = q.x - c.x, z = q.z - c.z, deep = x * Math.sin(yaw) + z * Math.cos(yaw), aside = Math.abs(z * Math.sin(yaw) - x * Math.cos(yaw));
    if (aside < HALF || list.some((S) => !S.thin && between(S, { x: q.x, y: q.y + TALL, z: q.z }, c, 0.1))) n += 0.6;
    n += 3 * Math.max(0, (aside + HALF) / Math.max(1, deep) / edge - 1);
  }
  return n; }
const blocked = (list, c, p) => list.some((S) => !S.thin && between(S, { x: p.x, y: p.y + VIEW.eye, z: p.z }, c, 0.2));
const far = ([o, t, d]) => Math.abs(o) * 0.95 + Math.abs(t - VIEW.tilt) * 0.9 + (1 - d / VIEW.d) * 0.9;
const TURNS = [0, 0.3, -0.3, 0.62, -0.62, 1, -1, 1.45, -1.45, 2.1, -2.1, 2.7, -2.7], POSES = [[0, 1], [0.12, 1], [0, 0.72], [0.12, 0.76], [0.1, 0.5], [-0.3, 0.82], [-0.24, 0.55], [-0.44, 0.42], [-0.36, 0.96]];
const ANGLES = TURNS.flatMap((t) => POSES.map(([a, k]) => [t, VIEW.tilt + a, VIEW.d * k])).sort((a, b) => far(a) - far(b)); // every angle it may choose from, the usual ones first

const nearest = (o, off) => o + 2 * Math.PI * Math.round((off - o) / (2 * Math.PI)); // the same angle, by the short way round from where it is
// a spring without overshoot: v is its speed, kept in s[k + 'V']
function spring(s, k, to, time, top, dt) {
  const w = 2 / time, x = w * dt, e = 1 / (1 + x + 0.48 * x * x + 0.235 * x * x * x), most = top * time, off = Math.max(-most, Math.min(most, s[k] - to)), v = s[k + 'V'] || 0, q = (v + w * off) * dt;
  s[k + 'V'] = (v - w * q) * e; s[k] = s[k] - off + (off + q) * e;
}

// One step of the camera. c keeps its own state between calls; p: the player's feet {x, y, z}, speed {x, z} and, climbing, y; yaw: the
// direction you chose; held: seconds since you last turned the view by hand. Afterwards c holds the camera's place (x, y, z),
// what it looks at (tx, ty, tz) and its real direction (yaw). room: the building whose room you are in, if any; coming in or
// out it starts afresh, in the dark. people: who stands still about you, cast: who performs with you, where their feet are; wide: the window's width by its height.
function follow(c, p, yaw, dt, { vel = { x: 0, z: 0 }, held = 9, room = null, people = [], cast = null, wide = 1.78 } = {}) {
  const first = c.d === undefined || c.room !== room; c.room = room;
  if (first) Object.assign(c, { x: undefined, last: undefined, offV: 0, tiltV: 0, dV: 0, rush: 0, look: undefined, off: 0, tilt: VIEW.tilt, d: VIEW.d, real: VIEW.d, aim: [0, room ? ROOM.tilt : rest(doorway(p)), VIEW.d], score: 0, like: rest(doorway(p)), moved: false, since: 0, sweep: 0, best: null, up: p.y, side: 0, sideFor: 9 });
  c.up += (p.y - c.up) * Math.min(1, dt * 8); // a step up onto a floor is not a jump
  const here = { x: p.x, y: c.up, z: p.z }, at = c.at = c.room ? here : doorway(here), all = c.room ? [] : within(at).concat(people.map(body)), list = among(all, at); c.look ??= VIEW.tilt;
  if (c.room) { c.aim = [0, ROOM.tilt, ROOM.d]; c.best = null; c.sweep = 0; c.score = 0; } else {
    // where you will be in 0.6 and 1.2 seconds; standing still, where you would get to by setting off. Not through a wall.
    const go = Math.hypot(vel.x, vel.y || 0, vel.z) > 0.5 ? vel : { x: Math.sin(yaw) * 1.6, z: Math.cos(yaw) * 1.6 }, chest = { x: at.x, y: at.y + 1, z: at.z };
    const soon = [0.6, 1.2].map((t) => doorway({ x: at.x + go.x * t, y: at.y + (vel.y || 0) * t, z: at.z + go.z * t })).filter((q) => !list.some((S) => !S.thin && between(S, chest, { x: q.x, y: at.y + 1, z: q.z }, 0.25))).map((q) => [q, among(all, q)]); c.since += dt; c.sideFor += dt;
    const then = (k) => ({ x: at.x + vel.x * k * 0.8, y: at.y, z: at.z + vel.z * k * 0.8 }); // where you are when that much of a swing is done
    const best = rest(at); if (Math.abs(best - c.like) > 0.1) { c.like = best; c.moved = true; } // beside a house, or away from it again: the angle of before has no claim here
    const judge = ([o, t, d], limit = Infinity) => { // limit: the best so far; what cannot beat it is not worked out. Starting afresh there is no way to go and nothing to pass
      const turn = Math.abs(nearest(o, c.aim[0]) - c.aim[0]), move = first ? 0 : turn * 0.22 + (turn > 0.7 ? 0.2 : 0) + (o * c.side < 0 ? (c.sideFor < 2.5 ? 1 : 0.3) : 0) + Math.abs(t - c.aim[1]) * 0.15, least = move + Math.abs(o) * 0.95 + Math.abs(t - best) * 0.9 + (1 - d / VIEW.d) * 0.9; if (least >= limit) return least;
      const now = cost(list, at, yaw + o, t, d, yaw, best) + (cast ? missing(list, cast, at, yaw + o, t, d, wide) : 0); if (now > 9) return now + 3; if (now + move >= limit) return now + move;
      let next = now; for (const [q, near] of soon) next = Math.max(next, cost(near, q, yaw + o, t, d, yaw, best, 0.4)); if (next > 9) return next; // it would be lost in a moment: time to go before that happens
      const way = first || o === c.aim[0] ? 0 : [0.35, 0.7].reduce((n, k) => n + (blocked(list, spot(then(k), yaw + c.off + (nearest(o, c.off) - c.off) * k, c.tilt + (t - c.tilt) * Math.min(1, k * 1.8), Math.max(2.5, c.d + (d - c.d) * k)), then(k)) ? 0.6 : 0), 0); // on the way there, while you walk on, it would run into something
      const to = spot(at, yaw + o, t, d), ex = to.x - c.x, ez = to.z - c.z, e2 = ex * ex + ez * ez; let brush = 0; // and it does not pass through a trunk to get there
      if (!first && e2 > 0.3) for (const S of list) if (S.thin) { const k = Math.max(0, Math.min(1, ((S.x - c.x) * ex + (S.z - c.z) * ez) / e2)); if (Math.hypot(c.x + ex * k - S.x, c.z + ez * k - S.z) < 0.6) brush = 0.8; }
      return next + way + brush + move; };
    const turn = Math.abs(yaw - (c.last ?? yaw)) > 1e-4, hand = turn || held < (c.score >= 10 ? 0.25 : 0.9); c.last = yaw;
    if (hand) { c.off = nearest(c.off, 0) * Math.exp(-dt * 5); c.aim = [0, c.aim[1], c.aim[2]]; c.best = null; c.sweep = 0; } // your hand on the view: no swinging of its own, only closer or higher
    const n = first ? ANGLES.length : c.score >= 10 ? 26 : 13; // a few angles a frame: the whole round takes an eighth of a second, half that when you are hidden
    if (c.sweep === 0) { c.best = null; c.score = judge(c.aim); }
    for (let i = 0; i < n && c.sweep < ANGLES.length; i++, c.sweep++) {
      const A = ANGLES[c.sweep]; if (hand && A[0]) continue;
      const k = judge(A, c.best?.[0]); if (!c.best || k < c.best[0]) c.best = [k, A];
    }
    if (c.sweep >= ANGLES.length) { // round done: change only for something clearly better, and not twice in a moment unless you are hidden
      if (c.best && (first ? c.best[0] < c.score : c.score >= 10 ? c.best[0] < 9 || (c.best[0] < c.score - 1.5 && c.since > 0.7) : c.best[0] < c.score - (c.moved ? 0.04 : 0.16) && c.since > 0.8)) { c.aim = c.best[1]; c.since = 0; const side = Math.sign(c.aim[0]); if (side && side !== c.side) { c.side = side; c.sideFor = 0; } }
      c.sweep = 0; if (!hand && c.since > 0.8) c.moved = false;
    }
  }
  if (c.score >= 10 || c.close) c.rush = 0.6; else c.rush = Math.max(0, (c.rush || 0) - dt);
  const hurry = c.rush ? 0.26 : 0.55;
  if (first) { c.off = c.aim[0]; c.tilt = c.aim[1]; c.d = c.aim[2]; } else { spring(c, 'off', nearest(c.aim[0], c.off), hurry, c.rush ? 4 : 2.2, dt); spring(c, 'tilt', c.aim[1], hurry * 0.6, c.rush ? 3 : 1.2, dt); spring(c, 'd', c.aim[2], hurry, 9, dt); }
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

return { VIEW, ROOM, BUILT, YARD, signAt, JOBS, SOLIDS, raise, hit, crowded, cost, missing, ANGLES, follow, openWalls, sees }; })();
const { follow, raise } = F['game/camera.js'], { PROPS, settle } = F['game/village.js']; let c = {};
// one step; the answer as numbers in a row: place, look-at point, own angle, whether it is right at your head. room: the place in PROPS of the building whose room you are in, or -1; cast: [{ x, y, z }, …] as text, or nothing; people: who stands still about you, the same way
window.langtaCam = { reset() { c = {}; }, raise(id) { settle(PROPS[id]); raise(PROPS[id]); }, settle() { const o = c.off || 0; if (c.last !== undefined) { c.last += o; c.off = c.offV = 0; c.aim = [0, c.aim[1], c.aim[2]]; } return o; },
 step(x, y, z, yaw, dt, vx, vy, vz, held, room, wide, cast, people) { follow(c, { x, y, z }, yaw, dt, { vel: { x: vx, y: vy, z: vz }, held, room: PROPS[room] || null, wide, cast: cast ? JSON.parse(cast) : null, people: people ? JSON.parse(people) : [] }); return [c.x, c.y, c.z, c.tx, c.ty, c.tz, c.off, +c.close].map((v) => +v.toFixed(5)).join(); } }; })();
