/// <reference path="../../../../../../node_modules/njs-types/ngx_http_js_module.d.ts" />

import { cookies, is_secure, sign_json, verified_json } from "./utils.js"

// @ts-expect-error
import HMAC_SECRET from "/run/credentials/nginx.service/gateway.session.js"

const COOKIE_NAME = "gateway"
const COOKIE_TTL = 60 * 60 * 24 * 7

/** @param {boolean} secure */
const cookie_name = (secure) =>
  secure ? `__Secure-${COOKIE_NAME}` : COOKIE_NAME

const session_cookies = new Set([cookie_name(true), cookie_name(false)])

/**
 * @param {string} domain
 * @param {string} value
 */
const decode_session = (domain, value) => {
  const { user, groups, exp } = verified_json(HMAC_SECRET, domain, value) ?? {}
  if (!Number.isFinite(exp) || exp <= Date.now()) {
    return undefined
  }
  if (typeof user !== "string" || !user || !Array.isArray(groups)) {
    return undefined
  }
  return { user, groups }
}

/** @param {NginxHTTPRequest} r */
const cookie_domain = (r) => r.variables["optimistic_host"] ?? ""

/**
 * @param {NginxHTTPRequest} r
 * @param {string} group
 */
export const cookie_identity = (r, group) => {
  const domain = cookie_domain(r)
  const name = cookie_name(is_secure(r))
  for (const { name: key, value } of cookies(r)) {
    if (key !== name) {
      continue
    }
    const identity = decode_session(domain, value)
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
const build_cookie = (r, identity, secure = is_secure(r)) => {
  const ttl = identity ? COOKIE_TTL : 0
  const domain = cookie_domain(r)
  const exp = Date.now() + ttl * 1000
  const value = identity
    ? sign_json(HMAC_SECRET, domain, { ...identity, exp })
    : ""

  return [
    `${cookie_name(secure)}=${value}`,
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
export const set_session = (r, identity) => {
  r.headersOut["Set-Cookie"] = [build_cookie(r, identity)]
}

/** @param {NginxHTTPRequest} r */
export const clear_session = (r) => {
  r.headersOut["Set-Cookie"] = [
    build_cookie(r, undefined, false),
    build_cookie(r, undefined, true),
  ]
}

/** @param {NginxHTTPRequest} r */
export const filtered_cookies = (r) => {
  const forwarded = []
  for (const { name, raw } of cookies(r)) {
    if (!session_cookies.has(name)) {
      forwarded.push(raw)
    }
  }
  return forwarded.join("; ")
}
