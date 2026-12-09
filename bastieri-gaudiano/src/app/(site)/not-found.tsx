import Link from "next/link";

export default function NotFound() {
  return (
    <section className="page-hero band-navy" style={{ minHeight: "70vh", display: "grid", alignItems: "center" }}>
      <div className="container" style={{ display: "grid", gap: 18, justifyItems: "start" }}>
        <p className="eyebrow">Errore 404</p>
        <h1>Pagina non trovata</h1>
        <p className="lead">La pagina potrebbe essere stata spostata durante il rinnovo del sito.</p>
        <div style={{ display: "flex", gap: 12, flexWrap: "wrap" }}>
          <Link href="/" className="btn btn-primary">Torna alla home</Link>
          <Link href="/trattamenti" className="btn btn-glass">Trattamenti</Link>
        </div>
      </div>
    </section>
  );
}
