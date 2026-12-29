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

/** @typedef {{user: string, groups: string[]}} Identity */

/** @param {NginxHTTPRequest} r */
const cookie_domain = (r) => r.variables["optimistic_host"] ?? ""

/**
 * @param {NginxHTTPRequest} r
 * @param {{verify: boolean}} options
 * @returns {Promise<{sessions: Identity[], forwarded: string}>}
 */
export const request_cookies = async (r, { verify }) => {
  const name = verify ? cookie_name(is_secure(r)) : undefined
  const forwarded = []
  const sessions = []

  for (const { name: key, value, raw } of cookies(r)) {
    if (!session_cookies.has(key)) {
      forwarded.push(raw)
      continue
    }
    if (key !== name) {
      continue
    }
    const { user, groups, exp } =
      (await verified_json(HMAC_SECRET, cookie_domain(r), value)) ?? {}

    if (!Number.isFinite(exp) || exp <= Date.now()) {
      continue
    }
    if (typeof user !== "string" || !user) {
      continue
    }
    if (Array.isArray(groups)) {
      sessions.push({ user, groups })
    }
  }
  return { sessions, forwarded: forwarded.join("; ") }
}

/**
 * @param {NginxHTTPRequest} r
 * @param {Identity | undefined} identity
 * @param {boolean} secure
 */
const build_cookie = (r, identity, secure) => {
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
 * @param {Identity} identity
 */
export const set_session = (r, identity) => {
  r.headersOut["Set-Cookie"] = [build_cookie(r, identity, is_secure(r))]
}

/** @param {NginxHTTPRequest} r */
export const clear_session = (r) => {
  r.headersOut["Set-Cookie"] = [
    build_cookie(r, undefined, false),
    build_cookie(r, undefined, true),
  ]
}
