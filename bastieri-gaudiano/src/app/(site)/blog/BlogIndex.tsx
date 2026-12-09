"use client";
import Link from "next/link";
import Image from "next/image";
import { useEffect, useMemo, useState } from "react";
import type { Post } from "@/lib/posts";
import { IconSearch } from "@/components/Icons";

type P = Omit<Post, "body">;
const norm = (s: string) => s.toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "");

export default function BlogIndex({ posts }: { posts: P[] }) {
  const [q, setQ] = useState("");
  const [cat, setCat] = useState("");
  useEffect(() => {
    const c = new URLSearchParams(window.location.search).get("categoria");
    if (c) setCat(posts.find((p) => norm(p.category).replace(/\s+/g, "-") === norm(c))?.category ?? "");
  }, [posts]);
  const cats = useMemo(() => Array.from(new Set(posts.map((p) => p.category))).sort(), [posts]);
  const list = posts.filter((p) => (!cat || p.category === cat) && (!q || norm(`${p.title} ${p.excerpt} ${p.category}`).includes(norm(q))));
  return (
    <div style={{ display: "grid", gap: 28 }}>
      <div style={{ display: "grid", gap: 14 }}>
        <label style={{ position: "relative", maxWidth: 520 }}>
          <span className="sr-only">Cerca negli articoli</span>
          <IconSearch className="w-5 h-5 search-ico" />
          <input className="input" type="search" placeholder="Cerca un argomento…" value={q} onChange={(e) => setQ(e.target.value)} style={{ paddingLeft: 46, borderRadius: 999 }} />
        </label>
        <div style={{ display: "flex", flexWrap: "wrap", gap: 8 }} role="group" aria-label="Categorie">
          <button className={!cat ? "chip is-active" : "chip"} onClick={() => setCat("")}>
            Tutte
          </button>
          {cats.map((c) => (
            <button key={c} className={cat === c ? "chip is-active" : "chip"} onClick={() => setCat(c)}>
              {c}
            </button>
          ))}
        </div>
      </div>
      {list.length === 0 ? (
        <p style={{ color: "var(--muted)" }}>Nessun articolo trovato. Prova con un altro termine.</p>
      ) : (
        <div className="grid-3">
          {list.map((p) => (
            <Link key={p.slug} href={`/blog/${p.slug}`} className="card card-hover t-card">
              <div className="t-media">
                <Image src={`/images/3d/${p.model}.webp`} alt="" fill sizes="(max-width: 700px) 100vw, 400px" />
                <span className="pill t-cat">{p.category}</span>
              </div>
              <div className="t-body">
                <h2 style={{ fontSize: "1.2rem" }}>{p.title}</h2>
                <p>{p.excerpt}</p>
                <small style={{ color: "var(--muted)" }}>Aggiornato il {new Date(p.updatedAt).toLocaleDateString("it-IT", { day: "numeric", month: "long", year: "numeric" })}</small>
              </div>
            </Link>
          ))}
        </div>
      )}
    </div>
  );
}
