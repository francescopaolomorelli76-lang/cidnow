"use client";
import { useMemo, useRef, useEffect } from "react";
import * as THREE from "three";
import { useFrame, useThree } from "@react-three/fiber";
import { Html, OrbitControls } from "@react-three/drei";
import type { OrbitControls as OrbitControlsImpl } from "three-stdlib";
import { layoutArch, gumGeometry, toothGeometries, veneerGeometry, crownGeometry, type PlacedTooth } from "./geometry";
import { Tooth, StudioLights, COLORS, Implant, Abutment, type ToothVisual } from "./models";

export type Pathology = null | "caries" | "pulpitis" | "abscess" | "gingivitis" | "perio" | "wisdom";
export type Demo = null | "implant" | "veneer" | "aligner" | "whitening" | "endo" | "crown";

export type ArchState = {
  selected: number | null;
  hovered: number | null;
  section: boolean;
  xray: boolean;
  numbers: boolean;
  gap: number;
  pathology: Pathology;
  demo: Demo;
  demoKey: number; // cambia per riavviare la demo
  resetKey: number;
};

const DEMO_DURATION = 7;
const ease = (t: number) => (t <= 0 ? 0 : t >= 1 ? 1 : t * t * (3 - 2 * t));
const seg = (t: number, a: number, b: number) => ease((t - a) / (b - a));

/** Dente bersaglio predefinito per ogni demo/patologia. */
export function defaultTarget(kind: Demo | Pathology): number | null {
  switch (kind) {
    case "implant":
      return 36;
    case "crown":
    case "endo":
    case "pulpitis":
    case "abscess":
      return 46;
    case "caries":
      return 36;
    case "wisdom":
      return 38;
    default:
      return null;
  }
}

const VENEER_TEETH = [13, 12, 11, 21, 22, 23];

