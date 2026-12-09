"use client";
import { useMemo, useRef, useEffect } from "react";
import * as THREE from "three";
import { useFrame, type ThreeEvent, type ThreeElements } from "@react-three/fiber";
import { Environment, Lightformer, ContactShadows } from "@react-three/drei";
import { toothGeometries, type ToothSpec, implantGeometry, abutmentGeometry, layoutArch, gumGeometry } from "./geometry";

export const COLORS = {
  enamel: new THREE.Color("#fbf8f1"),
  enamelYellow: new THREE.Color("#e6d4a6"),
  dentin: new THREE.Color("#e8cf9c"),
  pulp: new THREE.Color("#c63a4f"),
  root: new THREE.Color("#ecdcb8"),
  gum: new THREE.Color("#e48a95"),
  gumInflamed: new THREE.Color("#c8323f"),
  bone: new THREE.Color("#efe6d2"),
  titanium: new THREE.Color("#b9c0c8"),
  emerald: new THREE.Color("#10b981"),
  caries: new THREE.Color("#4a2f1d"),
  gutta: new THREE.Color("#e2733e"),
};

/** Illuminazione da studio fotografico, generata localmente (nessun HDR esterno). */
export function StudioLights({ intensity = 1, dark = false }: { intensity?: number; dark?: boolean }) {
  return (
    <>
      <ambientLight intensity={0.35 * intensity} />
      <directionalLight position={[30, 50, 40]} intensity={1.6 * intensity} castShadow={false} />
      <directionalLight position={[-40, 10, -30]} intensity={0.6 * intensity} color={dark ? "#34d399" : "#dbeafe"} />
      <Environment resolution={256} frames={1}>
        <Lightformer form="rect" intensity={3} position={[0, 6, 6]} scale={[12, 4, 1]} color="#ffffff" />
        <Lightformer form="rect" intensity={1.6} position={[-8, 2, 2]} rotation-y={Math.PI / 2} scale={[10, 6, 1]} color={dark ? "#a7f3d0" : "#ffffff"} />
        <Lightformer form="rect" intensity={1.2} position={[8, 2, -2]} rotation-y={-Math.PI / 2} scale={[10, 6, 1]} color="#c7d2fe" />
        <Lightformer form="ring" intensity={2} position={[0, -6, 4]} scale={4} color={dark ? "#10b981" : "#f0fdf4"} />
      </Environment>
    </>
  );
}

export function FloorShadow({ y = -20, opacity = 0.35 }: { y?: number; opacity?: number }) {
  return <ContactShadows position={[0, y, 0]} opacity={opacity} scale={120} blur={2.6} far={40} resolution={512} color="#0b1b3a" />;
}

export type ToothVisual = {
  enamelColor?: THREE.Color;
  opacity?: number;
  highlight?: number; // 0..1 emissivo smeraldo
  section?: THREE.Plane | null;
  xray?: boolean; // smalto semitrasparente per vedere l'interno
  pulpColor?: THREE.Color;
  pulpGlow?: number;
  showInner?: boolean;
  crownOnly?: boolean;
  hideCrown?: boolean;
};

export function useToothMaterials() {
  return useMemo(() => {
    const enamel = new THREE.MeshPhysicalMaterial({
      color: COLORS.enamel.clone(),
      roughness: 0.2,
      metalness: 0,
      clearcoat: 1,
      clearcoatRoughness: 0.12,
      sheen: 0.4,
      sheenColor: new THREE.Color("#fff7e6"),
      emissive: COLORS.emerald.clone(),
      emissiveIntensity: 0,
    });
    const dentin = new THREE.MeshStandardMaterial({ color: COLORS.dentin.clone(), roughness: 0.55, side: THREE.DoubleSide });
    const pulp = new THREE.MeshStandardMaterial({ color: COLORS.pulp.clone(), roughness: 0.5, emissive: new THREE.Color("#ff2e4d"), emissiveIntensity: 0, side: THREE.DoubleSide });
    const root = new THREE.MeshPhysicalMaterial({ color: COLORS.root.clone(), roughness: 0.42, clearcoat: 0.25, emissive: COLORS.emerald.clone(), emissiveIntensity: 0 });
    return { enamel, dentin, pulp, root };
  }, []);
}

type ToothProps = {
  spec: ToothSpec;
  visual?: ToothVisual;
  onPointerDown?: (e: ThreeEvent<PointerEvent>) => void;
  onPointerOver?: (e: ThreeEvent<PointerEvent>) => void;
  onPointerOut?: (e: ThreeEvent<PointerEvent>) => void;
  /** chiamata a ogni frame per animazioni (materiali e gruppo del dente) */
  frame?: (m: ReturnType<typeof useToothMaterials>, g: THREE.Group) => void;
} & ThreeElements["group"];

