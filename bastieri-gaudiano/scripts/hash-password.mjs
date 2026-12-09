// Genera l'hash di una password nel formato usato dal pannello (scrypt:salt:key).
// Uso: npm run admin:hash -- "PasswordMoltoLunga!"
import { randomBytes, scrypt } from "node:crypto";

const pw = process.argv[2];
if (!pw || pw.length < 12) {
  console.error("Indica una password di almeno 12 caratteri: npm run admin:hash -- \"...\"");
  process.exit(1);
}
const salt = randomBytes(16);
scrypt(pw, salt, 64, (err, key) => {
  if (err) throw err;
  console.log(["scrypt", salt.toString("hex"), key.toString("hex")].join(":"));
});
