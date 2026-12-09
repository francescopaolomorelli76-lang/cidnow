import Header from "@/components/Header";
import Footer from "@/components/Footer";
import BottomBar from "@/components/BottomBar";
import Assistant from "@/components/Assistant";
import RevealObserver from "@/components/Reveal";
import { getFaq, getSettings, getTreatments } from "@/lib/data";
import { dentistJsonLd, JsonLd } from "@/lib/seo";

export default async function SiteLayout({ children }: { children: React.ReactNode }) {
  const [settings, treatments, faq] = await Promise.all([getSettings(), getTreatments(), getFaq()]);
  return (
    <>
      <script type="application/ld+json" dangerouslySetInnerHTML={JsonLd({ data: dentistJsonLd(settings.hours) })} />
      {settings.announcementActive && settings.announcement && (
        <div role="status" style={{ position: "relative", zIndex: 61, background: "#047857", color: "#fff", textAlign: "center", fontSize: "0.88rem", padding: "8px 16px" }}>
          {settings.announcement}
        </div>
      )}
      <Header />
      <main id="contenuto">{children}</main>
      <Footer settings={settings} />
      <BottomBar whatsapp={settings.whatsapp} />
      <Assistant
        treatments={treatments.map((t) => ({ slug: t.slug, title: t.title, short: t.short }))}
        faq={faq.map((f) => ({ q: f.q, a: f.a }))}
        hours={settings.hours}
        hoursNote={settings.hoursNote}
        whatsapp={settings.whatsapp}
      />
      <RevealObserver />
    </>
  );
}