/** Dente anatomico a strati: smalto, dentina, polpa e radici (con cemento). */
export function Tooth({ spec, visual = {}, onPointerDown, onPointerOver, onPointerOut, frame, children, ...group }: ToothProps) {
  const geo = useMemo(() => toothGeometries(spec), [spec]);
  const m = useToothMaterials();
  const ref = useRef<THREE.Group>(null);
  useFrame(() => {
    if (frame && ref.current) frame(m, ref.current);
  });
  const { enamelColor, opacity = 1, highlight = 0, section = null, xray = false, pulpColor, pulpGlow = 0, showInner, crownOnly, hideCrown } = visual;

  useEffect(() => {
    const planes = section ? [section] : [];
    for (const mat of [m.enamel, m.dentin, m.pulp, m.root]) {
      mat.clippingPlanes = planes;
      mat.needsUpdate = true;
    }
    m.enamel.side = section ? THREE.DoubleSide : THREE.FrontSide;
    m.root.side = section ? THREE.DoubleSide : THREE.FrontSide;
  }, [section, m]);

  useEffect(() => {
    const transparent = opacity < 1 || xray;
    m.enamel.transparent = transparent;
    m.enamel.opacity = xray ? 0.28 * opacity : opacity;
    m.enamel.depthWrite = !transparent;
    m.root.transparent = transparent;
    m.root.opacity = xray ? 0.3 * opacity : opacity;
    m.root.depthWrite = !transparent;
    m.dentin.transparent = opacity < 1;
    m.dentin.opacity = opacity;
    m.pulp.transparent = opacity < 1;
    m.pulp.opacity = opacity;
  }, [opacity, xray, m]);

  useEffect(() => {
    m.enamel.color.copy(enamelColor ?? COLORS.enamel);
    m.enamel.emissiveIntensity = highlight * 0.45;
    m.root.emissiveIntensity = highlight * 0.3;
    m.pulp.color.copy(pulpColor ?? COLORS.pulp);
    m.pulp.emissiveIntensity = pulpGlow;
  }, [enamelColor, highlight, pulpColor, pulpGlow, m]);

  const inner = showInner ?? (Boolean(section) || xray);
  return (
    <group ref={ref} {...group}>
      {!hideCrown && (
        <mesh name="enamel" geometry={geo.enamel} material={m.enamel} onPointerDown={onPointerDown} onPointerOver={onPointerOver} onPointerOut={onPointerOut} renderOrder={2} />
      )}
      {!crownOnly && (
        <mesh name="roots" geometry={geo.roots} material={m.root} onPointerDown={onPointerDown} onPointerOver={onPointerOver} onPointerOut={onPointerOut} renderOrder={2} />
      )}
      {inner && !hideCrown && <mesh name="dentin" geometry={geo.dentin} material={m.dentin} renderOrder={1} />}
      {inner && <mesh name="pulp" geometry={geo.pulp} material={m.pulp} renderOrder={1} />}
      {children}
    </group>
  );
}

export function useTitanium() {
  return useMemo(
    () => new THREE.MeshPhysicalMaterial({ color: COLORS.titanium, metalness: 1, roughness: 0.28, clearcoat: 0.4, clearcoatRoughness: 0.2 }),
    [],
  );
}

export function Implant(props: ThreeElements["group"] & { len?: number; radius?: number }) {
  const { len = 11, radius = 2.1, ...rest } = props;
  const g = useMemo(() => implantGeometry(len, radius), [len, radius]);
  const mat = useTitanium();
  return (
    <group {...rest}>
      <mesh geometry={g} material={mat} />
    </group>
  );
}

export function Abutment(props: ThreeElements["group"]) {
  const g = useMemo(() => abutmentGeometry(), []);
  const mat = useMemo(
    () => new THREE.MeshPhysicalMaterial({ color: new THREE.Color("#d8c48a"), metalness: 1, roughness: 0.25 }),
    [],
  );
  return (
    <group {...props}>
      <mesh geometry={g} material={mat} />
    </group>
  );
}

/** Blocco osseo in sezione (corticale + spongiosa) per scene chirurgiche. */
export function BoneBlock({ w = 30, h = 22, d = 14, y = -12, level = 0, section = false }: { w?: number; h?: number; d?: number; y?: number; level?: number; section?: boolean }) {
  const geo = useMemo(() => {
    const shape = new THREE.Shape();
    const r = 4;
    shape.moveTo(-w / 2, -h / 2);
    shape.lineTo(w / 2, -h / 2);
    shape.lineTo(w / 2, h / 2 - r);
    shape.quadraticCurveTo(w / 2, h / 2, w / 2 - r, h / 2);
    shape.lineTo(-w / 2 + r, h / 2);
    shape.quadraticCurveTo(-w / 2, h / 2, -w / 2, h / 2 - r);
    shape.closePath();
    const g = new THREE.ExtrudeGeometry(shape, { depth: d, bevelEnabled: true, bevelSize: 1.2, bevelThickness: 1.2, bevelSegments: 4, curveSegments: 12 });
    g.translate(0, 0, -d / 2);
    return g;
  }, [w, h, d]);
  const tex = useMemo(() => spongyTexture(), []);
  const mat = useMemo(() => {
    const m = new THREE.MeshStandardMaterial({ color: COLORS.bone, roughness: 0.85, map: tex, side: THREE.DoubleSide });
    if (section) m.clippingPlanes = [new THREE.Plane(new THREE.Vector3(0, 0, -1), 0)];
    return m;
  }, [tex, section]);
  return <mesh geometry={geo} material={mat} position={[0, y - level, 0]} />;
}

