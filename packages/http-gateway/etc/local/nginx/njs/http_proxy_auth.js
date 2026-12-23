/// <reference path="../../../../../../node_modules/njs-types/ngx_http_js_module.d.ts" />

import { createHmac } from "crypto"
import { readFileSync } from "fs"
import qs from "querystring"
import { escapeHtml } from "./login_page.js"
// @ts-expect-error
import allow from "/run/credentials/nginx.service/allowlist.nginx.js"

const ALGORITHM = "sha256"
const SUBREQ = "/-_-validate"
const COOKIE_NAME = "htpasswd"
const COOKIE_TTL = 60 * 60 * 24 * 7 * 2
const LOCAL_PATH_RE = /^\/(?![\/\\])/
const TAB_OR_NEWLINE_RE = /[\t\n\r]/
const INVALID_FORWARDED_USER_CHAR_RE = /[:\x00-\x1f\x7f]/
const secretFile = process.env["HTPASSWD_SECRET_FILE"]
const HMAC_SECRET =
  (secretFile && readFileSync(secretFile, "utf8")) ||
  (() => {
    throw new Error()
  })()

/** @param {string} glob */
const allowPattern = (glob) => {
  const slash = glob.indexOf("/")
  const pattern = Array.from(glob, (char, index) => {
    const wildcard = slash === -1 || index < slash ? "[^/?]" : "."
    switch (char) {
      case "*":
        return wildcard + "*"
      case "?":
        return wildcard
      default:
        return /[.+^${}()|[\]\\]/.test(char) ? "\\" + char : char
    }
  }).join("")
  return new RegExp(`^${pattern}${slash === -1 ? "/.*" : ""}$`)
}

/** @type {RegExp[]} */
const ALLOW_REX = allow.map(allowPattern)

/** @param {string} host_path */
const matchAllow = (host_path) => ALLOW_REX.some((re) => re.test(host_path))

/**
 * @param {string} domain
 * @param {Buffer} plain
 */
const digest = (domain, plain) =>
  Buffer.from(
    createHmac(ALGORITHM, HMAC_SECRET)
      .update(`\x00${domain}\x00`)
      .update(plain)
      .digest(),
  )

/**
 * @param {string} s
 * @param {string} sep
 * @param {boolean} [last]
 * @returns {[string, string] | undefined}
 */
const partition = (s, sep, last) => {
  const i = last ? s.lastIndexOf(sep) : s.indexOf(sep)
  return i < 0 ? undefined : [s.slice(0, i), s.slice(i + sep.length)]
}

/** @param {string} s */
const removeWs = (s) => s.replace(/\s+/g, "")

/** @param {string | string[] | undefined} v */
const stringOrEmpty = (v) => (typeof v === "string" ? v : "")

/** @param {NginxHTTPRequest} r */
const isSecure = (r) => (r.variables.scheme ?? "").toLowerCase() !== "http"

/**
 * @param {Buffer} a
 * @param {Buffer} b
 */
const timingSafeEqual = (a, b) => {
  if (a.length !== b.length) {
    return false
  }
  let mismatch = 0
  for (let i = 0; i < a.length; i++) {
    mismatch |= (a[i] ?? 0) ^ (b[i] ?? 0)
  }
  return mismatch === 0
}

/** @param {boolean} secure */
const cookieName = (secure) =>
  secure ? `__Secure-${COOKIE_NAME}` : COOKIE_NAME

const sessionCookies = new Set([cookieName(true), cookieName(false)])

/**
 * @param {string} domain
 * @param {string} data
 */
const encodeCookieValue = (domain, data) => {
  const buf = Buffer.from(data)
  const sig = digest(domain, buf).toString("base64")
  const plain = buf.toString("base64")
  return `${sig}.${plain}`
}

/**
 * @param {string} domain
 * @param {string} value
 */
const decodeCookieValue = (domain, value) => {
  const sigPlain = partition(value, ".")
  if (!sigPlain) {
    return undefined
  }
  const [signature, payload] = sigPlain
  const sig = Buffer.from(signature, "base64")
  const plain = Buffer.from(payload, "base64")
  return timingSafeEqual(sig, digest(domain, plain))
    ? plain.toString()
    : undefined
}

/** @param {string} user */
const parseUser = (user) =>
  user && user === user.trim() && !INVALID_FORWARDED_USER_CHAR_RE.test(user)
    ? user
    : undefined

/** @param {NginxHTTPRequest} r */
const cookieDomain = (r) => r.variables["optimistic_host"] ?? ""

/** @param {NginxHTTPRequest} r */
const cookieUser = (r) => {
  const domain = cookieDomain(r)
  const name = cookieName(isSecure(r))
  const parts = (r.headersIn["Cookie"] ?? "").split(";")

  return parts.reduce((user, part) => {
    if (user) {
      return user
    }
    const [candidate, value] = partition(part, "=") ?? []
    if (candidate?.trim() !== name || value === undefined) {
      return undefined
    }
    const plain = decodeCookieValue(domain, value.trim())
    if (!plain) {
      return undefined
    }
    const userExp = partition(plain, ":", true)
    if (!userExp) {
      return undefined
    }
    const [username, expiry] = userExp
    const exp = Number(expiry)
    return Number.isFinite(exp) && exp > Date.now()
      ? parseUser(username)
      : undefined
  }, /** @type {string | undefined} */ (undefined))
}

/**
 * @param {NginxHTTPRequest} r
 * @param {string} user
 * @param {number} ttl
 * @param {boolean} [secure]
 */
const buildCookie = (r, user, ttl, secure = isSecure(r)) => {
  const domain = cookieDomain(r)
  const exp = Date.now() + ttl * 1000
  const value = ttl === 0 ? "" : encodeCookieValue(domain, `${user}:${exp}`)

  const morsels = [
    `${cookieName(secure)}=${value}`,
    `Domain=${domain}`,
    `Expires=${new Date(exp).toUTCString()}`,
    `Max-Age=${ttl}`,
    "Path=/",
    "SameSite=Strict",
    "HttpOnly",
    ...(secure ? ["Secure"] : []),
  ]

  return morsels.join("; ")
}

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
  /** @param {NginxHTTPRequest} r */
  upstreamCookie: (r) =>
    (r.headersIn["Cookie"] ?? "")
      .split(";")
      .map((part) => part.trim())
      .filter((part) => {
        const [name] = partition(part, "=") ?? []
        return name && !sessionCookies.has(name.trim())
      })
      .join("; "),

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
    r.headersOut["Set-Cookie"] = [
      buildCookie(r, "", 0, false),
      buildCookie(r, "", 0, true),
    ]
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
    const username = removeWs(stringOrEmpty(rawUsername))

    const requested = stringOrEmpty(rawRedirect)
    const redirectPath = requested.startsWith(origin + "/")
      ? requested.slice(origin.length)
      : requested
    const redirect =
      LOCAL_PATH_RE.test(redirectPath) && !TAB_OR_NEWLINE_RE.test(redirectPath)
        ? redirectPath
        : "/"

    const password = stringOrEmpty(rawPassword)
    const creds = Buffer.from(`${username}:${password}`).toString("base64")
    if (!(await validate(r, creds))) {
      r.variables["htpasswd_redirect"] = escapeHtml(redirect)
      return r.return(401)
    }

    r.headersOut["Set-Cookie"] = [buildCookie(r, username, COOKIE_TTL)]
    return r.return(303, redirect)
  },
}
