import { relations } from "drizzle-orm";
import { integer, pgTable, varchar } from "drizzle-orm/pg-core";
import { chatSessions } from "./chat-sessions.js";
import { timestamps } from "./columns/timestamps.js";
import { messages } from "./messages.js";
import { userSessions } from "./user-sessions.js";

export const users = pgTable("users", {
  id: integer("id").primaryKey().generatedAlwaysAsIdentity(),
  email: varchar("email", { length: 256 }).notNull().unique(),
  uid: varchar("uid", { length: 256 }).unique(),
  hashedPassword: varchar("hashed_password", { length: 255 }),
  ...timestamps,
});

export const usersRelations = relations(users, ({ many }) => ({
  chatSessions: many(chatSessions),
  messages: many(messages),
  userSessions: many(userSessions),
}));

export type User = typeof users.$inferSelect;
export type NewUser = typeof users.$inferInsert;
