import type { Metadata } from "next";
import { PageHero } from "@/components/ui";
import ManageBooking from "./ManageBooking";

export const metadata: Metadata = { title: "Gestisci il tuo appuntamento", robots: { index: false, follow: false } };

export function generateStaticParams() {
  return [{ token: "anteprima" }];
}

export default async function Page({ params }: { params: Promise<{ token: string }> }) {
  const { token } = await params;
  return (
    <>
      <PageHero eyebrow="Appuntamento" title="Gestisci il tuo appuntamento" lead="Consulta lo stato della richiesta, chiedi uno spostamento o annulla." />
      <section className="section-tight">
        <div className="container" style={{ maxWidth: 760 }}>
          <ManageBooking token={token} />
        </div>
      </section>
    </>
  );
}
