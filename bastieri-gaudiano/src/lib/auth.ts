import "server-only";
import { cookies } from "next/headers";
import { scrypt as scryptCb, randomBytes, timingSafeEqual, createHmac } from "node:crypto";
import { list, upsert } from "./store";

function scrypt(pw: string, salt: Buffer, len: number): Promise<Buffer> {
  return new Promise((resolve, reject) =>
    scryptCb(pw, salt, len, (err, key) => (err ? reject(err) : resolve(key))),
  );
}

export type Role = "admin" | "segreteria" | "editor";
export type Permission =
  | "bookings"
  | "calendar"
  | "availability"
  | "hours"
  | "communications"
  | "treatments"
  | "team"
  | "media"
  | "posts"
  | "publications"
  | "faq"
  | "tour"
  | "settings"
  | "users"
  | "audit"
  | "backup"
  | "messages";

export const ROLE_PERMISSIONS: Record<Role, Permission[] | "*"> = {
  admin: "*",
  segreteria: ["bookings", "calendar", "availability", "hours", "communications", "messages", "faq"],
  editor: ["treatments", "team", "media", "posts", "publications", "faq", "tour"],
};

export const ROLE_LABELS: Record<Role, string> = {
  admin: "Amministratore",
  segreteria: "Segreteria",
  editor: "Redazione",
};

export type AdminUser = {
  id: string;
  email: string;
  name: string;
  role: Role;
  passwordHash: string;
  active: boolean;
  createdAt: string;
};

export function can(role: Role, p: Permission) {
  const perms = ROLE_PERMISSIONS[role];
  return perms === "*" || perms.includes(p);
}

export async function hashPassword(pw: string) {
  const salt = randomBytes(16);
  const key = await scrypt(pw, salt, 64);
  return ["scrypt", salt.toString("hex"), key.toString("hex")].join(":");
}

export async function verifyPassword(pw: string, stored: string) {
  const [alg, saltHex, keyHex] = stored.split(":");
  if (alg !== "scrypt" || !saltHex || !keyHex) return false;
  const key = await scrypt(pw, Buffer.from(saltHex, "hex"), 64);
  const expected = Buffer.from(keyHex, "hex");
  return expected.length === key.length && timingSafeEqual(expected, key);
}

const SESSION_COOKIE = "bg_admin";
const SESSION_HOURS = 8;

function secret() {
  const s = process.env.SESSION_SECRET;
  if (!s || s.length < 32) throw new Error("SESSION_SECRET mancante o troppo corto (minimo 32 caratteri)");
  return s;
}

function sign(payload: string) {
  return createHmac("sha256", secret()).update(payload).digest("base64url");
}

export function createSessionToken(userId: string) {
  const exp = Date.now() + SESSION_HOURS * 3600_000;
  const payload = Buffer.from(JSON.stringify({ u: userId, exp })).toString("base64url");
  return `${payload}.${sign(payload)}`;
}

export function readSessionToken(token?: string | null): { u: string; exp: number } | null {
  if (!token) return null;
  const [payload, sig] = token.split(".");
  if (!payload || !sig) return null;
  const a = Buffer.from(sig);
  const b = Buffer.from(sign(payload));
  if (a.length !== b.length || !timingSafeEqual(a, b)) return null;
  try {
    const data = JSON.parse(Buffer.from(payload, "base64url").toString());
    if (typeof data.exp !== "number" || data.exp < Date.now()) return null;
    return data;
  } catch {
    return null;
  }
}

export async function setSession(userId: string) {
  (await cookies()).set(SESSION_COOKIE, createSessionToken(userId), {
    httpOnly: true,
    secure: process.env.NODE_ENV === "production",
    sameSite: "strict",
    path: "/",
    maxAge: SESSION_HOURS * 3600,
  });
}

export async function clearSession() {
  (await cookies()).delete(SESSION_COOKIE);
}

/** Crea il primo amministratore da ADMIN_EMAIL / ADMIN_PASSWORD se non esistono utenti. */
export async function ensureBootstrapAdmin() {
  const users = await list<AdminUser>("users");
  if (users.length > 0) return;
  const email = process.env.ADMIN_EMAIL;
  const pw = process.env.ADMIN_PASSWORD;
  if (!email || !pw || pw.length < 12) return;
  await upsert<AdminUser>("users", {
    id: crypto.randomUUID(),
    email: email.toLowerCase(),
    name: "Amministratore",
    role: "admin",
    passwordHash: await hashPassword(pw),
    active: true,
    createdAt: new Date().toISOString(),
  });
}

export async function currentUser(): Promise<AdminUser | null> {
  const token = (await cookies()).get(SESSION_COOKIE)?.value;
  let s: { u: string } | null = null;
  try {
    s = readSessionToken(token);
  } catch {
    return null;
  }
  if (!s) return null;
  const users = await list<AdminUser>("users");
  return users.find((x) => x.id === s!.u && x.active) ?? null;
}

export function publicUser(u: AdminUser) {
  return { id: u.id, email: u.email, name: u.name, role: u.role, active: u.active, createdAt: u.createdAt };
}
