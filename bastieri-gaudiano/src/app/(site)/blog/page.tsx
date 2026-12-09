import { PageHero } from "@/components/ui";
import { getPosts } from "@/lib/data";
import { pageMeta } from "@/lib/seo";
import BlogIndex from "./BlogIndex";

export const metadata = pageMeta({
  title: "Blog — Consigli e approfondimenti per il tuo sorriso",
  description: "Articoli informativi su gengivite, piorrea, ortodonzia invisibile, faccette, devitalizzazione, ascesso e denti del giudizio.",
  path: "/blog",
});

export default async function Page() {
  const posts = await getPosts();
  return (
    <>
      <PageHero
        eyebrow="Il nostro blog"
        title="Consigli, approfondimenti e novità per il tuo sorriso"
        lead="Articoli informativi su temi odontoiatrici, con consigli pratici e aggiornamenti dal settore."
        crumbs={[{ name: "Blog", path: "/blog" }]}
      />
      <section className="section-tight">
        <div className="container">
          <BlogIndex posts={posts.map(({ body: _b, ...p }) => p)} />
        </div>
      </section>
    </>
  );
}
