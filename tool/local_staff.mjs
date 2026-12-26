import { execFileSync } from "node:child_process";

import { localStack } from "./local_stack.mjs";

const roles = ["super_admin", "operations", "support", "finance"];

/**
 * Creates a staff account on the local stack only. Hosted projects get their first
 * super admin by hand, and everyone else through the admin site (Phase 8).
 */
export async function addLocalStaff({ email, password, role }) {
  if (!roles.includes(role)) {
    throw new Error(`The role must be one of: ${roles.join(", ")}`);
  }
  const { url, secretKey } = localStack();
  const response = await fetch(`${url}/auth/v1/admin/users`, {
    method: "POST",
    headers: { apikey: secretKey, "Content-Type": "application/json" },
    body: JSON.stringify({ email, password, email_confirm: true }),
  });
  const user = await response.json();
  if (!response.ok) throw new Error(user.msg ?? "Could not create the user");
  // Both values are checked: an id from Auth and a role from the list above.
  if (!/^[0-9a-f-]{36}$/.test(user.id)) throw new Error("Unexpected user id");
  runLocalSql(
    `insert into app.staff (user_id, role) values ('${user.id}', '${role}')`,
  );
  return user.id;
}

/** Runs SQL as the database owner in the local container. */
export function runLocalSql(sql) {
  return execFileSync(
    "docker",
    [
      "exec",
      "-i",
      "supabase_db_fourb",
      "psql",
      "-U",
      "postgres",
      "-v",
      "ON_ERROR_STOP=1",
      "-qtA",
    ],
    { input: sql, encoding: "utf8" },
  ).trim();
}
