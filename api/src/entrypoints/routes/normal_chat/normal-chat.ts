import { upgradeWebSocket } from "@hono/node-server";
import { eq } from "drizzle-orm";
import { Hono } from "hono";
import { HTTPException } from "hono/http-exception";
import { runNormalChat } from "#apps/normal_chat/normal-chat-controller.js";
import { db } from "#db/index.js";
import { chatSessions } from "#db/schema/index.js";
import { env } from "#env.js";
import { findUserSessionByToken } from "#libs/auth/user-session.js";

const WS_AUTH_TIMEOUT_MS = 10 * 1000;
const CLOSE_POLICY_VIOLATION = 1008;
const CLOSE_UNAUTHORIZED = 4401;

type ChatPayload = { token: string; message: string };

function parsePayload(data: string): ChatPayload | null {
  try {
    const value: unknown = JSON.parse(data);
    if (typeof value !== "object" || value === null) return null;
    const { token, message } = value as Record<string, unknown>;
    if (typeof token !== "string" || typeof message !== "string") return null;
    return { token, message };
  } catch {
    return null;
  }
}

// 会話はパスの chat_sessions.uid で判別する。最初のメッセージに
// { token, message } を JSON で受け取り、ログイン済みユーザーのセッションか確認する
export const normalChat = new Hono().get("/:sessionUid", async (c) => {
  // upgradeWebSocket(c, events) は upgrade でないリクエストで例外を投げるため、先に弾く
  if (c.req.header("upgrade")?.toLowerCase() !== "websocket") {
    throw new HTTPException(404);
  }

  const [chatSession] = await db
    .select()
    .from(chatSessions)
    .where(eq(chatSessions.uid, c.req.param("sessionUid")))
    .limit(1);
  if (!chatSession) throw new HTTPException(404);

  // 切断・タイムアウトで回答の生成を止める
  const controller = new AbortController();
  let timer: NodeJS.Timeout | undefined;
  let wsClose: ((code: number, reason: string) => void) | undefined;
  let started = false;

  const scheduleTimeout = (ms: number, reason: string) => {
    clearTimeout(timer);
    timer = setTimeout(() => {
      controller.abort();
      wsClose?.(1000, reason);
    }, ms);
  };

  return upgradeWebSocket(c, {
    onOpen(_event, ws) {
      wsClose = (code, reason) => ws.close(code, reason);
      // 認証メッセージが来ない接続を開いたままにしない
      scheduleTimeout(WS_AUTH_TIMEOUT_MS, "auth timeout");
    },
    onMessage(event, ws) {
      // チャットはテキストのみ扱い、バイナリは無視する
      if (typeof event.data !== "string") return;
      // 1 接続で受け付ける質問は 1 つ。接続を閉じるのはクライアントの責務なので、以降の受信は捨てて閉じられるまで待つ
      if (started) return;
      started = true;

      const payload = parsePayload(event.data);
      if (!payload) {
        ws.close(CLOSE_POLICY_VIOLATION, "invalid message");
        return;
      }

      void findUserSessionByToken(payload.token)
        .then((found) => {
          if (controller.signal.aborted) return;
          if (!found || found.user.id !== chatSession.userId) {
            ws.close(CLOSE_UNAUTHORIZED, "unauthorized");
            return;
          }
          scheduleTimeout(env.WS_TIMEOUT_SECONDS * 1000, "timeout");
          return runNormalChat(ws, chatSession, payload.message, {
            signal: controller.signal,
          }).catch((err) => {
            // こちらから止めた場合は、接続はすでに閉じているか閉じるところ
            if (controller.signal.aborted) return;
            console.error("normal_chat failed", err);
            ws.close(1011);
          });
        })
        .catch((err) => {
          if (controller.signal.aborted) return;
          console.error("normal_chat auth failed", err);
          ws.close(1011);
        });
    },
    onClose() {
      clearTimeout(timer);
      controller.abort();
    },
  });
});