export function ArchScene({ state, onSelect, onHover, dark = false }: { state: ArchState; onSelect: (fdi: number | null) => void; onHover: (fdi: number | null) => void; dark?: boolean }) {
  const teeth = useMemo(() => layoutArch(state.gap), [state.gap]);
  const recession = state.pathology === "perio" ? 3.4 : 0;
  const gumUpper = useMemo(() => gumGeometry(true, teeth, state.gap, 0), [teeth, state.gap]);
  const gumLower = useMemo(() => gumGeometry(false, teeth, state.gap, recession), [teeth, state.gap, recession]);
  const clock = useRef({ t: 1, start: 0 });
  const controls = useRef<OrbitControlsImpl>(null);
  const { camera } = useThree();
  const focus = useRef(new THREE.Vector3(0, 0, 0));
  const camGoal = useRef<THREE.Vector3 | null>(null);

  const target = state.selected ?? defaultTarget(state.demo ?? state.pathology);
  const targetTooth = teeth.find((t) => t.fdi === target) ?? null;

  // riavvio demo
  useEffect(() => {
    clock.current = { t: state.demo ? 0 : 1, start: performance.now() };
  }, [state.demo, state.demoKey]);

  // focus camera
  useEffect(() => {
    if (targetTooth && (state.section || state.demo || state.pathology || state.selected)) {
      const p = targetTooth.position.clone();
      // la posizione è il colletto: il centro della corona è verso il piano occlusale
      const up = targetTooth.upper ? -1 : 1;
      const root = state.demo === "implant" || state.demo === "endo" || state.pathology === "abscess" || state.section;
      p.y += up * (root ? -2 : targetTooth.spec.crownH * 0.45);
      focus.current.copy(p);
      const dir = targetTooth.outward.clone().multiplyScalar(state.section ? 40 : 60);
      // vista vestibolare leggermente dall'alto (inferiori) o dal basso (superiori), per vedere anche la superficie occlusale
      camGoal.current = p.clone().add(dir).add(new THREE.Vector3(0, up * (state.pathology === "caries" ? 34 : 22), 0));
    } else {
      focus.current.set(0, 0, 0);
      camGoal.current = null;
    }
  }, [targetTooth, state.section, state.demo, state.pathology, state.selected]);

  useEffect(() => {
    focus.current.set(0, 0, 0);
    camGoal.current = new THREE.Vector3(0, 22, 92);
  }, [state.resetKey]);

  useFrame((_, dt) => {
    if (state.demo && clock.current.t < 1) clock.current.t = Math.min(1, clock.current.t + dt / DEMO_DURATION);
    const c = controls.current;
    if (c) {
      c.target.lerp(focus.current, 1 - Math.pow(0.002, dt));
      if (camGoal.current) {
        camera.position.lerp(camGoal.current, 1 - Math.pow(0.02, dt));
        if (camera.position.distanceTo(camGoal.current) < 0.5) camGoal.current = null;
      }
      c.update();
    }
  });

  const sectionPlane = useMemo(() => new THREE.Plane(), []);

  const whitening = state.demo === "whitening";
  const veneer = state.demo === "veneer";
  const aligner = state.demo === "aligner";
  const gumOpacity = state.xray || state.demo === "implant" || state.pathology === "abscess" ? 0.32 : 1;
  const gumColor = state.pathology === "gingivitis" ? COLORS.gumInflamed : COLORS.gum;

  return (
    <>
      <StudioLights dark={dark} />
      <OrbitControls
        ref={controls}
        enablePan={false}
        enableDamping
        dampingFactor={0.08}
        minDistance={18}
        maxDistance={170}
        rotateSpeed={0.7}
        zoomSpeed={0.8}
        onStart={() => (camGoal.current = null)}
      />
      <group onPointerMissed={() => onSelect(null)}>
        <Gum geometry={gumUpper} color={COLORS.gum} opacity={gumOpacity} />
        <Gum geometry={gumLower} color={gumColor} opacity={gumOpacity} />
        {teeth.map((t) => (
          <ArchTooth
            key={`${t.fdi}-${t.fdi === target ? `${state.demo}-${state.pathology}` : ""}`}
            t={t}
            state={state}
            isTarget={t.fdi === target}
            clock={clock}
            sectionPlane={sectionPlane}
            onSelect={onSelect}
            onHover={onHover}
            whitening={whitening}
            veneer={veneer && VENEER_TEETH.includes(t.fdi)}
            aligner={aligner}
          />
        ))}
        {state.demo === "implant" && targetTooth && <ImplantDemo t={targetTooth} clock={clock} />}
        {state.demo === "crown" && targetTooth && <CrownDemo t={targetTooth} clock={clock} />}
        {state.pathology === "perio" && <Tartar teeth={teeth} />}
      </group>
    </>
  );
}

function Gum({ geometry, color, opacity }: { geometry: THREE.BufferGeometry; color: THREE.Color; opacity: number }) {
  const mat = useMemo(
    () =>
      new THREE.MeshPhysicalMaterial({
        color: color.clone(),
        roughness: 0.38,
        clearcoat: 0.7,
        clearcoatRoughness: 0.25,
        sheen: 0.6,
        sheenColor: new THREE.Color("#ffd5da"),
        side: THREE.DoubleSide,
      }),
    [color],
  );
  useEffect(() => {
    mat.transparent = opacity < 1;
    mat.opacity = opacity;
    mat.depthWrite = opacity >= 1;
    mat.needsUpdate = true;
  }, [opacity, mat]);
  return <mesh geometry={geometry} material={mat} renderOrder={3} />;
}

// disallineamenti iniziali per la demo degli allineatori (deterministici)
function misalign(fdi: number) {
  const n = fdi % 10;
  if (n > 4) return { rot: 0, dz: 0, dx: 0 };
  const s = Math.sin(fdi * 12.9898) * 43758.5453;
  const r = s - Math.floor(s);
  return { rot: (r - 0.5) * 0.7, dz: (r - 0.5) * 2.6, dx: (r - 0.5) * 0.8 };
}

