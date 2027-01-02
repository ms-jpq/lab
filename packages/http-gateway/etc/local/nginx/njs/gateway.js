/// <reference path="../../../../../../node_modules/njs-types/ngx_http_js_module.d.ts" />

import fs from "fs"
import qs from "querystring"
import { authenticate, authenticate_password } from "./ldap.js"
import { clear_session, request_cookies, set_session } from "./cookies.js"
import {
  escape_html,
  local_redirect,
  same_origin,
  string_or_empty,
} from "./utils.js"

/**
 * @param {NginxHTTPRequest} r
 * @param {401 | 403} status
 * @param {string} redirect
 * @param {string} user
 */
const deny = async (r, status, redirect, user) => {
  if (!/html/i.test(r.headersIn["Accept"] ?? "")) {
    if (status === 401) {
      r.headersOut["WWW-Authenticate"] =
        `Basic realm="${r.variables["auth_group"]}"`
    }
    return r.return(status)
  }

  const html = await fs.promises.readFile(
    "/etc/local/nginx/njs/login.html",
    "utf8",
  )
  const rendered = html.replace(/@REDIRECT|@USER/g, (token) =>
    escape_html(token === "@USER" ? user : redirect),
  )

  r.headersOut["Content-Type"] = "text/html; charset=utf-8"
  return r.return(status, rendered)
}

/** @param {NginxHTTPRequest} r */
const login = async (r) => {
  const origin = same_origin(r)
  if (!origin) {
    return deny(r, 403, "/", "")
  }

  const { username, password, redirect } = qs.parse(await r.readRequestText())
  const user = string_or_empty(username).replace(/\s+/g, "")
  const path = local_redirect(string_or_empty(redirect), origin)
  const identity = await authenticate_password(
    r,
    user,
    string_or_empty(password),
  )
  if (!identity) {
    return deny(r, 401, path, user)
  }

  set_session(r, identity)
  return r.return(303, path)
}

/** @param {NginxHTTPRequest} r */
const logout = (r) => {
  clear_session(r)
  return r.return(307, "/")
}

/**
 * @param {NginxHTTPRequest} r
 * @param {{sessions: import("./cookies.js").Identity[], header: string}} credentials
 */
const resolve_identity = async (r, { sessions, header }) => {
  const { auth_group: group } = r.variables
  /** @param {import("./cookies.js").Identity} identity */
  const member = ({ groups }) => Boolean(group && groups.includes(group))
  const session = sessions.find(member)
  if (session) {
    return { identity: session, authenticated: true }
  }

  const account = header ? await authenticate(r, header) : undefined
  return {
    identity: account && member(account) ? account : undefined,
    authenticated: sessions.length > 0 || Boolean(account),
  }
}

/** @param {NginxHTTPRequest} r */
const authorize = async (r) => {
  const { Authorization: header = "" } = r.headersIn
  const anonymous = r.variables["gateway_allow_anonymous"] === "1"
  const { sessions, forwarded } = await request_cookies(r, {
    verify: !anonymous,
  })

  r.variables["gateway_filtered_cookies"] = forwarded
  if (anonymous) {
    r.variables["gateway_filtered_authorization"] = header
    return
  }

  const { identity, authenticated } = await resolve_identity(r, {
    sessions,
    header,
  })
  if (!identity) {
    return deny(
      r,
      authenticated ? 403 : 401,
      r.variables.request_uri ?? "/",
      "",
    )
  }

  r.variables["gateway_verified_user"] = identity.user
  r.variables["gateway_verified_groups"] = identity.groups.join(",")
}

export default {
  /** @param {NginxHTTPRequest} r */
  access: (r) => {
    switch (r.uri) {
      case "/_gateway/welcome":
        return login(r)
      case "/_gateway/die":
        return logout(r)
      default:
        return authorize(r)
    }
  },
}
