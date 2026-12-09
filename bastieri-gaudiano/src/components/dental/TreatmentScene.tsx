"use client";
import { useMemo, useRef } from "react";
import * as THREE from "three";
import { Canvas, useFrame } from "@react-three/fiber";
import { OrbitControls, Html } from "@react-three/drei";
import type { ModelVariant } from "@/lib/treatments";
import { UPPER, LOWER, crownGeometry, veneerGeometry, stumpGeometry, toothGeometries, type ToothSpec } from "./geometry";
import { Tooth, StudioLights, COLORS, Implant, Abutment, BoneBlock, GumBand, FloorShadow, useToothMaterials, FullArches } from "./models";

const M1 = LOWER[5];
const M2 = LOWER[6];
const M3 = LOWER[7];
const PM2 = LOWER[4];
const UI1 = UPPER[0];
const UI2 = UPPER[1];
const UC = UPPER[2];

const ease = (t: number) => (t <= 0 ? 0 : t >= 1 ? 1 : t * t * (3 - 2 * t));
const seg = (t: number, a: number, b: number) => ease((t - a) / (b - a));

/** Orologio ciclico condiviso: ritorna 0..1 con pausa finale. */
function useLoop(period = 6, still = false) {
  const t = useRef(still ? 1 : 0);
  useFrame((_, dt) => {
    if (still) return;
    t.current = (t.current + dt / period) % 1.25;
  });
  return t;
}

type SceneProps = { still?: boolean; labels?: boolean };

function Labels({ items }: { items: { p: [number, number, number]; t: string }[] }) {
  return (
    <>
      {items.map((l) => (
        <Html key={l.t} position={l.p} distanceFactor={42} style={{ pointerEvents: "none" }}>
          <span className="scene-label">{l.t}</span>
        </Html>
      ))}
    </>
  );
}

function sectionPlane(normal: [number, number, number] = [0, 0, -1], c = 0) {
  return new THREE.Plane(new THREE.Vector3(...normal), c);
}

function AnatomyScene({ labels }: SceneProps) {
  const plane = useMemo(() => sectionPlane(), []);
  return (
    <group position={[0, 2.5, 0]}>
      <Tooth spec={M1} visual={{ section: plane }} />
      {labels && (
        <Labels
          items={[
            { p: [5.8, 8, 0], t: "Smalto" },
            { p: [3.6, 4.2, 0], t: "Dentina" },
            { p: [0.4, 2.2, 0], t: "Polpa" },
            { p: [4.2, -9, 0], t: "Radice" },
            { p: [-1.5, -12.8, 0], t: "Canale radicolare" },
          ]}
        />
      )}
    </group>
  );
}

function ImplantScene({ still, labels }: SceneProps) {
  const t = useLoop(7, still);
  const imp = useRef<THREE.Group>(null);
  const ab = useRef<THREE.Group>(null);
  const cr = useRef<THREE.Group>(null);
  useFrame(() => {
    const k = t.current;
    if (imp.current) {
      imp.current.position.y = (1 - seg(k, 0, 0.4)) * 18;
      imp.current.rotation.y = (1 - seg(k, 0, 0.4)) * Math.PI * 5;
    }
    if (ab.current) ab.current.position.y = -0.6 + (1 - seg(k, 0.4, 0.6)) * 12;
    if (cr.current) cr.current.position.y = 0.6 + (1 - seg(k, 0.6, 0.9)) * 16;
  });
  return (
    <group position={[0, -1, 0]}>
      <BoneBlock w={36} h={22} d={14} y={-13} section />
      <GumBand w={36} d={15} y={0} teethX={[-11.5, 0, 11.8]} toothW={10} height={4} section />
      <group ref={imp}>
        <Implant len={11} radius={2.2} />
      </group>
      <group ref={ab}>
        <Abutment />
      </group>
      <group ref={cr}>
        <Tooth spec={M1} visual={{ crownOnly: true }} />
      </group>
      <Tooth spec={PM2} position={[-11.5, 0, 0]} />
      <Tooth spec={M2} position={[11.8, 0, 0]} />
      {labels && (
        <Labels
          items={[
            { p: [3.5, -6, 6], t: "Impianto in titanio" },
            { p: [3, 2.4, 6], t: "Moncone" },
            { p: [4, 9, 6], t: "Corona" },
          ]}
        />
      )}
    </group>
  );
}