function ArchTooth({
  t,
  state,
  isTarget,
  clock,
  sectionPlane,
  onSelect,
  onHover,
  whitening,
  veneer,
  aligner,
}: {
  t: PlacedTooth;
  state: ArchState;
  isTarget: boolean;
  clock: React.RefObject<{ t: number; start: number }>;
  sectionPlane: THREE.Plane;
  onSelect: (fdi: number | null) => void;
  onHover: (fdi: number | null) => void;
  whitening: boolean;
  veneer: boolean;
  aligner: boolean;
}) {
  const selected = state.selected === t.fdi;
  const hovered = state.hovered === t.fdi;
  const wantsSection = isTarget && (state.section || state.demo === "endo" || state.pathology === "pulpitis");
  const plane = useMemo(() => {
    if (!wantsSection) return null;
    const p = new THREE.Plane();
    const n = t.outward.clone().negate();
    p.setFromNormalAndCoplanarPoint(n, t.position.clone().add(t.outward.clone().multiplyScalar(-0.2)));
    return p;
  }, [wantsSection, t]);
  void sectionPlane;

  const wisdom = state.pathology === "wisdom" && t.fdi === 38;
  const visual: ToothVisual = {
    highlight: selected ? 1 : hovered ? 0.45 : 0,
    section: plane,
    xray: state.xray && !plane,
    showInner: Boolean(plane) || state.xray || (isTarget && state.pathology === "abscess"),
  };

  const mis = misalign(t.fdi);
  const vGeo = useMemo(() => (veneer ? veneerGeometry(t.spec) : null), [veneer, t.spec]);
  const aGeo = useMemo(() => {
    if (!aligner) return null;
    const g = crownGeometry(t.spec, { scale: 1.09, hScale: 1.06, seg: 40, rings: 12 });
    return g;
  }, [aligner, t.spec]);
  const veneerMat = useMemo(() => new THREE.MeshPhysicalMaterial({ color: "#fbfaf7", roughness: 0.12, clearcoat: 1, transparent: true, opacity: 0 }), []);
  const alignerMat = useMemo(
    () => new THREE.MeshPhysicalMaterial({ color: "#e8f4ff", roughness: 0.05, metalness: 0, clearcoat: 1, transparent: true, opacity: 0, depthWrite: false }),
    [],
  );
  const veneerRef = useRef<THREE.Mesh>(null);
  const abscessRef = useRef<THREE.Mesh>(null);
  const baseQ = t.quaternion;
  const pos = useMemo(() => {
    const p = t.position.clone();
    if (wisdom) p.y -= 4.5;
    return p;
  }, [t.position, wisdom]);
  const quat = useMemo(() => {
    if (!wisdom) return baseQ;
    return baseQ.clone().multiply(new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 0, 1), 0.85));
  }, [baseQ, wisdom]);

  const frame = (m: ReturnType<typeof import("./models").useToothMaterials>, g: THREE.Group) => {
    const k = clock.current?.t ?? 1;
    // sbiancamento / faccette: colore smalto
    if (whitening) m.enamel.color.copy(COLORS.enamelYellow).lerp(COLORS.enamel, seg(k, 0.15, 0.9));
    else if (veneer) m.enamel.color.copy(COLORS.enamelYellow);
    else if (state.demo === "aligner" || !state.demo) m.enamel.color.copy(COLORS.enamel);
    // impianto: il dente scompare
    if (state.demo === "implant" && isTarget) {
      const o = 1 - seg(k, 0, 0.15);
      g.visible = o > 0.01;
      m.enamel.transparent = m.root.transparent = true;
      m.enamel.opacity = m.root.opacity = o;
    } else if (!g.visible) g.visible = true;
    // corona: dente preparato (moncone)
    const en = g.getObjectByName("enamel");
    if (en) {
      if (state.demo === "crown" && isTarget) {
        const s = 1 - 0.3 * seg(k, 0.05, 0.35);
        en.scale.set(s, 1 - 0.32 * seg(k, 0.05, 0.35), s);
        m.enamel.color.copy(COLORS.enamel).lerp(COLORS.dentin, seg(k, 0.05, 0.35));
      } else en.scale.set(1, 1, 1);
    }
    // endodonzia / pulpite
    if (isTarget && state.demo === "endo") {
      m.pulp.color.copy(COLORS.pulp).lerp(COLORS.gutta, seg(k, 0.35, 0.95));
      m.pulp.emissiveIntensity = k < 0.35 ? 0.4 + 0.3 * Math.sin(performance.now() / 180) : 0;
    } else if (isTarget && state.pathology === "pulpitis") {
      m.pulp.color.copy(COLORS.pulp);
      m.pulp.emissiveIntensity = 0.5 + 0.4 * Math.sin(performance.now() / 200);
    } else {
      m.pulp.color.copy(COLORS.pulp);
      m.pulp.emissiveIntensity = 0;
    }
    // allineatori: denti che si riallineano
    if (aligner) {
      const a = 1 - seg(k, 0.3, 1);
      g.position.copy(pos).add(t.tangent.clone().multiplyScalar(mis.dx * a)).add(t.outward.clone().multiplyScalar(mis.dz * a));
      g.quaternion.copy(quat).multiply(new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 1, 0), mis.rot * a));
      alignerMat.opacity = 0.32 * seg(k, 0.0, 0.25);
    } else {
      g.position.copy(pos);
      g.quaternion.copy(quat);
    }
    if (veneerRef.current) {
      const i = VENEER_TEETH.indexOf(t.fdi);
      const p = seg(k, 0.15 + i * 0.1, 0.45 + i * 0.1);
      veneerRef.current.position.set(0, 0, (1 - p) * 9);
      veneerMat.opacity = p;
    }
    if (abscessRef.current) {
      const s = 1 + 0.12 * Math.sin(performance.now() / 260);
      abscessRef.current.scale.setScalar(s);
    }
  };

  return (
    <Tooth
      spec={t.spec}
      position={pos}
      quaternion={quat}
      visual={visual}
      frame={frame}
      onPointerDown={(e) => {
        e.stopPropagation();
        onSelect(t.fdi);
      }}
      onPointerOver={(e) => {
        e.stopPropagation();
        onHover(t.fdi);
        document.body.style.cursor = "pointer";
      }}
      onPointerOut={() => {
        onHover(null);
        document.body.style.cursor = "";
      }}
    >
      {vGeo && <mesh ref={veneerRef} geometry={vGeo} material={veneerMat} renderOrder={4} />}
      {aGeo && <mesh geometry={aGeo} material={alignerMat} renderOrder={5} />}
      {isTarget && state.pathology === "caries" && <CariesSpots spec={t.spec} />}
      {isTarget && state.pathology === "abscess" && (
        <mesh ref={abscessRef} position={[0, -t.spec.rootL - 0.5, 0]} renderOrder={6}>
          <sphereGeometry args={[2.6, 24, 16]} />
          <meshStandardMaterial color="#e11d48" emissive="#be123c" emissiveIntensity={0.8} transparent opacity={0.7} />
        </mesh>
      )}
      {/* sempre montato (smontare decine di Html insieme genera avvisi in React 19): si nasconde via CSS */}
      <Html position={[0, t.spec.crownH + 2.5, 0]} center distanceFactor={60} zIndexRange={[10, 0]}>
        <span className={`tooth-badge${selected ? " is-active" : ""}`} style={state.numbers && !(isTarget && (state.pathology || state.demo)) ? undefined : { display: "none" }}>
          {t.fdi}
        </span>
      </Html>
      {plane && (
        <>
          <Label pos={[0, t.spec.crownH * 0.85, 0]} text="Smalto" />
          <Label pos={[0, t.spec.crownH * 0.45, 0]} text="Dentina" />
          <Label pos={[0, t.spec.crownH * 0.12, 0]} text="Polpa" />
          <Label pos={[0, -t.spec.rootL * 0.55, 0]} text="Radice" />
        </>
      )}
    </Tooth>
  );
}

