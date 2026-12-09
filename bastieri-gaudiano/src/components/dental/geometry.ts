/**
 * Geometrie odontoiatriche procedurali (Three.js puro, nessun file esterno).
 * Unità: 1 = 1 mm. Dimensioni medie da tabelle anatomiche (valori indicativi).
 * Sistema di riferimento del dente: y = asse lungo (corona verso +y, colletto a y=0),
 * x = mesio-distale, z = vestibolo-linguale (+z verso l'esterno dell'arcata).
 *
 * Per la versione definitiva è possibile sostituire queste geometrie con modelli
 * GLB professionali (vedi docs/3D.md): le scene accettano qualsiasi BufferGeometry.
 */
import * as THREE from "three";
import { mergeGeometries } from "three/examples/jsm/utils/BufferGeometryUtils.js";

export type ToothKind = "incisor" | "lateral" | "canine" | "premolar" | "molar";

export type ToothSpec = {
  kind: ToothKind;
  crownH: number;
  rootL: number;
  w: number; // mesio-distale
  d: number; // vestibolo-linguale
  roots: number;
};

// Indice 1..8 dal centro verso il fondo dell'arcata
export const UPPER: ToothSpec[] = [
  { kind: "incisor", crownH: 10.5, rootL: 13, w: 8.5, d: 7, roots: 1 },
  { kind: "lateral", crownH: 9, rootL: 13, w: 6.5, d: 6, roots: 1 },
  { kind: "canine", crownH: 10, rootL: 17, w: 7.5, d: 8, roots: 1 },
  { kind: "premolar", crownH: 8.5, rootL: 14, w: 7, d: 9, roots: 2 },
  { kind: "premolar", crownH: 8.5, rootL: 14, w: 6.5, d: 9, roots: 1 },
  { kind: "molar", crownH: 7.5, rootL: 12.5, w: 10, d: 11, roots: 3 },
  { kind: "molar", crownH: 7, rootL: 11.5, w: 9, d: 11, roots: 3 },
  { kind: "molar", crownH: 6.5, rootL: 11, w: 8.5, d: 10, roots: 3 },
];
export const LOWER: ToothSpec[] = [
  { kind: "incisor", crownH: 9, rootL: 12.5, w: 5, d: 6, roots: 1 },
  { kind: "lateral", crownH: 9.5, rootL: 14, w: 5.5, d: 6.5, roots: 1 },
  { kind: "canine", crownH: 11, rootL: 16, w: 7, d: 7.5, roots: 1 },
  { kind: "premolar", crownH: 8.5, rootL: 14, w: 7, d: 7.5, roots: 1 },
  { kind: "premolar", crownH: 8, rootL: 14.5, w: 7, d: 8, roots: 1 },
  { kind: "molar", crownH: 7.5, rootL: 14, w: 11, d: 10.5, roots: 2 },
  { kind: "molar", crownH: 7, rootL: 13, w: 10.5, d: 10, roots: 2 },
  { kind: "molar", crownH: 7, rootL: 11, w: 10, d: 9.5, roots: 2 },
];

const smooth = (e0: number, e1: number, x: number) => {
  const t = Math.min(1, Math.max(0, (x - e0) / (e1 - e0)));
  return t * t * (3 - 2 * t);
};

/** Superellisse: punto sul contorno con semiassi a,b ed esponente n. */
function superEllipse(theta: number, a: number, b: number, n: number) {
  const c = Math.cos(theta);
  const s = Math.sin(theta);
  return [a * Math.sign(c) * Math.pow(Math.abs(c), 2 / n), b * Math.sign(s) * Math.pow(Math.abs(s), 2 / n)];
}

/**
 * Corona: pareti laterali + superficie occlusale/incisale con cuspidi.
 * scale < 1 genera lo strato interno (dentina, camera pulpare).
 */
