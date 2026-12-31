import { eq } from "drizzle-orm";
import { Hono } from "hono";
import { validator } from "hono/validator";
import { db } from "#db/index.js";
import { users } from "#db/schema/index.js";
import { PASSWORD_MAX_LENGTH, verifyPassword } from "#libs/auth/password.js";
import { createUserSession } from "#libs/auth/user-session.js";

export const postLogin = new Hono().post(
  "/login",
  validator("json", (value, c) => {
    const { email, password } = value;
    if (
      typeof email !== "string" ||
      typeof password !== "string" ||
      email.trim().length === 0 ||
      email.trim().length > 256 ||
      password.length === 0 ||
      password.length > PASSWORD_MAX_LENGTH
    ) {
      return c.json({ error: "Bad Request" }, 400);
    }
    return { email: email.trim().toLowerCase(), password };
  }),
  async (c) => {
    const { email, password } = c.req.valid("json");
    const [user] = await db
      .select()
      .from(users)
      .where(eq(users.email, email))
      .limit(1);
    if (!user?.hashedPassword) return c.json({ error: "Unauthorized" }, 401);
    if (!(await verifyPassword(password, user.hashedPassword))) {
      return c.json({ error: "Unauthorized" }, 401);
    }

    const token = await createUserSession(user.id);
    return c.json({ token, user: { email: user.email } });
  },
);
