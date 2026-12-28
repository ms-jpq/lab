/// <reference path="../../../../../../node_modules/njs-types/ngx_http_js_module.d.ts" />

import { cookies, isSecure, signJSON, verifiedJSON } from "./utils.js"
// @ts-expect-error
import HMAC_SECRET from "/run/credentials/nginx.service/gateway.session.js"

const COOKIE_NAME = "gateway"
const COOKIE_TTL = 60 * 60 * 24 * 7

/** @param {boolean} secure */
const cookieName = (secure) =>
  secure ? `__Secure-${COOKIE_NAME}` : COOKIE_NAME

const sessionCookies = new Set([cookieName(true), cookieName(false)])

/**
 * @param {string} domain
 * @param {string} value
 */
const decodeSession = (domain, value) => {
  const { user, groups, exp } = verifiedJSON(HMAC_SECRET, domain, value) ?? {}
  if (!Number.isFinite(exp) || exp <= Date.now()) {
    return undefined
  }
  if (typeof user !== "string" || !user || !Array.isArray(groups)) {
    return undefined
  }
  return { user, groups }
}

/** @param {NginxHTTPRequest} r */
const cookieDomain = (r) => r.variables["optimistic_host"] ?? ""

/**
 * @param {NginxHTTPRequest} r
 * @param {string} group
 */
export const cookieIdentity = (r, group) => {
  const domain = cookieDomain(r)
  const name = cookieName(isSecure(r))
  for (const { name: key, value } of cookies(r)) {
    if (key !== name) {
      continue
    }
    const identity = decodeSession(domain, value)
    if (identity?.groups.includes(group)) {
      return identity
    }
  }
  return undefined
}

/**
 * @param {NginxHTTPRequest} r
 * @param {{user:string, groups:string[]} | undefined} identity
 * @param {boolean} [secure]
 */
const buildCookie = (r, identity, secure = isSecure(r)) => {
  const ttl = identity ? COOKIE_TTL : 0
  const domain = cookieDomain(r)
  const exp = Date.now() + ttl * 1000
  const value = identity
    ? signJSON(HMAC_SECRET, domain, { ...identity, exp })
    : ""

  return [
    `${cookieName(secure)}=${value}`,
    `Domain=${domain}`,
    `Expires=${new Date(exp).toUTCString()}`,
    `Max-Age=${ttl}`,
    "Path=/",
    "SameSite=Strict",
    "HttpOnly",
    ...(secure ? ["Secure"] : []),
  ].join("; ")
}

/**
 * @param {NginxHTTPRequest} r
 * @param {{user:string, groups:string[]}} identity
 */
export const setSession = (r, identity) => {
  r.headersOut["Set-Cookie"] = [buildCookie(r, identity)]
}

/** @param {NginxHTTPRequest} r */
export const clearSession = (r) => {
  r.headersOut["Set-Cookie"] = [
    buildCookie(r, undefined, false),
    buildCookie(r, undefined, true),
  ]
}

/** @param {NginxHTTPRequest} r */
export const filteredCookies = (r) => {
  const forwarded = []
  for (const { name, raw } of cookies(r)) {
    if (!sessionCookies.has(name)) {
      forwarded.push(raw)
    }
  }
  return forwarded.join("; ")
}