export function crownGeometry(spec: ToothSpec, opts: { scale?: number; hScale?: number; seg?: number; rings?: number } = {}) {
  const { scale = 1, hScale = 1, seg = 56, rings = 18 } = opts;
  const H = spec.crownH * hScale;
  const a = (spec.w / 2) * scale;
  const b = (spec.d / 2) * scale;
  const anterior = spec.kind === "incisor" || spec.kind === "lateral" || spec.kind === "canine";
  const n = spec.kind === "molar" ? 2.6 : spec.kind === "premolar" ? 2.3 : 2.1;
  const capRings = 10;
  const positions: number[] = [];
  const index: number[] = [];

  // profilo delle pareti
  const widthAt = (v: number) => {
    // colletto stretto → bombatura → leggero restringimento verso l'occlusale
    const bulge = 0.74 + 0.26 * Math.sin(Math.min(1, v / 0.55) * Math.PI * 0.5);
    const top = anterior ? 1 - 0.06 * smooth(0.75, 1, v) : 1 - 0.12 * smooth(0.7, 1, v);
    return bulge * top;
  };
  const depthAt = (v: number) => {
    const bulge = 0.78 + 0.22 * Math.sin(Math.min(1, v / 0.4) * Math.PI * 0.5);
    if (anterior) {
      // gli incisivi si assottigliano verso il margine incisale (canino meno)
      const edge = spec.kind === "canine" ? 0.45 : 0.22;
      return bulge * (1 - (1 - edge) * smooth(0.35, 1, v));
    }
    return bulge * (1 - 0.1 * smooth(0.7, 1, v));
  };

  for (let r = 0; r <= rings; r++) {
    const v = r / rings;
    const y = v * H;
    for (let i = 0; i < seg; i++) {
      const th = (i / seg) * Math.PI * 2;
      const [x, z] = superEllipse(th, a * widthAt(v), b * depthAt(v), n);
      // la faccia vestibolare (z>0) è leggermente più convessa
      positions.push(x, y, z * (z > 0 ? 1.04 : 0.96));
    }
  }

  // superficie occlusale / incisale
  const rimW = a * widthAt(1);
  const rimD = b * depthAt(1);
  const cusps: [number, number, number][] = [];
  if (spec.kind === "molar") {
    cusps.push([-0.5, 0.5, 1], [0.5, 0.5, 0.95], [-0.5, -0.5, 0.9], [0.5, -0.5, 1]);
    if (spec.roots === 2) cusps.push([0, 0.62, 0.7]); // cuspide disto-vestibolare dei molari inferiori
  } else if (spec.kind === "premolar") {
    cusps.push([0, 0.48, 1], [0, -0.48, 0.8]);
  } else if (spec.kind === "canine") {
    cusps.push([0, 0, 1.2]);
  }
  const cuspH = spec.kind === "molar" ? 1.7 : spec.kind === "premolar" ? 1.9 : 2.2;
  const sigma = spec.kind === "canine" ? 0.55 : 0.42;
  const capY = (x: number, z: number, s: number) => {
    let y = 0;
    for (const [cx, cz, k] of cusps) {
      const dx = x / rimW - cx;
      const dz = z / rimD - cz;
      y += k * cuspH * Math.exp(-(dx * dx + dz * dz) / (sigma * sigma));
    }
    if (spec.kind === "molar" || spec.kind === "premolar") {
      y -= 0.6 * Math.exp(-((x / rimW) ** 2 + (z / rimD) ** 2) / 0.08); // fossa centrale
      y += 0.6;
    } else if (spec.kind !== "canine") {
      // margine incisale leggermente arrotondato con mammelloni appena accennati
      y += 0.5 + 0.12 * Math.cos((x / rimW) * Math.PI * 3);
    }
    return y * (1 - Math.pow(s, 4)) + (1 - s * s) * 0.4 * scale;
  };
  const base = positions.length / 3;
  for (let r = 1; r <= capRings; r++) {
    const s = 1 - r / capRings; // 1 = bordo, 0 = centro
    for (let i = 0; i < seg; i++) {
      const th = (i / seg) * Math.PI * 2;
      const [x0, z0] = superEllipse(th, rimW, rimD, n);
      const x = x0 * s;
      const z = z0 * s * (z0 > 0 ? 1.04 : 0.96);
      positions.push(x, H + capY(x, z, s) * hScale, z);
    }
  }
  // indici pareti + calotta (tutti anelli da seg vertici)
  const totalRings = rings + capRings;
  for (let r = 0; r < totalRings; r++) {
    for (let i = 0; i < seg; i++) {
      const a0 = r * seg + i;
      const a1 = r * seg + ((i + 1) % seg);
      const b0 = (r + 1) * seg + i;
      const b1 = (r + 1) * seg + ((i + 1) % seg);
      index.push(a0, b0, a1, a1, b0, b1);
    }
  }
  // chiusura al centro della calotta
  const centerIdx = positions.length / 3;
  positions.push(0, H + capY(0, 0, 0) * hScale, 0);
  const last = base + (capRings - 1) * seg;
  for (let i = 0; i < seg; i++) index.push(last + i, centerIdx, last + ((i + 1) % seg));
  // fondo (colletto) chiuso
  const bottomIdx = positions.length / 3;
  positions.push(0, 0, 0);
  for (let i = 0; i < seg; i++) index.push(i, (i + 1) % seg, bottomIdx);

  const g = new THREE.BufferGeometry();
  g.setAttribute("position", new THREE.Float32BufferAttribute(positions, 3));
  g.setIndex(index);
  g.computeVertexNormals();
  return g;
}

