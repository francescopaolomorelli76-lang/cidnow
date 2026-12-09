"use client";
import { Suspense, useEffect, useMemo, useState } from "react";
import * as THREE from "three";
import { Canvas, useLoader } from "@react-three/fiber";
import { Html, OrbitControls } from "@react-three/drei";
import type { TourRoom } from "@/lib/content";
import { useCapability } from "./dental/capability";
import { IconPlay, IconClose } from "./Icons";

/** Panorama segnaposto generato localmente finché non sono disponibili le foto 360° autentiche. */
function placeholderPanorama(title: string) {
  const c = document.createElement("canvas");
  c.width = 2048;
  c.height = 1024;
  const g = c.getContext("2d")!;
  const sky = g.createLinearGradient(0, 0, 0, 1024);
  sky.addColorStop(0, "#f4f7f9");
  sky.addColorStop(0.5, "#e3ebf0");
  sky.addColorStop(0.5, "#cfd9e0");
  sky.addColorStop(1, "#b9c6cf");
  g.fillStyle = sky;
  g.fillRect(0, 0, 2048, 1024);
  g.strokeStyle = "rgba(10,29,60,0.08)";
  g.lineWidth = 2;
  for (let x = 0; x <= 2048; x += 128) {
    g.beginPath();
    g.moveTo(x, 0);
    g.lineTo(x, 1024);
    g.stroke();
  }
  for (let y = 0; y <= 1024; y += 128) {
    g.beginPath();
    g.moveTo(0, y);
    g.lineTo(2048, y);
    g.stroke();
  }
  g.fillStyle = "rgba(16,185,129,0.12)";
  g.fillRect(0, 470, 2048, 84);
  g.fillStyle = "#0a1d3c";
  g.font = "600 54px Manrope, Inter, sans-serif";
  g.textAlign = "center";
  for (const x of [512, 1536]) {
    g.fillText(title, x, 500);
    g.font = "400 30px Inter, sans-serif";
    g.fillStyle = "#526072";
    g.fillText("Foto panoramica 360° autentica da inserire", x, 548);
    g.font = "600 54px Manrope, Inter, sans-serif";
    g.fillStyle = "#0a1d3c";
  }
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  return t;
}

function yawPitchToVec(yaw: number, pitch: number, r = 40) {
  const y = THREE.MathUtils.degToRad(yaw);
  const p = THREE.MathUtils.degToRad(pitch);
  return new THREE.Vector3(Math.sin(y) * Math.cos(p) * r, Math.sin(p) * r, -Math.cos(y) * Math.cos(p) * r);
}

function PhotoSphere({ url }: { url: string }) {
  const tex = useLoader(THREE.TextureLoader, url);
  tex.colorSpace = THREE.SRGBColorSpace;
  return (
    <mesh scale={[-1, 1, 1]}>
      <sphereGeometry args={[50, 64, 40]} />
      <meshBasicMaterial map={tex} side={THREE.BackSide} />
    </mesh>
  );
}

function PlaceholderSphere({ title }: { title: string }) {
  const tex = useMemo(() => placeholderPanorama(title), [title]);
  return (
    <mesh scale={[-1, 1, 1]}>
      <sphereGeometry args={[50, 64, 40]} />
      <meshBasicMaterial map={tex} side={THREE.BackSide} />
    </mesh>
  );
}

export default function TourViewer({ rooms }: { rooms: (TourRoom & { video?: string })[] }) {
  const [id, setId] = useState(rooms[0]?.id);
  const [video, setVideo] = useState<string | null>(null);
  const cap = useCapability();
  const room = rooms.find((r) => r.id === id) ?? rooms[0];
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => e.key === "Escape" && setVideo(null);
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, []);
  if (!room) return null;
  return (
    <div className="tour">
      <div className="tour-stage">
        {!room.panorama && room.photo ? (
          <div className="tour-photo" key={room.id}>
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src={room.photo} alt={room.title} />
            <div className="tour-hotspots">
              {room.hotspots.map((h) => (
                <button key={h.to + h.label} className="hotspot" onClick={() => setId(h.to)}>
                  <i aria-hidden>›</i>
                  {h.label}
                </button>
              ))}
            </div>
          </div>
        ) : cap === "none" ? (
          <div style={{ position: "absolute", inset: 0, display: "grid", placeItems: "center", color: "#cbd6e6", padding: 24, textAlign: "center" }}>
            Il tuo browser non supporta la visualizzazione 360°. Seleziona un ambiente qui sotto per leggerne la descrizione.
          </div>
        ) : (
          <Canvas camera={{ position: [0, 0, 0.1], fov: 75 }} key={room.id}>
            <Suspense fallback={null}>{room.panorama ? <PhotoSphere url={room.panorama} /> : <PlaceholderSphere title={room.title} />}</Suspense>
            {room.hotspots.map((h) => (
              <Html key={h.to + h.label} position={yawPitchToVec(h.yaw, h.pitch)} center zIndexRange={[20, 0]}>
                <button className="hotspot" onClick={() => setId(h.to)}>
                  <i aria-hidden>›</i>
                  {h.label}
                </button>
              </Html>
            ))}
            <OrbitControls enableZoom={false} enablePan={false} rotateSpeed={-0.35} enableDamping autoRotate autoRotateSpeed={0.25} />
          </Canvas>
        )}
        <div className="tour-caption glass-dark">
          <b>{room.title}</b>
          <p>{room.text}</p>
          {room.video && (
            <button className="btn btn-glass btn-sm" style={{ marginTop: 10 }} onClick={() => setVideo(room.video!)}>
              <IconPlay /> Guarda il video
            </button>
          )}
        </div>
      </div>
      <div className="tour-rooms" role="tablist" aria-label="Ambienti">
        {rooms.map((r) => (
          <button key={r.id} role="tab" aria-selected={r.id === room.id} className={r.id === room.id ? "chip is-active" : "chip"} onClick={() => setId(r.id)}>
            {r.title}
          </button>
        ))}
      </div>
      {video && (
        <div role="dialog" aria-modal="true" aria-label="Video" style={{ position: "fixed", inset: 0, zIndex: 90, background: "rgba(4,12,28,.9)", display: "grid", placeItems: "center", padding: 16 }} onClick={() => setVideo(null)}>
          <button className="btn btn-glass btn-sm" style={{ position: "absolute", top: 16, right: 16 }} onClick={() => setVideo(null)} aria-label="Chiudi">
            <IconClose />
          </button>
          <video src={video} controls autoPlay playsInline style={{ maxWidth: "min(1100px,100%)", maxHeight: "80vh", borderRadius: 16 }} onClick={(e) => e.stopPropagation()} />
        </div>
      )}
    </div>
  );
}
