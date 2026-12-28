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
  host_path_glob_to_regexp,
  local_redirect,
  same_origin,
  string_or_empty,
} from "./utils.js"

// @ts-expect-error
import allow from "/run/credentials/nginx.service/allowlist.nginx.js"

/** @type {RegExp[]} */
const public_routes = allow.map(host_path_glob_to_regexp)

/** @param {NginxHTTPRequest} r */
const is_public = (r) => {
  const site = (r.variables.host ?? "") + r.uri
  return public_routes.some((pattern) => pattern.test(site))
}

/** @param {NginxHTTPRequest} r */
const access = async (r) => {
  const { auth_group: group } = r.variables
  const { Authorization: header = "" } = r.headersIn

  const bypass = is_public(r)
  r.variables["gateway_filtered_authorization"] = bypass ? header : ""
  r.variables["gateway_filtered_cookies"] = bypass ? filtered_cookies(r) : ""
  if (bypass) {
    return
  }

  const identity = await (async () => {
    if (!group) {
      return undefined
    }
    const session = cookie_identity(r, group)
    if (session || !header) {
      return session
    }
    const account = await authenticate(r, header)
    return account?.groups.includes(group) ? account : undefined
  })()

  if (!identity) {
    r.headersOut["WWW-Authenticate"] = `Basic realm="${group}"`
    return r.return(401)
  }

  r.variables["gateway_verified_user"] = identity.user
  r.variables["gateway_verified_groups"] = identity.groups.join(",")
}

/** @param {NginxHTTPRequest} r */
const login_page = async (
  r,
  redirect = r.variables.request_uri ?? "/",
  user = "",
) => {
  if (!/html/i.test(r.headersIn["Accept"] ?? "")) {
    r.headersOut["WWW-Authenticate"] = 'Basic realm="-"'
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

export default {
  access,
  login_page,

  /** @param {NginxHTTPRequest} r */
  logout: (r) => {
    clear_session(r)
    return r.return(307, "/")
  },

  /** @param {NginxHTTPRequest} r */
  login: async (r) => {
    const origin = same_origin(r)
    if (!origin) {
      return r.return(403)
    }

    const { username, password, redirect } = qs.parse(r.requestText ?? "")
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
  },
}