/** Singola radice affusolata con apice arrotondato, lungo un percorso leggermente curvo. */
function rootGeometry(len: number, rx: number, rz: number, offset: [number, number], spread: [number, number], seg = 28, rings = 18) {
  const positions: number[] = [];
  const index: number[] = [];
  for (let r = 0; r <= rings; r++) {
    const v = r / rings; // 0 colletto → 1 apice
    const y = 1.2 - v * (len + 1.2);
    const taper = Math.pow(1 - v, 0.75) * 0.88 + 0.12 * (1 - v);
    const apexRound = v > 0.9 ? Math.sqrt(Math.max(0, 1 - ((v - 0.9) / 0.1) ** 2)) : 1;
    const k = Math.max(0.04, taper * apexRound);
    const cx = offset[0] + spread[0] * v * v;
    const cz = offset[1] + spread[1] * v * v;
    for (let i = 0; i < seg; i++) {
      const th = (i / seg) * Math.PI * 2;
      positions.push(cx + Math.cos(th) * rx * k, y, cz + Math.sin(th) * rz * k);
    }
  }
  for (let r = 0; r < rings; r++)
    for (let i = 0; i < seg; i++) {
      const a0 = r * seg + i;
      const a1 = r * seg + ((i + 1) % seg);
      const b0 = (r + 1) * seg + i;
      const b1 = (r + 1) * seg + ((i + 1) % seg);
      index.push(a0, a1, b0, a1, b1, b0);
    }
  const tip = positions.length / 3;
  positions.push(offset[0] + spread[0], -len - 0.1, offset[1] + spread[1]);
  const last = rings * seg;
  for (let i = 0; i < seg; i++) index.push(last + i, last + ((i + 1) % seg), tip);
  const g = new THREE.BufferGeometry();
  g.setAttribute("position", new THREE.Float32BufferAttribute(positions, 3));
  g.setIndex(index);
  g.computeVertexNormals();
  return g;
}