function CrownScene({ still, labels }: SceneProps) {
  const t = useLoop(5.5, still);
  const cr = useRef<THREE.Group>(null);
  const stump = useMemo(() => stumpGeometry(M1), []);
  const geo = useMemo(() => toothGeometries(M1), []);
  const m = useToothMaterials();
  const crownMat = useMemo(() => new THREE.MeshPhysicalMaterial({ color: "#fbf9f2", roughness: 0.14, clearcoat: 1, sheen: 0.4 }), []);
  useFrame(() => {
    if (cr.current) cr.current.position.y = (1 - seg(t.current, 0.1, 0.75)) * 14;
  });
  return (
    <group position={[0, -2, 0]}>
      <mesh geometry={stump} material={m.dentin} />
      <mesh geometry={geo.roots} material={m.root} />
      <GumBand w={18} d={13} teethX={[0]} toothW={11} height={19} />
      <group ref={cr} scale={1.02}>
        <mesh geometry={geo.enamel} material={crownMat} />
      </group>
      {labels && <Labels items={[{ p: [5, 3, 5], t: "Moncone preparato" }, { p: [6, 11, 5], t: "Corona su misura" }]} />}
    </group>
  );
}

function ProsthesisScene({ still, labels }: SceneProps) {
  const t = useLoop(6, still);
  const br = useRef<THREE.Group>(null);
  const stumpA = useMemo(() => stumpGeometry(PM2), []);
  const stumpB = useMemo(() => stumpGeometry(M2), []);
  const gA = useMemo(() => toothGeometries(PM2), []);
  const gB = useMemo(() => toothGeometries(M2), []);
  const gM = useMemo(() => crownGeometry(M1), []);
  const m = useToothMaterials();
  const mat = useMemo(() => new THREE.MeshPhysicalMaterial({ color: "#fbf8f0", roughness: 0.16, clearcoat: 1 }), []);
  useFrame(() => {
    if (br.current) br.current.position.y = (1 - seg(t.current, 0.1, 0.8)) * 14;
  });
  return (
    <group position={[0, -2, 0]}>
      <GumBand w={40} d={13} teethX={[-9.5, 0.5, 11]} toothW={9} height={19} />
      <mesh geometry={stumpA} material={m.dentin} position={[-9.5, 0, 0]} />
      <mesh geometry={gA.roots} material={m.root} position={[-9.5, 0, 0]} />
      <mesh geometry={stumpB} material={m.dentin} position={[11, 0, 0]} />
      <mesh geometry={gB.roots} material={m.root} position={[11, 0, 0]} />
      <group ref={br}>
        <mesh geometry={gA.enamel} material={mat} position={[-9.5, 0, 0]} scale={1.02} />
        <mesh geometry={gM} material={mat} position={[0.5, 1.2, 0]} />
        <mesh geometry={gB.enamel} material={mat} position={[11, 0, 0]} scale={1.02} />
      </group>
      {labels && <Labels items={[{ p: [0, 14, 5], t: "Ponte su due pilastri" }]} />}
    </group>
  );
}

