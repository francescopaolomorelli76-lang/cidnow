import { clearSession, currentUser } from "@/lib/auth";
import { audit } from "@/lib/security";
import { json } from "@/lib/api";

export async function POST() {
  const u = await currentUser();
  if (u) await audit(u, "auth.logout", u.email);
  await clearSession();
  return json({ ok: true });
}