function rootLayout(spec: ToothSpec, scale = 1) {
  const nw = spec.w * 0.36 * scale;
  const nd = spec.d * 0.38 * scale;
  if (spec.roots === 1) return [{ rx: nw, rz: nd, o: [0, 0] as [number, number], s: [0.4, -0.3] as [number, number] }];
  if (spec.roots === 2 && spec.kind === "premolar")
    return [
      { rx: nw * 0.8, rz: nd * 0.45, o: [0, spec.d * 0.18] as [number, number], s: [0.2, 0.6] as [number, number] },
      { rx: nw * 0.8, rz: nd * 0.45, o: [0, -spec.d * 0.18] as [number, number], s: [0.2, -0.6] as [number, number] },
    ];
  if (spec.roots === 2)
    return [
      { rx: nw * 0.42, rz: nd * 0.85, o: [-spec.w * 0.22, 0] as [number, number], s: [-0.8, 0] as [number, number] },
      { rx: nw * 0.42, rz: nd * 0.85, o: [spec.w * 0.22, 0] as [number, number], s: [1.4, 0] as [number, number] },
    ];
  return [
    { rx: nw * 0.45, rz: nd * 0.4, o: [-spec.w * 0.2, spec.d * 0.17] as [number, number], s: [-1.2, 0.8] as [number, number] },
    { rx: nw * 0.45, rz: nd * 0.4, o: [spec.w * 0.2, spec.d * 0.17] as [number, number], s: [1.2, 0.8] as [number, number] },
    { rx: nw * 0.6, rz: nd * 0.45, o: [0, -spec.d * 0.2] as [number, number], s: [0, -2.2] as [number, number] }, // radice palatale
  ];
}

export function rootsGeometry(spec: ToothSpec) {
  const parts = rootLayout(spec).map((r) =>
    rootGeometry(spec.rootL * (spec.roots === 3 && r.o[1] < 0 ? 1.05 : 1), r.rx, r.rz, r.o, r.s),
  );
  if (parts.length === 1) return parts[0];
  // tronco radicolare comune dei denti pluriradicolati
  parts.push(trunkGeometry(spec));
  return mergeGeometries(parts)!;
}

function trunkGeometry(spec: ToothSpec, seg = 40, rings = 8) {
  const positions: number[] = [];
  const index: number[] = [];
  const a0 = (spec.w / 2) * 0.74;
  const b0 = (spec.d / 2) * 0.76;
  const H = spec.rootL * 0.3;
  for (let r = 0; r <= rings; r++) {
    const v = r / rings;
    const y = 1 - v * (H + 1);
    const k = 1 - 0.22 * v;
    for (let i = 0; i < seg; i++) {
      const th = (i / seg) * Math.PI * 2;
      const [x, z] = superEllipse(th, a0 * k, b0 * k, 2.4);
      positions.push(x, y, z);
    }
  }
  for (let r = 0; r < rings; r++)
    for (let i = 0; i < seg; i++) {
      const p0 = r * seg + i;
      const p1 = r * seg + ((i + 1) % seg);
      const q0 = (r + 1) * seg + i;
      const q1 = (r + 1) * seg + ((i + 1) % seg);
      index.push(p0, p1, q0, p1, q1, q0);
    }
  const c = positions.length / 3;
  positions.push(0, -H - 0.2, 0);
  const last = rings * seg;
  for (let i = 0; i < seg; i++) index.push(last + i, last + ((i + 1) % seg), c);
  const g = new THREE.BufferGeometry();
  g.setAttribute("position", new THREE.Float32BufferAttribute(positions, 3));
  g.setIndex(index);
  g.computeVertexNormals();
  return g;
}

/** Polpa: camera pulpare + canali radicolari. */
export function pulpGeometry(spec: ToothSpec) {
  const chamber = crownGeometry(spec, { scale: 0.27, hScale: 0.5, seg: 32, rings: 10 });
  chamber.translate(0, 0.2, 0);
  const canals = rootLayout(spec, 0.26).map((r) => rootGeometry(spec.rootL * 0.96, r.rx, r.rz, r.o, r.s, 16, 14));
  return mergeGeometries([chamber, ...canals])!;
}

export type ToothGeometries = {
  enamel: THREE.BufferGeometry;
  dentin: THREE.BufferGeometry;
  pulp: THREE.BufferGeometry;
  roots: THREE.BufferGeometry;
};

const cache = new Map<string, ToothGeometries>();
export function toothGeometries(spec: ToothSpec): ToothGeometries {
  const key = JSON.stringify(spec);
  const hit = cache.get(key);
  if (hit) return hit;
  const g = {
    enamel: crownGeometry(spec),
    dentin: crownGeometry(spec, { scale: 0.8, hScale: 0.86 }),
    pulp: pulpGeometry(spec),
    roots: rootsGeometry(spec),
  };
  g.dentin.translate(0, 0.3, 0);
  cache.set(key, g);
  return g;
}

