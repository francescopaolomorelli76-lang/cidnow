import { currentUser, publicUser, ROLE_PERMISSIONS } from "@/lib/auth";
import { storeKind } from "@/lib/store";
import { json, fail } from "@/lib/api";

export const dynamic = "force-dynamic";

export async function GET() {
  const u = await currentUser();
  if (!u) return fail("Non autenticato", 401);
  return json({
    user: publicUser(u),
    permissions: ROLE_PERMISSIONS[u.role],
    store: storeKind,
    email: Boolean(process.env.RESEND_API_KEY),
    calendarFeed: Boolean(process.env.CALENDAR_FEED_TOKEN),
  });
}