function VeneerScene({ still, labels }: SceneProps) {
  const t = useLoop(5.5, still);
  const v = useRef<THREE.Mesh>(null);
  const geo = useMemo(() => veneerGeometry(UI1), []);
  const mat = useMemo(() => new THREE.MeshPhysicalMaterial({ color: "#fdfcf9", roughness: 0.1, clearcoat: 1, transparent: true }), []);
  const teethColor = useRef<THREE.Color>(COLORS.enamelYellow.clone());
  useFrame(() => {
    const p = seg(t.current, 0.15, 0.75);
    if (v.current) v.current.position.z = (1 - p) * 10;
    mat.opacity = Math.max(0.15, p);
  });
  return (
    <group position={[2, -3, 0]} rotation={[0, -0.35, 0]}>
      <Tooth spec={UI1} visual={{ enamelColor: teethColor.current }}>
        <mesh ref={v} geometry={geo} material={mat} />
      </Tooth>
      <Tooth spec={UI2} position={[-8, -0.6, -1.6]} rotation={[0, 0.35, 0]} visual={{ enamelColor: teethColor.current }} />
      <GumBand w={24} d={9} teethX={[-8, 0]} toothW={8} height={19} />
      {labels && <Labels items={[{ p: [5, 10, 4], t: "Faccetta" }]} />}
    </group>
  );
}

function AlignerScene({ still, labels }: SceneProps) {
  const t = useLoop(6, still);
  const specs: ToothSpec[] = [UC, UI2, UI1, UI1, UI2, UC];
  const xs = [-17.5, -10.8, -4, 4, 10.8, 17.5];
  const offsets = [0.1, -0.35, 0.25, -0.2, 0.4, -0.15];
  const groups = useRef<(THREE.Group | null)[]>([]);
  const aMat = useMemo(() => new THREE.MeshPhysicalMaterial({ color: "#eaf6ff", roughness: 0.04, clearcoat: 1, transparent: true, opacity: 0.3, depthWrite: false }), []);
  const aGeos = useMemo(() => specs.map((s) => crownGeometry(s, { scale: 1.1, hScale: 1.06, seg: 40, rings: 12 })), []); // eslint-disable-line react-hooks/exhaustive-deps
  useFrame(() => {
    const k = 1 - seg(t.current, 0.2, 0.95);
    groups.current.forEach((g, i) => {
      if (!g) return;
      g.rotation.y = offsets[i] * k;
      g.position.z = Math.abs(xs[i]) * -0.18 + offsets[i] * 4 * k;
    });
    aMat.opacity = 0.12 + 0.25 * seg(t.current, 0, 0.2);
  });
  return (
    <group position={[0, -4, 0]}>
      {specs.map((s, i) => (
        <group key={i} ref={(el) => void (groups.current[i] = el)} position={[xs[i], 0, 0]}>
          <Tooth spec={s} rotation={[0, (xs[i] / 30) * -0.5, 0]}>
            <mesh geometry={aGeos[i]} material={aMat} renderOrder={5} />
          </Tooth>
        </group>
      ))}
      <GumBand w={44} d={9} teethX={xs} toothW={7} height={19} />
      {labels && <Labels items={[{ p: [0, 13.5, 4], t: "Allineatore trasparente" }]} />}
    </group>
  );
}

function EndoScene({ still, labels }: SceneProps) {
  const t = useLoop(6, still);
  const plane = useMemo(() => sectionPlane(), []);
  const frame = (m: ReturnType<typeof useToothMaterials>) => {
    const k = t.current;
    m.pulp.color.copy(COLORS.pulp).lerp(COLORS.gutta, seg(k, 0.35, 0.9));
    m.pulp.emissiveIntensity = k < 0.35 ? 0.35 + 0.3 * Math.sin(performance.now() / 180) : 0;
  };
  return (
    <group position={[0, 2.5, 0]}>
      <Tooth spec={M1} visual={{ section: plane }} frame={frame} />
      {labels && <Labels items={[{ p: [3, 2, 0], t: "Camera pulpare" }, { p: [-1, -12.5, 0], t: "Canali sigillati" }]} />}
    </group>
  );
}