/** Moncone preparato per corona (dente limato). */
export function stumpGeometry(spec: ToothSpec) {
  const g = crownGeometry({ ...spec, kind: spec.kind === "molar" ? "premolar" : spec.kind }, { scale: 0.72, hScale: 0.7 });
  return g;
}

/** Impianto in titanio: corpo conico con filettatura elicoidale. */
export function implantGeometry(len = 11, r = 2.1) {
  const profile: THREE.Vector2[] = [];
  profile.push(new THREE.Vector2(0, -len));
  for (let i = 0; i <= 20; i++) {
    const t = i / 20;
    const y = -len + t * len;
    const rr = r * (0.55 + 0.45 * smooth(0, 0.35, t));
    profile.push(new THREE.Vector2(rr * 0.85, y));
  }
  profile.push(new THREE.Vector2(r * 1.02, 0), new THREE.Vector2(r * 0.7, 0.6), new THREE.Vector2(0, 0.6));
  const body = new THREE.LatheGeometry(profile, 48);
  // filettatura
  const turns = 9;
  const pts: THREE.Vector3[] = [];
  for (let i = 0; i <= turns * 40; i++) {
    const t = i / (turns * 40);
    const y = -len * 0.95 + t * len * 0.88;
    const tt = (y + len) / len;
    const rr = r * (0.55 + 0.45 * smooth(0, 0.35, tt)) * 0.88;
    const ang = t * turns * Math.PI * 2;
    pts.push(new THREE.Vector3(Math.cos(ang) * rr, y, Math.sin(ang) * rr));
  }
  const thread = new THREE.TubeGeometry(new THREE.CatmullRomCurve3(pts), turns * 40, 0.22, 6, false);
  return mergeGeometries([body.toNonIndexed(), thread.toNonIndexed()])!;
}

/** Moncone protesico (abutment). */
export function abutmentGeometry(h = 5, r = 1.9) {
  const p = [
    new THREE.Vector2(0, 0),
    new THREE.Vector2(r * 0.95, 0),
    new THREE.Vector2(r * 1.15, 0.9),
    new THREE.Vector2(r * 0.95, 1.4),
    new THREE.Vector2(r * 0.75, h),
    new THREE.Vector2(0, h + 0.3),
  ];
  return new THREE.LatheGeometry(p, 40);
}

/** Faccetta: guscio sottile della sola faccia vestibolare della corona. */
export function veneerGeometry(spec: ToothSpec) {
  const g = crownGeometry(spec, { scale: 1.035, hScale: 1.01 });
  const pos = g.attributes.position as THREE.BufferAttribute;
  const keep: number[] = [];
  const idx = g.index!;
  for (let i = 0; i < idx.count; i += 3) {
    const a = idx.getX(i);
    const b = idx.getX(i + 1);
    const c = idx.getX(i + 2);
    const zc = (pos.getZ(a) + pos.getZ(b) + pos.getZ(c)) / 3;
    const yc = (pos.getY(a) + pos.getY(b) + pos.getY(c)) / 3;
    if (zc > -spec.d * 0.02 && yc > spec.crownH * 0.08) keep.push(a, b, c);
  }
  g.setIndex(keep);
  g.computeVertexNormals();
  return g;
}

/** Curva dell'arcata (piano XZ), +z verso l'osservatore. */
export function archCurve(lower = false) {
  const k = lower ? 0.9 : 1;
  const half = [
    [0, 26],
    [10, 23.2],
    [17.2, 17.5],
    [21.6, 8.6],
    [24.4, -1.8],
    [26.4, -13],
    [27.6, -26],
  ];
  const pts = [...half.slice(1).reverse().map(([x, z]) => new THREE.Vector3(-x * k, 0, z * k - (lower ? 1.5 : 0))), ...half.map(([x, z]) => new THREE.Vector3(x * k, 0, z * k - (lower ? 1.5 : 0)))];
  // rimuove il punto centrale duplicato
  pts.splice(half.length - 1, 1);
  return new THREE.CatmullRomCurve3(pts, false, "centripetal");
}

