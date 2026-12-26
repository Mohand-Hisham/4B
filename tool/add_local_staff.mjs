// pnpm staff:add <email> <role>
// Creates a staff account on the local stack and prints a random password once.
import { randomBytes } from "node:crypto";

import { addLocalStaff } from "./local_staff.mjs";

const [email, role] = process.argv.slice(2);
if (!email || !role) {
  console.error("Usage: pnpm staff:add <email> <role>");
  process.exit(2);
}
const password = `${randomBytes(12).toString("base64url")}a1`;
try {
  await addLocalStaff({ email, password, role });
  console.log(`Local account: ${email} (${role})\nPassword: ${password}`);
} catch (error) {
  console.error(error.message);
  process.exitCode = 1;
}