function CariesScene({ still, labels }: SceneProps) {
  const t = useLoop(6, still);
  const plane = useMemo(() => sectionPlane(), []);
  const lesion = useRef<THREE.Mesh>(null);
  const lesionMat = useMemo(() => new THREE.MeshStandardMaterial({ color: COLORS.caries, roughness: 0.95, clippingPlanes: [plane], side: THREE.DoubleSide }), [plane]);
  useFrame(() => {
    const s = 0.45 + seg(t.current, 0, 0.8) * 0.55;
    if (lesion.current) lesion.current.scale.set(s * 0.95, s * 1.45, s * 0.95);
  });
  return (
    <group position={[0, 2.5, 0]}>
      <Tooth spec={M1} visual={{ section: plane }}>
        <mesh ref={lesion} position={[0.5, M1.crownH - 2.2, 0]} material={lesionMat}>
          <sphereGeometry args={[1.6, 20, 14]} />
        </mesh>
      </Tooth>
      {labels && <Labels items={[{ p: [3.5, 10.5, 0], t: "Carie" }, { p: [4, 4, 0], t: "Dentina" }]} />}
    </group>
  );
}

function PerioScene({ still, labels, gingivitis = false }: SceneProps & { gingivitis?: boolean }) {
  const t = useLoop(6.5, still);
  const gum = useRef<THREE.Group>(null);
  const bone = useRef<THREE.Group>(null);
  const tartar = useRef<THREE.Group>(null);
  useFrame(() => {
    const k = seg(t.current, 0.1, 0.85);
    if (gingivitis) {
      if (gum.current) gum.current.scale.setScalar(1 + 0.04 * Math.sin(performance.now() / 300));
      return;
    }
    if (gum.current) gum.current.position.y = -k * 3.6;
    if (bone.current) bone.current.position.y = -k * 4.2;
    if (tartar.current) tartar.current.scale.setScalar(0.4 + k * 0.8);
  });
  return (
    <group position={[0, -1, 0]}>
      <group ref={bone}>
        <BoneBlock w={30} h={20} d={12} y={-12.5} section />
      </group>
      <Tooth spec={LOWER[0]} position={[-3, 0, 0]} />
      <Tooth spec={LOWER[1]} position={[3.2, 0, 0]} />
      <Tooth spec={LOWER[2]} position={[-9.4, 0, -0.8]} rotation={[0, 0.3, 0]} />
      <Tooth spec={LOWER[2]} position={[9.6, 0, -0.8]} rotation={[0, -0.3, 0]} />
      <group ref={gum}>
        <GumBand w={30} d={10} teethX={[-9.4, -3, 3.2, 9.6]} toothW={6} height={gingivitis ? 9 : 5} color={gingivitis ? COLORS.gumInflamed : COLORS.gum} swelling={gingivitis ? 0.6 : 0} section={!gingivitis} />
      </group>
      {!gingivitis && (
        <group ref={tartar}>
          {[-3, 3.2].map((x) => (
            <mesh key={x} position={[x, 0.8, 2.6]} scale={[2.2, 0.8, 0.9]}>
              <sphereGeometry args={[1, 14, 10]} />
              <meshStandardMaterial color="#d6bf74" roughness={1} />
            </mesh>
          ))}
        </group>
      )}
      {labels && (
        <Labels
          items={
            gingivitis
              ? [{ p: [6, -1, 6], t: "Gengiva infiammata" }]
              : [
                  { p: [6, -2, 6], t: "Recessione gengivale" },
                  { p: [-12, -9, 6], t: "Perdita di osso" },
                  { p: [0, 3.5, 6], t: "Tartaro" },
                ]
          }
        />
      )}
    </group>
  );
}