function Label({ pos, text }: { pos: [number, number, number]; text: string }) {
  return (
    <Html position={pos} distanceFactor={50} zIndexRange={[20, 0]} style={{ pointerEvents: "none" }}>
      <span className="scene-label">{text}</span>
    </Html>
  );
}

function CariesSpots({ spec }: { spec: PlacedTooth["spec"] }) {
  const mat = useMemo(() => new THREE.MeshStandardMaterial({ color: COLORS.caries, roughness: 0.9 }), []);
  const spots: [number, number, number, number][] = [
    // solco centrale, fossetta distale e fossetta vestibolare (sedi tipiche nei molari)
    [0.1, spec.crownH + 1.25, 0.2, 1.5],
    [-1.8, spec.crownH + 1.15, -0.9, 1],
    [0.2, spec.crownH * 0.6, (spec.d / 2) * 0.98, 0.85],
  ];
  return (
    <>
      {spots.map(([x, y, z, r], i) => (
        <mesh key={i} position={[x, y, z]} scale={i === 2 ? [1, 1.2, 0.5] : [1, 0.55, 1]} material={mat}>
          <sphereGeometry args={[r, 16, 12]} />
        </mesh>
      ))}
    </>
  );
}

function Tartar({ teeth }: { teeth: PlacedTooth[] }) {
  const mat = useMemo(() => new THREE.MeshStandardMaterial({ color: "#d8c27a", roughness: 1 }), []);
  const lower = teeth.filter((t) => !t.upper && t.fdi % 10 <= 4);
  return (
    <>
      {lower.map((t) => {
        const p = t.position.clone().add(t.outward.clone().multiplyScalar(-t.spec.d * 0.3));
        p.y += 0.4;
        return (
          <mesh key={t.fdi} position={p} scale={[t.spec.w * 0.35, 0.7, 1.2]} material={mat}>
            <sphereGeometry args={[1, 14, 10]} />
          </mesh>
        );
      })}
    </>
  );
}

