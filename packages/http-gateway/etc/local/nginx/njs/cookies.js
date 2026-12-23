/// <reference path="../../../../../../node_modules/njs-types/ngx_http_js_module.d.ts" />

import { createHmac } from "crypto"
import { parseUser, partition, timingSafeEqual } from "./utils.js"
// @ts-expect-error
import HMAC_SECRET from "/run/credentials/nginx.service/gateway.htpasswd.js"

const hasAccounts = /^[^#:\s][^:\r\n]*:[^:\s]+/m.test(HMAC_SECRET.toString())

const ALGORITHM = "sha256"
const COOKIE_NAME = "htpasswd"
const COOKIE_TTL = 60 * 60 * 24 * 7

/** @param {string} header */
const cookies = function* (header) {
  for (const part of header.split(";")) {
    const raw = part.trim()
    const pair = partition(raw, "=")
    if (!pair) continue
    const [name, value] = pair
    if (name) yield { name: name.trim(), value: value.trim(), raw }
  }
  return
}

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

/** @param {NginxHTTPRequest} r */
const isSecure = (r) => (r.variables.scheme ?? "").toLowerCase() !== "http"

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

/** @param {NginxHTTPRequest} r */
const cookieDomain = (r) => r.variables["optimistic_host"] ?? ""

/** @param {NginxHTTPRequest} r */
export const cookieUser = (r) => {
  if (!hasAccounts) {
    return undefined
  }
  const domain = cookieDomain(r)
  const name = cookieName(isSecure(r))
  for (const cookie of cookies(r.headersIn["Cookie"] ?? "")) {
    if (cookie.name !== name) continue
    const plain = decodeCookieValue(domain, cookie.value)
    const [username, expiry] = partition(plain ?? "", ":", true) ?? []
    const exp = Number(expiry)
    const user = parseUser(username ?? "")
    switch (true) {
      case !Number.isFinite(exp):
      case exp <= Date.now():
      case user === undefined:
        continue
      default:
        return user
    }
  }
  return undefined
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

/**
 * @param {NginxHTTPRequest} r
 * @param {string} user
 */
export const setSession = (r, user) => {
  if (!hasAccounts) {
    return
  }
  r.headersOut["Set-Cookie"] = [buildCookie(r, user, COOKIE_TTL)]
}

/** @param {NginxHTTPRequest} r */
export const clearSession = (r) => {
  r.headersOut["Set-Cookie"] = [
    buildCookie(r, "", 0, false),
    buildCookie(r, "", 0, true),
  ]
}

/** @param {NginxHTTPRequest} r */
export const upstreamCookie = (r) => {
  const forwarded = []
  for (const { name, raw } of cookies(r.headersIn["Cookie"] ?? "")) {
    if (!sessionCookies.has(name)) forwarded.push(raw)
  }
  return forwarded.join("; ")
}
