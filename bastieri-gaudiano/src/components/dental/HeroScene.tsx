"use client";
import { useRef } from "react";
import * as THREE from "three";
import { Canvas, useFrame } from "@react-three/fiber";
import { StudioLights, FullArches } from "./models";

/** Scena 3D di sfondo per la hero quando il filmato dello studio non è ancora disponibile. */
function Arches({ reduced }: { reduced: boolean }) {
  const ref = useRef<THREE.Group>(null);
  const pointer = useRef({ x: 0, y: 0 });
  useFrame((state, dt) => {
    if (!ref.current) return;
    pointer.current.x += (state.pointer.x - pointer.current.x) * Math.min(1, dt * 2);
    pointer.current.y += (state.pointer.y - pointer.current.y) * Math.min(1, dt * 2);
    const time = reduced ? 0 : state.clock.elapsedTime;
    ref.current.rotation.y = -0.55 + Math.sin(time * 0.18) * 0.5 + pointer.current.x * 0.25;
    ref.current.rotation.x = 0.32 + pointer.current.y * -0.08;
    ref.current.position.y = Math.sin(time * 0.5) * 0.8;
  });
  return (
    <group ref={ref}>
      <FullArches gap={7} />
    </group>
  );
}

export default function HeroScene({ reduced = false }: { reduced?: boolean }) {
  return (
    <Canvas
      dpr={[1, 1.6]}
      camera={{ position: [0, 6, 165], fov: 30 }}
      gl={{ antialias: true, alpha: true, powerPreference: "high-performance" }}
      frameloop={reduced ? "demand" : "always"}
    >
      <StudioLights dark intensity={1.1} />
      <pointLight position={[-70, 20, 20]} intensity={1800} color="#6ee7b7" />
      <pointLight position={[70, -20, 0]} intensity={1200} color="#93c5fd" />
      <group position={[26, -2, 0]}>
        <Arches reduced={reduced} />
      </group>
    </Canvas>
  );
}
