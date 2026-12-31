import { Hono } from "hono";
import { requireUser } from "#entrypoints/middlewares/require-user.js";
import { deleteUserSession } from "#libs/auth/user-session.js";

export const postLogout = new Hono().post("/logout", requireUser, async (c) => {
  await deleteUserSession(c.var.session.id);
  return c.body(null, 204);
});
