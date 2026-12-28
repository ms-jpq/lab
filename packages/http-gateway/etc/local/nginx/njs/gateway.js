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

  r.headersOut["Content-Type"] = "text/html; charset=utf-8"
  return r.return(401, rendered)
}

/**
 * @param {NginxHTTPRequest} r
 * @param {string} group
 */
const login = async (r, group) => {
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
  if (!identity?.groups.includes(group)) {
    return login_page(r, path, user)
  }

  set_session(r, identity)
  return r.return(303, path)
}

/** @param {NginxHTTPRequest} r */
const access = async (r) => {
  if (r.uri === "/_gateway/die") {
    clear_session(r)
    return r.return(307, "/")
  }

  const { auth_group: group } = r.variables
  if (!group) {
    return login_page(r)
  }
  if (r.uri === "/_gateway/welcome") {
    return login(r, group)
  }

  const { Authorization: header = "" } = r.headersIn
  const basic = /^\s*Basic(?:\s|$)/i.test(header)
  const { session, forwarded } = request_cookies(r, group)
  const identity = session ?? (basic ? await authenticate(r, header) : undefined)
  if (!identity?.groups.includes(group)) {
    return login_page(r)
  }

  r.variables["gateway_filtered_authorization"] = basic ? "" : header
  r.variables["gateway_filtered_cookies"] = forwarded
  r.variables["gateway_verified_user"] = identity.user
  r.variables["gateway_verified_groups"] = identity.groups.join(",")
}

export default { access }
