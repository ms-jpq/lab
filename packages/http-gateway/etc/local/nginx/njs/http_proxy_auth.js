/// <reference path="../../../../../../node_modules/njs-types/ngx_http_js_module.d.ts" />

import qs from "querystring"
import {
  clearSession,
  cookieUser,
  setSession,
  upstreamCookie,
} from "./cookies.js"
import {
  escapeHtml,
  hostPathGlobToRegExp,
  localRedirect,
  parseUser,
  partition,
  stringOrEmpty,
} from "./utils.js"
// @ts-expect-error
import allow from "/run/credentials/nginx.service/allowlist.nginx.js"

const SUBREQ = "/-_-validate"

/** @type {RegExp[]} */
const ALLOW_REX = allow.map(hostPathGlobToRegExp)

/** @param {string} host_path */
const matchAllow = (host_path) => ALLOW_REX.some((re) => re.test(host_path))

/** @param {NginxHTTPRequest} r */
const basicUser = async (r) => {
  const header = r.headersIn["Authorization"]
  if (!header) {
    return undefined
  }

  const [scheme, credentials] = partition(header, " ") ?? []
  if (scheme?.toLowerCase() !== "basic" || credentials === undefined) {
    return undefined
  }
  const creds = credentials.trim()
  if (!(await validate(r, creds))) {
    return undefined
  }

  const decoded = Buffer.from(creds, "base64").toString()
  const [username] = partition(decoded, ":") ?? []
  return username === undefined ? undefined : parseUser(username)
}

/**
 * @param {NginxHTTPRequest} r
 * @param {string} creds
 */
const validate = async (r, creds) => {
  const ip = r.remoteAddress ?? ""
  r.variables["htpasswd_authz"] = `Basic ${creds}`
  r.variables["htpasswd_ip"] = ip === "unix:" ? "::" : ip

  const { status } = await r.subrequest(SUBREQ, { method: "GET" })
  return status >= 200 && status < 300
}

export default {
  upstreamCookie,

  /** @param {NginxHTTPRequest} r */
  gate: async (r) => {
    const uri =
      (r.variables.host ?? "") +
      (r.variables["htpasswd_request_uri"] ?? r.variables.uri ?? "/")

    if (matchAllow(uri)) {
      return r.return(204)
    }

    const user = cookieUser(r) ?? (await basicUser(r))
    if (user !== undefined) {
      r.headersOut["X-Forwarded-User"] = user
      return r.return(204)
    }

    const accept = (r.headersIn["Accept"] ?? "").toLowerCase()
    if (!accept.includes("html")) {
      r.headersOut["WWW-Authenticate"] = 'Basic realm="-"'
    }
    return r.return(401)
  },

  /** @param {NginxHTTPRequest} r */
  logout: (r) => {
    clearSession(r)
    return r.return(307, "/")
  },

  /** @param {NginxHTTPRequest} r */
  login: async (r) => {
    const origin = `${r.variables.scheme}://${r.variables.host}`
    const ref = r.headersIn["Referer"] ?? ""
    const requestOrigin = r.headersIn["Origin"]
    const sameOrigin = requestOrigin
      ? requestOrigin === origin
      : ref.startsWith(origin + "/")

    if (!sameOrigin) {
      return r.return(403)
    }

    const {
      username: rawUsername,
      password: rawPassword,
      redirect: rawRedirect,
    } = qs.parse(r.requestText ?? "")
    const username = stringOrEmpty(rawUsername).replace(/\s+/g, "")
    const redirect = localRedirect(stringOrEmpty(rawRedirect), origin)
    const password = stringOrEmpty(rawPassword)
    const creds = Buffer.from(`${username}:${password}`).toString("base64")
    if (!(await validate(r, creds))) {
      r.variables["htpasswd_redirect"] = escapeHtml(redirect)
      return r.return(401)
    }

    setSession(r, username)
    return r.return(303, redirect)
  },
}
