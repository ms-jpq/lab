/// <reference path="../../../../../../node_modules/njs-types/ngx_http_js_module.d.ts" />

import { createHmac } from "crypto"

/**
 * @param {Buffer} key
 * @param {string} context
 * @param {Buffer} plain
 */
const digest = (key, context, plain) =>
  Buffer.from(
    createHmac("sha256", key)
      .update(`\x00${context}\x00`)
      .update(plain)
      .digest(),
  )

/** @param {NginxHTTPRequest} r */
export const is_secure = (r) =>
  (r.variables.scheme ?? "").toLowerCase() !== "http"

/**
 * @param {Buffer} a
 * @param {Buffer} b
 */
const timing_safe_equal = (a, b) => {
  if (a.length !== b.length) {
    return false
  }
  let mismatch = 0
  for (let i = 0; i < a.length; i++) {
    mismatch |= (a[i] ?? 0) ^ (b[i] ?? 0)
  }
  return mismatch === 0
}

/** @param {string} glob */
export const host_path_glob_to_regexp = (glob) => {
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

/** @param {string} value */
export const escape_html = (value) =>
  value
    .replace(/&/g, "&amp;")
    .replace(/"/g, "&quot;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")

/** @param {string | string[] | undefined} v */
export const string_or_empty = (v) => (typeof v === "string" ? v : "")

/** @param {NginxHTTPRequest} r */
export const same_origin = (r) => {
  const { scheme, host } = r.variables
  const { Origin: request_origin, Referer: referer = "" } = r.headersIn
  const origin = `${scheme}://${host}`
  const matches = request_origin
    ? request_origin === origin
    : referer.startsWith(origin + "/")
  return matches ? origin : undefined
}

const LOCAL_PATH_RE = /^\/(?![\/\\])/

/**
 * @param {string} requested
 * @param {string} origin
 */
export const local_redirect = (requested, origin) => {
  const url = requested.replace(/[\t\n\r]/g, "")
  const path = url.startsWith(origin + "/") ? url.slice(origin.length) : url

  return LOCAL_PATH_RE.test(path) ? path : "/"
}

/**
 * @param {NginxHeadersOut[string]} user
 * @param {NginxHeadersOut[string]} raw_groups
 */
export const parse_identity = (user, raw_groups) => ({
  user: string_or_empty(user),
  groups: (Array.isArray(raw_groups)
    ? raw_groups
    : (raw_groups ?? "").split(",")
  ).filter((g) => g),
})

/**
 * @param {string} s
 * @param {string} sep
 * @returns {[string, string] | undefined}
 */
const partition = (s, sep) => {
  const i = s.indexOf(sep)
  return i < 0 ? undefined : [s.slice(0, i), s.slice(i + sep.length)]
}

/** @param {NginxHTTPRequest} r */
export const cookies = function* (r) {
  const header = r.headersIn["Cookie"] ?? ""
  for (const part of header.split(";")) {
    const raw = part.trim()
    const pair = partition(raw, "=")
    if (!pair) {
      continue
    }
    const [name, value] = pair
    if (name) {
      yield { name: name.trim(), value: value.trim(), raw }
    }
  }
  return
}

/**
 * @param {Buffer} key
 * @param {string} context
 * @param {object} data
 */
export const sign_json = (key, context, data) => {
  const plain = Buffer.from(JSON.stringify(data))
  const signature = digest(key, context, plain)
  return `${signature.toString("base64")}.${plain.toString("base64")}`
}

/**
 * @param {Buffer} key
 * @param {string} context
 * @param {string} value
 */
export const verified_json = (key, context, value) => {
  const parts = partition(value, ".")
  if (!parts) {
    return undefined
  }
  const [signature, payload] = parts
  const sig = Buffer.from(signature, "base64")
  const plain = Buffer.from(payload, "base64")
  if (!timing_safe_equal(sig, digest(key, context, plain))) {
    return undefined
  }

  try {
    return JSON.parse(plain.toString())
  } catch {
    return undefined
  }
}
