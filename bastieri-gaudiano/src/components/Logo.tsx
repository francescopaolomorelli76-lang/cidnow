/**
 * Marchio provvisorio (monogramma B&G con dente stilizzato).
 * ⚠️ Da sostituire con il logo originale dello studio, previa autorizzazione:
 * salvare il file in /public/brand/logo.svg e impostare USE_ORIGINAL_LOGO = true.
 */
const USE_ORIGINAL_LOGO = false;

export function LogoMark({ className = "brand-mark" }: { className?: string }) {
  if (USE_ORIGINAL_LOGO) {
    // eslint-disable-next-line @next/next/no-img-element
    return <img src="/brand/logo.svg" alt="" className={className} />;
  }
  return (
    <svg viewBox="0 0 48 48" className={className} aria-hidden>
      <defs>
        <linearGradient id="lg-a" x1="0" y1="0" x2="1" y2="1">
          <stop offset="0" stopColor="#13305e" />
          <stop offset="1" stopColor="#0a1d3c" />
        </linearGradient>
        <linearGradient id="lg-b" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0" stopColor="#ffffff" />
          <stop offset="1" stopColor="#dfe9f1" />
        </linearGradient>
        <linearGradient id="lg-c" x1="0" y1="0" x2="1" y2="1">
          <stop offset="0" stopColor="#34d399" />
          <stop offset="1" stopColor="#059669" />
        </linearGradient>
      </defs>
      <rect x="1" y="1" width="46" height="46" rx="14" fill="url(#lg-a)" />
      <path d="M17 11.5c-3.6 0-5.6 2.7-5.6 6.2 0 2.8 1.1 4.3 1.8 6.9.8 3.1 1 11.9 4 11.9 2.5 0 2.2-7.6 6-7.6s3.5 7.6 6 7.6c3 0 3.2-8.8 4-11.9.7-2.6 1.8-4.1 1.8-6.9 0-3.5-2-6.2-5.6-6.2-2.6 0-4 1.4-6.2 1.4s-3.6-1.4-6.2-1.4z" fill="url(#lg-b)" />
      <path d="M30.5 15.5c1.8.4 2.8 1.8 2.8 3.6" stroke="url(#lg-c)" strokeWidth="2.4" strokeLinecap="round" fill="none" />
    </svg>
  );
}

export function Logo({ compact = false }: { compact?: boolean }) {
  return (
    <>
      <LogoMark />
      {!compact && (
        <span className="brand-text">
          <b>Bastieri &amp; Gaudiano</b>
          <small>Centro Polispecialistico Dentale</small>
        </span>
      )}
    </>
  );
}