export type PlacedTooth = {
  fdi: number;
  spec: ToothSpec;
  upper: boolean;
  position: THREE.Vector3;
  quaternion: THREE.Quaternion;
  tangent: THREE.Vector3;
  outward: THREE.Vector3;
  arcU: number;
};

/** Posiziona i 32 denti lungo le arcate con numerazione FDI. */
export function layoutArch(gap = 3): PlacedTooth[] {
  const out: PlacedTooth[] = [];
  for (const upper of [true, false]) {
    const curve = archCurve(!upper);
    const L = curve.getLength();
    const specs = upper ? UPPER : LOWER;
    const total = specs.reduce((s, t) => s + t.w, 0);
    const fit = Math.min(1, (L / 2) * 0.985 / total);
    for (const side of [-1, 1]) {
      let s = 0;
      specs.forEach((spec, i) => {
        const center = (s + (spec.w * fit) / 2) / L;
        s += spec.w * fit;
        const u = 0.5 + side * center;
        const p = curve.getPointAt(u);
        const tan = curve.getTangentAt(u).normalize();
        const outward = new THREE.Vector3(tan.z, 0, -tan.x).normalize();
        if (outward.dot(new THREE.Vector3(p.x, 0, p.z + 5)) < 0) outward.negate();
        // assi: x = tangente (mesio-distale), z = esterno, y = su
        const x = tan.clone();
        const z = outward.clone();
        const y = new THREE.Vector3().crossVectors(z, x).normalize();
        const m = new THREE.Matrix4().makeBasis(x, y, z);
        const q = new THREE.Quaternion().setFromRotationMatrix(m);
        // inclinazione vestibolare degli anteriori
        const tilt = (i < 3 ? 0.18 : i < 5 ? 0.08 : 0.02) * (upper ? 1 : 0.6);
        q.multiply(new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(1, 0, 0), tilt));
        // arcata superiore: ribaltata attorno all'asse vestibolare, così la faccia vestibolare resta all'esterno
        if (upper) q.premultiply(new THREE.Quaternion().setFromAxisAngle(outward, Math.PI));
        // curva di Spee: i posteriori leggermente più alti/bassi
        const spee = Math.pow(i / 7, 2) * 1.2;
        // il colletto è a distanza (metà apertura + altezza corona) dal piano occlusale
        const pos = new THREE.Vector3(p.x, upper ? gap / 2 + spec.crownH + spee * 0.4 : -gap / 2 - spec.crownH - spee * 0.2, p.z);
        // quadrante FDI: 1 sup. dx paziente (x<0), 2 sup. sx, 3 inf. sx, 4 inf. dx
        const quadrant = upper ? (side < 0 ? 1 : 2) : side < 0 ? 4 : 3;
        out.push({ fdi: quadrant * 10 + (i + 1), spec, upper, position: pos, quaternion: q, tangent: tan, outward, arcU: u });
      });
    }
  }
  return out;
}

/** Gengiva come guscio ellittico lungo l'arcata, con papille interdentali. */