function ImplantDemo({ t, clock }: { t: PlacedTooth; clock: React.RefObject<{ t: number; start: number }> }) {
  const imp = useRef<THREE.Group>(null);
  const abut = useRef<THREE.Group>(null);
  const crown = useRef<THREE.Group>(null);
  const crownSpec = t.spec;
  useFrame(() => {
    const k = clock.current?.t ?? 1;
    const a = seg(k, 0.15, 0.55);
    if (imp.current) {
      imp.current.visible = k > 0.12;
      imp.current.position.y = -1 + (1 - a) * 16;
      imp.current.rotation.y = (1 - a) * Math.PI * 6;
    }
    const b = seg(k, 0.55, 0.7);
    if (abut.current) {
      abut.current.visible = k > 0.53;
      abut.current.position.y = -1.2 + (1 - b) * 9;
    }
    const c = seg(k, 0.7, 1);
    if (crown.current) {
      crown.current.visible = k > 0.68;
      crown.current.position.y = 0 + (1 - c) * 12;
    }
  });
  return (
    <group position={t.position} quaternion={t.quaternion}>
      <group ref={imp}>
        <Implant len={11} radius={2.2} />
      </group>
      <group ref={abut}>
        <Abutment />
      </group>
      <group ref={crown}>
        <Tooth spec={crownSpec} visual={{ crownOnly: true, enamelColor: new THREE.Color("#fdfcf8") }} />
      </group>
    </group>
  );
}

function CrownDemo({ t, clock }: { t: PlacedTooth; clock: React.RefObject<{ t: number; start: number }> }) {
  const crown = useRef<THREE.Group>(null);
  const geo = useMemo(() => toothGeometries(t.spec), [t.spec]);
  const mat = useMemo(() => new THREE.MeshPhysicalMaterial({ color: "#fdfbf5", roughness: 0.15, clearcoat: 1, transparent: true, opacity: 0 }), []);
  useFrame(() => {
    const k = clock.current?.t ?? 1;
    const c = seg(k, 0.4, 1);
    if (crown.current) {
      crown.current.position.y = (1 - c) * 12;
      mat.opacity = Math.min(1, c * 2);
    }
  });
  return (
    <group position={t.position} quaternion={t.quaternion}>
      <group ref={crown} scale={1.03}>
        <mesh geometry={geo.enamel} material={mat} />
      </group>
    </group>
  );
}
