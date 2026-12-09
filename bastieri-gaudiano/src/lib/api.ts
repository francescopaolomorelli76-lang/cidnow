import "server-only";
import { NextResponse } from "next/server";
import { can, currentUser, type AdminUser, type Permission } from "./auth";
import { sameOrigin } from "./security";

export const json = (data: unknown, status = 200) =>
  NextResponse.json(data, { status, headers: { "Cache-Control": "no-store" } });

export const fail = (message: string, status = 400) => json({ error: message }, status);

/** Verifica sessione, permesso e origine. Ritorna l'utente oppure una risposta di errore. */
export async function guard(permission: Permission, mutating = false): Promise<AdminUser | NextResponse> {
  if (mutating && !(await sameOrigin())) return fail("Origine non valida", 403);
  const user = await currentUser();
  if (!user) return fail("Accesso non autorizzato", 401);
  if (!can(user.role, permission)) return fail("Permessi insufficienti", 403);
  return user;
}