/** Texture procedurale dell'osso spugnoso. */
function spongyTexture() {
  if (typeof document === "undefined") return null;
  const c = document.createElement("canvas");
  c.width = c.height = 256;
  const ctx = c.getContext("2d")!;
  ctx.fillStyle = "#f3ead6";
  ctx.fillRect(0, 0, 256, 256);
  let seed = 7;
  const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
  for (let i = 0; i < 260; i++) {
    ctx.beginPath();
    ctx.fillStyle = `rgba(${200 + rnd() * 30},${170 + rnd() * 30},${130 + rnd() * 30},${0.35 + rnd() * 0.3})`;
    ctx.ellipse(rnd() * 256, rnd() * 256, 2 + rnd() * 7, 2 + rnd() * 5, rnd() * 3, 0, Math.PI * 2);
    ctx.fill();
  }
  const t = new THREE.CanvasTexture(c);
  t.wrapS = t.wrapT = THREE.RepeatWrapping;
  t.repeat.set(0.06, 0.06);
  t.colorSpace = THREE.SRGBColorSpace;
  return t;
}

/**
 * Gengiva per scene di dettaglio (stile modello didattico): blocco con margine
 * festonato attorno ai colletti dei denti indicati in `teethX`.
 */
export function GumBand({
  w = 30,
  d = 14,
  y = 0,
  color = COLORS.gum,
  swelling = 0,
  opacity = 1,
  teethX,
  toothW = 7,
  height = 20,
  section = false,
}: {
  w?: number;
  d?: number;
  y?: number;
  color?: THREE.Color;
  swelling?: number;
  opacity?: number;
  teethX?: number[];
  toothW?: number;
  height?: number;
  section?: boolean;
}) {
  const geo = useMemo(() => {
    const xs = teethX ?? [0];
    const shape = new THREE.Shape();
    const left = -w / 2;
    const right = w / 2;
    const r = 3;
    shape.moveTo(left + r, -height);
    shape.lineTo(right - r, -height);
    shape.quadraticCurveTo(right, -height, right, -height + r);
    // bordo superiore festonato da destra a sinistra
    const N = 90;
    for (let i = 0; i <= N; i++) {
      const x = right - (i / N) * w;
      let dmin = Infinity;
      for (const tx of xs) dmin = Math.min(dmin, Math.abs(x - tx));
      const k = Math.min(1, dmin / (toothW / 2));
      const top = 0.3 + swelling * 0.6 + Math.pow(k, 2.2) * 2.6;
      shape.lineTo(x, top);
    }
    shape.lineTo(left, -height + r);
    shape.quadraticCurveTo(left, -height, left + r, -height);
    const g = new THREE.ExtrudeGeometry(shape, { depth: d - 2.4, bevelEnabled: true, bevelSize: 1.2 + swelling, bevelThickness: 1.2 + swelling, bevelSegments: 5, curveSegments: 8 });
    g.translate(0, 0, -(d - 2.4) / 2);
    return g;
  }, [w, d, swelling, teethX, toothW, height]);
  const mat = useMemo(() => {
    const m = new THREE.MeshPhysicalMaterial({ color, roughness: 0.42, clearcoat: 0.55, clearcoatRoughness: 0.3, sheen: 0.6, sheenColor: new THREE.Color("#ffd1d6"), transparent: opacity < 1, opacity, side: THREE.DoubleSide });
    if (section) m.clippingPlanes = [new THREE.Plane(new THREE.Vector3(0, 0, -1), 0)];
    return m;
  }, [color, opacity, section]);
  return <mesh geometry={geo} material={mat} position={[0, y, 0]} renderOrder={3} />;
}

/** Rotazione automatica lenta di un gruppo. */
export function Spin({ speed = 0.25, children }: { speed?: number; children: React.ReactNode }) {
  const ref = useRef<THREE.Group>(null);
  useFrame((_, dt) => {
    if (ref.current) ref.current.rotation.y += dt * speed;
  });
  return <group ref={ref}>{children}</group>;
}

/** Arcate superiore e inferiore complete con gengive (hero, card, sfondi). */
export function FullArches({ gap = 7 }: { gap?: number }) {
  const teeth = useMemo(() => layoutArch(gap), [gap]);
  const gU = useMemo(() => gumGeometry(true, teeth, gap), [teeth, gap]);
  const gL = useMemo(() => gumGeometry(false, teeth, gap), [teeth, gap]);
  const gumMat = useMemo(
    () => new THREE.MeshPhysicalMaterial({ color: "#e78d98", roughness: 0.35, clearcoat: 0.8, sheen: 0.6, sheenColor: new THREE.Color("#ffd5da"), side: THREE.DoubleSide }),
    [],
  );
  return (
    <group>
      <mesh geometry={gU} material={gumMat} />
      <mesh geometry={gL} material={gumMat} />
      {teeth.map((t) => (
        <Tooth key={t.fdi} spec={t.spec} position={t.position} quaternion={t.quaternion} />
      ))}
    </group>
  );
}
