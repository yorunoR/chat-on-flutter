import { Hono } from "hono";
import { postLogin } from "./post-login.js";
import { postLogout } from "./post-logout.js";
import { postRegister } from "./post-register.js";

export const authRoute = new Hono()
  .route("/", postRegister)
  .route("/", postLogin)
  .route("/", postLogout);
