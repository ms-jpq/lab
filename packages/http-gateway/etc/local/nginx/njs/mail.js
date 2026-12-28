/// <reference path="../../../../../../node_modules/njs-types/ngx_http_js_module.d.ts" />

import { authenticate_password } from "./ldap.js"

// @ts-expect-error
import domains from "/run/credentials/nginx.service/mail.domain.js"

const LDAP_GROUP = "email"

const default_domain = (() => {
  const [first_domain] = domains.split(",")
  return first_domain || "localhost"
})()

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
  if (!user || user.startsWith("@")) {
    return undefined
  }
  if (!user.includes("@")) {
    return `${user}@${default_domain}`
  }
  return user.endsWith("@") ? `${user}${default_domain}` : user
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
  r.headersOut["Auth-Status"] = "OK"
  r.headersOut["Auth-Server"] = "127.0.0.53"
  r.headersOut["Auth-Port"] = port
  return r.return(200)
}

export default {
  /** @param {NginxHTTPRequest} r */
  smtp: (r) =>
    r.headersIn["Auth-Protocol"] === "smtp" ? route(r, "2525") : deny(r),

  /** @param {NginxHTTPRequest} r */
  imap: async (r) => {
    const {
      "Auth-Protocol": protocol,
      "Auth-Method": method,
      "Auth-User": login,
      "Auth-Pass": pass,
    } = r.headersIn
    if (protocol !== "imap" || method !== "plain") {
      return deny(r)
    }

    const user = mailbox(decode(login))
    const password = decode(pass)
    if (!user || !password) {
      return deny(r)
    }

    const identity = await authenticate_password(r, user, password)
    if (!identity?.groups.includes(LDAP_GROUP)) {
      return deny(r)
    }

    r.headersOut["Auth-User"] = identity.user
    return route(r, "2443")
  },
}
