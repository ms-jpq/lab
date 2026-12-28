/// <reference path="../../../../../../node_modules/njs-types/ngx_http_js_module.d.ts" />

import { parseUser } from "./utils.js"
import { authenticatePassword } from "./ldap.js"
// @ts-expect-error
import defaultDomain from "/run/credentials/nginx.service/mail.domain.js"

/** @param {string | undefined} value */
const decode = (value) => {
  try {
    return decodeURIComponent(value ?? "")
  } catch {
    return ""
  }
}

/** @param {string} user */
const mailbox = (user) => {
  if (!parseUser(user) || user.startsWith("@")) {
    return undefined
  }
  if (!user.includes("@")) {
    return `${user}@${defaultDomain}`
  }
  return user.endsWith("@") ? user + defaultDomain : user
}

/** @param {NginxHTTPRequest} r */
const deny = (r) => {
  r.headersOut["Auth-Status"] = "Invalid login or password"
  return r.return(200)
}

/**
 * @param {NginxHTTPRequest} r
 * @param {string} port
 */
const route = (r, port) => {
  const backend = r.variables["mail_backend"]
  if (!backend) {
    return deny(r)
  }
  r.headersOut["Auth-Status"] = "OK"
  r.headersOut["Auth-Server"] = backend
  r.headersOut["Auth-Port"] = port
  return r.return(200)
}

export default {
  /** @param {NginxHTTPRequest} r */
  smtp: (r) =>
    r.headersIn["Auth-Protocol"] === "smtp" ? route(r, "2525") : deny(r),

  /** @param {NginxHTTPRequest} r */
  imap: async (r) => {
    const headers = r.headersIn
    const user = mailbox(decode(headers["Auth-User"]))
    const password = decode(headers["Auth-Pass"])
    if (
      headers["Auth-Protocol"] !== "imap" ||
      headers["Auth-Method"] !== "plain" ||
      !user ||
      !password ||
      password.includes("\x00")
    ) {
      return deny(r)
    }

    const identity = await authenticatePassword(r, user, password)
    if (!identity) {
      return deny(r)
    }

    r.headersOut["Auth-User"] = identity.user
    return route(r, "2443")
  },
}