function AbscessScene({ still, labels }: SceneProps) {
  const t = useLoop(3, still);
  const plane = useMemo(() => sectionPlane(), []);
  const ab = useRef<THREE.Mesh>(null);
  useFrame(() => {
    if (ab.current) ab.current.scale.setScalar(1 + 0.12 * Math.sin(t.current * Math.PI * 2));
  });
  return (
    <group position={[0, 6, 0]}>
      <BoneBlock w={28} h={24} d={12} y={-12} section />
      <Tooth spec={M1} visual={{ section: plane, pulpColor: new THREE.Color("#7a1f2b") }}>
        <mesh ref={ab} position={[-2.4, -M1.rootL - 0.6, 0]}>
          <sphereGeometry args={[2.8, 24, 16]} />
          <meshStandardMaterial color="#e11d48" emissive="#9f1239" emissiveIntensity={0.7} transparent opacity={0.75} />
        </mesh>
      </Tooth>
      {labels && <Labels items={[{ p: [-6, -17, 4], t: "Ascesso periapicale" }]} />}
    </group>
  );
}

function WisdomScene({ labels }: SceneProps) {
  return (
    <group position={[0, 1, 0]}>
      <BoneBlock w={44} h={26} d={13} y={-12} section />
      <GumBand w={44} d={13} teethX={[-11, 0]} toothW={10} height={4} section />
      <Tooth spec={M1} position={[-11, 0, 0]} />
      <Tooth spec={M2} position={[0, 0, 0]} />
      <Tooth spec={M3} position={[12.5, -6.5, 0]} rotation={[0, 0, 0.9]} />
      {labels && <Labels items={[{ p: [14, -2, 6], t: "Dente del giudizio incluso" }]} />}
    </group>
  );
}

function HygieneScene({ still, labels }: SceneProps) {
  const t = useLoop(5, still);
  const plaque = useRef<THREE.Group>(null);
  const dots = useMemo(() => {
    const out: [number, number, number, number][] = [];
    let s = 3;
    const r = () => ((s = (s * 16807) % 2147483647) / 2147483647);
    for (let i = 0; i < 46; i++) out.push([(r() - 0.5) * 30, 0.6 + r() * 3.2, 2.6 + r() * 1.4, 0.25 + r() * 0.45]);
    return out;
  }, []);
  useFrame(() => {
    const k = seg(t.current, 0.2, 0.8);
    if (plaque.current)
      plaque.current.children.forEach((c, i) => {
        const local = Math.min(1, Math.max(0, k * 1.6 - (i / dots.length) * 0.6));
        c.scale.setScalar(1 - local);
      });
  });
  return (
    <group position={[0, -3, 0]}>
      <Tooth spec={LOWER[3]} position={[-11, 0, -1]} rotation={[0, 0.25, 0]} />
      <Tooth spec={LOWER[2]} position={[-3.8, 0, 0]} />
      <Tooth spec={LOWER[1]} position={[2.6, 0, 0.3]} />
      <Tooth spec={LOWER[0]} position={[8, 0, 0.2]} />
      <Tooth spec={LOWER[0]} position={[13.2, 0, 0]} />
      <GumBand w={34} d={10} teethX={[-11, -3.8, 2.6, 8, 13.2]} toothW={6} height={19} />
      <group ref={plaque}>
        {dots.map(([x, y, z, r], i) => (
          <mesh key={i} position={[x, y, z]}>
            <sphereGeometry args={[r, 10, 8]} />
            <meshStandardMaterial color="#e7d27c" roughness={1} />
          </mesh>
        ))}
      </group>
      {labels && <Labels items={[{ p: [0, 13, 4], t: "Rimozione di placca e tartaro" }]} />}
    </group>
  );
}

function WhiteningScene({ still, labels }: SceneProps) {
  const t = useLoop(5, still);
  const specs: ToothSpec[] = [UC, UI2, UI1, UI1, UI2, UC];
  const xs = [-17.5, -10.8, -4, 4, 10.8, 17.5];
  const frame = (m: ReturnType<typeof useToothMaterials>) => {
    m.enamel.color.copy(COLORS.enamelYellow).lerp(COLORS.enamel, seg(t.current, 0.15, 0.85));
  };
  return (
    <group position={[0, -4, 0]}>
      {specs.map((s, i) => (
        <Tooth key={i} spec={s} position={[xs[i], 0, Math.abs(xs[i]) * -0.18]} rotation={[0, (xs[i] / 30) * -0.5, 0]} frame={frame} />
      ))}
      <GumBand w={44} d={9} teethX={xs} toothW={7} height={19} />
      {labels && <Labels items={[{ p: [0, 13.5, 4], t: "Schiarimento dello smalto" }]} />}
    </group>
  );
}

