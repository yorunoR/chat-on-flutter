import { createMiddleware } from "hono/factory";
import { HTTPException } from "hono/http-exception";
import type { User, UserSession } from "#db/schema/index.js";
import { findUserSessionByToken } from "#libs/auth/user-session.js";

// Authorization: Bearer <token> でユーザーを特定し、c.var.user / c.var.session に入れる
export const requireUser = createMiddleware<{
  Variables: { user: User; session: UserSession };
}>(async (c, next) => {
  const token = c.req.header("Authorization")?.match(/^Bearer (.+)$/)?.[1];
  if (!token) throw new HTTPException(401);

  const found = await findUserSessionByToken(token);
  if (!found) throw new HTTPException(401);

  c.set("user", found.user);
  c.set("session", found.session);
  await next();
});