export function gumGeometry(upper: boolean, teeth: PlacedTooth[], gap = 3, recession = 0) {
  const curve = archCurve(!upper);
  const L = curve.getLength();
  const N = 240;
  const M = 24;
  const positions: number[] = [];
  const index: number[] = [];
  const own = teeth.filter((t) => t.upper === upper);
  const sgn = upper ? 1 : -1;
  for (let i = 0; i <= N; i++) {
    const u = 0.012 + (i / N) * 0.976;
    const p = curve.getPointAt(u);
    const tan = curve.getTangentAt(u);
    const outw = new THREE.Vector3(tan.z, 0, -tan.x).normalize();
    if (outw.dot(new THREE.Vector3(p.x, 0, p.z + 5)) < 0) outw.negate();
    let best = 1;
    let near: PlacedTooth | undefined;
    // valori medi pesati (transizioni morbide tra denti di dimensioni diverse)
    let wsum = 0;
    let dAvg = 0;
    let hAvg = 0;
    let sAvg = 0;
    for (const t of own) {
      const dd = Math.abs(t.arcU - u);
      if (dd < best) {
        best = dd;
        near = t;
      }
      const wgt = Math.exp(-(((dd * L) / 4) ** 2));
      wsum += wgt;
      dAvg += wgt * t.spec.d;
      hAvg += wgt * t.spec.crownH;
      sAvg += wgt * Math.pow(((t.fdi % 10) - 1) / 7, 2) * 1.2 * (upper ? 0.4 : 0.2);
    }
    if (wsum > 0) {
      dAvg /= wsum;
      hAvg /= wsum;
      sAvg /= wsum;
    }
    const halfW = near ? near.spec.w / 2 / L : 0.01;
    const inter = Math.min(1, best / halfW);
    const papilla = Math.pow(inter, 2.5) * 2.4;
    const depth = (wsum > 0 ? dAvg / 2 : 4) + 1.6;
    const neck = (wsum > 0 ? dAvg / 2 : 4) * 0.8 + 0.25;
    const edge = sgn * (gap / 2 + sAvg + (wsum > 0 ? hAvg : 8) - 0.7 + recession - papilla);
    for (let j = 0; j <= M; j++) {
      const a = (j / M) * Math.PI;
      const c = Math.cos(a);
      // sezione a "U" (superellisse): resta larga in alto e contiene le radici
      // il margine abbraccia il colletto, poi il tessuto si ispessisce verso l'alto (sezione a "U")
      const t = Math.pow(Math.sin(a), 0.8);
      const thick = neck + (depth - neck) * smooth(0, 0.3, t);
      const across = Math.sign(c || 1) * Math.max(Math.pow(Math.abs(c), 0.35), 0.0) * thick;
      const y = edge + sgn * (upper ? 18.5 : 16.5) * t;
      positions.push(p.x + outw.x * across, y, p.z + outw.z * across);
    }
  }
  for (let i = 0; i < N; i++)
    for (let j = 0; j < M; j++) {
      const a = i * (M + 1) + j;
      const b = a + M + 1;
      if (upper) index.push(a, b, a + 1, a + 1, b, b + 1);
      else index.push(a, a + 1, b, a + 1, b + 1, b);
    }
  const g = new THREE.BufferGeometry();
  g.setAttribute("position", new THREE.Float32BufferAttribute(positions, 3));
  g.setIndex(index);
  g.computeVertexNormals();
  return g;
}

export function toothName(fdi: number) {
  const q = Math.floor(fdi / 10);
  const n = fdi % 10;
  const names = ["", "Incisivo centrale", "Incisivo laterale", "Canino", "Primo premolare", "Secondo premolare", "Primo molare", "Secondo molare", "Terzo molare (dente del giudizio)"];
  const arch = q <= 2 ? "superiore" : "inferiore";
  const side = q === 1 || q === 4 ? "destro" : "sinistro";
  return `${names[n]} ${arch} ${side}`;
}

export function toothFacts(spec: ToothSpec, fdi: number) {
  const n = fdi % 10;
  const role: Record<ToothKind, string> = {
    incisor: "Taglia il cibo e ha un ruolo importante nell'estetica del sorriso e nella pronuncia.",
    lateral: "Collabora con l'incisivo centrale nel taglio del cibo e nell'armonia del sorriso.",
    canine: "Il dente con la radice più lunga: guida i movimenti laterali della mandibola e lacera il cibo.",
    premolar: "Elemento di transizione: tritura il cibo con le sue cuspidi.",
    molar: "Il principale dente masticatorio, con ampia superficie occlusale e più radici.",
  };
  return {
    role: role[spec.kind],
    roots: spec.roots === 1 ? "1 radice" : `${spec.roots} radici (dato medio, varia da persona a persona)`,
    size: `Corona ~${spec.crownH} mm · radice ~${spec.rootL} mm`,
    note: n === 8 ? "Può non erompere del tutto o restare incluso nell'osso." : spec.kind === "molar" ? "Solchi profondi: zona frequente di carie, proteggibile con sigillature." : "",
  };
}