function ArchMini() {
  return (
    <group rotation={[0.1, -0.55, 0]} position={[0, -2, 0]}>
      <FullArches gap={6} />
    </group>
  );
}

const SCENES: Record<ModelVariant, (p: SceneProps) => React.ReactElement> = {
  arch: () => <ArchMini />,
  anatomy: (p) => <AnatomyScene {...p} />,
  implant: (p) => <ImplantScene {...p} />,
  prosthesis: (p) => <ProsthesisScene {...p} />,
  crown: (p) => <CrownScene {...p} />,
  veneer: (p) => <VeneerScene {...p} />,
  aligner: (p) => <AlignerScene {...p} />,
  endo: (p) => <EndoScene {...p} />,
  caries: (p) => <CariesScene {...p} />,
  perio: (p) => <PerioScene {...p} />,
  gingivitis: (p) => <PerioScene {...p} gingivitis />,
  abscess: (p) => <AbscessScene {...p} />,
  wisdom: (p) => <WisdomScene {...p} />,
  hygiene: (p) => <HygieneScene {...p} />,
  whitening: (p) => <WhiteningScene {...p} />,
};

const CAMERA: Partial<Record<ModelVariant, [number, number, number]>> = {
  anatomy: [0, 2, 48],
  endo: [0, 2, 48],
  caries: [0, 4, 46],
  abscess: [0, -2, 64],
  implant: [16, 10, 74],
  wisdom: [10, 4, 82],
  arch: [0, 16, 128],
  veneer: [6, 6, 44],
  aligner: [0, 10, 62],
  whitening: [0, 10, 62],
  hygiene: [0, 10, 56],
  perio: [6, 2, 60],
  gingivitis: [6, 8, 50],
  prosthesis: [8, 14, 56],
  crown: [10, 14, 44],
};

export function TreatmentCanvas({
  variant,
  still = false,
  labels = true,
  interactive = true,
  autoRotate = true,
  preserve = false,
  dark = false,
}: {
  variant: ModelVariant;
  still?: boolean;
  labels?: boolean;
  interactive?: boolean;
  autoRotate?: boolean;
  preserve?: boolean;
  dark?: boolean;
}) {
  const cam = CAMERA[variant] ?? [14, 10, 60];
  const sectioned = variant === "anatomy" || variant === "endo" || variant === "caries" || variant === "abscess";
  return (
    <Canvas
      dpr={[1, 1.75]}
      camera={{ position: cam, fov: 32, near: 1, far: 400 }}
      gl={{ antialias: true, localClippingEnabled: true, preserveDrawingBuffer: preserve, alpha: true, toneMappingExposure: 1.2 }}
      onCreated={({ gl }) => {
        gl.localClippingEnabled = true;
        gl.toneMappingExposure = 1.2;
      }}
    >
      <StudioLights dark={dark} />
      {SCENES[variant]({ still, labels })}
      <FloorShadow y={-22} opacity={0.25} />
      {interactive && (
        <OrbitControls
          enablePan={false}
          enableDamping
          autoRotate={autoRotate && !sectioned && !still}
          autoRotateSpeed={0.9}
          minDistance={24}
          maxDistance={110}
          minAzimuthAngle={sectioned ? -0.9 : -Infinity}
          maxAzimuthAngle={sectioned ? 0.9 : Infinity}
        />
      )}
    </Canvas>
  );
}

export default TreatmentCanvas;
