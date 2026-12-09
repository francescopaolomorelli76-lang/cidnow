/** Transizione fluida tra le pagine (rispetta prefers-reduced-motion via CSS). */
export default function Template({ children }: { children: React.ReactNode }) {
  return <div className="page-enter">{children}</div>;
}
