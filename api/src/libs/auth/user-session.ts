import { and, eq, gt } from "drizzle-orm";
import { db } from "#db/index.js";
import { userSessions, users } from "#db/schema/index.js";
import { env } from "#env.js";
import { generateToken, hashToken } from "./token.js";

const MS_PER_DAY = 24 * 60 * 60 * 1000;

export async function createUserSession(userId: number): Promise<string> {
  const token = generateToken();
  const expiresAt = new Date(
    Date.now() + env.AUTH_SESSION_TTL_DAYS * MS_PER_DAY,
  );
  await db.insert(userSessions).values({
    userId,
    tokenHash: hashToken(token),
    expiresAt,
  });
  return token;
}

export async function findUserSessionByToken(token: string) {
  const [row] = await db
    .select({ user: users, session: userSessions })
    .from(userSessions)
    .innerJoin(users, eq(users.id, userSessions.userId))
    .where(
      and(
        eq(userSessions.tokenHash, hashToken(token)),
        gt(userSessions.expiresAt, new Date()),
      ),
    )
    .limit(1);
  return row ?? null;
}

export async function deleteUserSession(sessionId: number): Promise<void> {
  await db.delete(userSessions).where(eq(userSessions.id, sessionId));
}
