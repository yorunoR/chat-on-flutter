import { Hono } from "hono";
import { validator } from "hono/validator";
import { db } from "#db/index.js";
import { users } from "#db/schema/index.js";
import {
  hashPassword,
  PASSWORD_MAX_LENGTH,
  PASSWORD_MIN_LENGTH,
} from "#libs/auth/password.js";
import { createUserSession } from "#libs/auth/user-session.js";

const EMAIL_PATTERN = /^[^\s@]+@[^\s@]+$/;

export const postRegister = new Hono().post(
  "/register",
  validator("json", (value, c) => {
    const { email, password } = value;
    if (
      typeof email !== "string" ||
      typeof password !== "string" ||
      email.trim().length === 0 ||
      email.trim().length > 256 ||
      !EMAIL_PATTERN.test(email.trim()) ||
      password.length < PASSWORD_MIN_LENGTH ||
      password.length > PASSWORD_MAX_LENGTH
    ) {
      return c.json({ error: "Bad Request" }, 400);
    }
    return { email: email.trim().toLowerCase(), password };
  }),
  async (c) => {
    const { email, password } = c.req.valid("json");
    const hashedPassword = await hashPassword(password);
    const [user] = await db
      .insert(users)
      .values({ email, hashedPassword })
      .onConflictDoNothing({ target: users.email })
      .returning({ id: users.id, email: users.email });
    if (!user) return c.json({ error: "Conflict" }, 409);

    const token = await createUserSession(user.id);
    return c.json({ token, user: { email: user.email } }, 201);
  },
);
