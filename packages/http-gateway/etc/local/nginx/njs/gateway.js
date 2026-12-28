/// <reference path="../../../../../../node_modules/njs-types/ngx_http_js_module.d.ts" />

import fs from "fs"
import qs from "querystring"
import { authenticate, authenticate_password } from "./ldap.js"
import {
  clear_session,
  cookie_identity,
  filtered_cookies,
  set_session,
} from "./cookies.js"
import {
  escape_html,
  local_redirect,
  same_origin,
  string_or_empty,
} from "./utils.js"

/** @param {NginxHTTPRequest} r */
const login_page = async (
  r,
  redirect = r.variables.request_uri ?? "/",
  user = "",
) => {
  if (!/html/i.test(r.headersIn["Accept"] ?? "")) {
    r.headersOut["WWW-Authenticate"] =
      `Basic realm="${r.variables["auth_group"]}"`
    return r.return(401)
  }

  const html = await fs.promises.readFile(
    "/etc/local/nginx/njs/login.html",
    "utf8",
  )
  const rendered = html.replace(/@REDIRECT|@USER/g, (token) =>
    escape_html(token === "@USER" ? user : redirect),
  )

  delete r.headersOut["WWW-Authenticate"]
  r.headersOut["Content-Type"] = "text/html; charset=utf-8"
  return r.return(401, rendered)
}

/** @param {NginxHTTPRequest} r */
const login = async (r) => {
  const origin = same_origin(r)
  if (!origin) {
    return r.return(403)
  }

  const { username, password, redirect } = qs.parse(await r.readRequestText())
  const user = string_or_empty(username).replace(/\s+/g, "")
  const path = local_redirect(string_or_empty(redirect), origin)
  const identity = await authenticate_password(
    r,
    user,
    string_or_empty(password),
  )
  const group = r.variables["auth_group"]
  if (!group || !identity?.groups.includes(group)) {
    return login_page(r, path, user)
  }

  set_session(r, identity)
  return r.return(303, path)
}

/** @param {NginxHTTPRequest} r */
const access = async (r) => {
  const { auth_group: group } = r.variables
  if (r.uri === "/_gateway/welcome") {
    return login(r)
  }

  if (r.uri === "/_gateway/die") {
    clear_session(r)
    return r.return(307, "/")
  }

  const { Authorization: header = "" } = r.headersIn
  const basic = /^\s*Basic(?:\s|$)/i.test(header)
  const identity = await (async () => {
    if (!group) {
      return undefined
    }
    const session = cookie_identity(r, group)
    if (session || !basic) {
      return session
    }
    const account = await authenticate(r, header)
    return account?.groups.includes(group) ? account : undefined
  })()

  if (!identity) {
    return login_page(r)
  }

  r.variables["gateway_filtered_authorization"] = basic ? "" : header
  r.variables["gateway_filtered_cookies"] = filtered_cookies(r)
  r.variables["gateway_verified_user"] = identity.user
  r.variables["gateway_verified_groups"] = identity.groups.join(",")
}

export default { access }
