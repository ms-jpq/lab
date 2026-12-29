/// <reference path="../../../../../../node_modules/njs-types/ngx_http_js_module.d.ts" />

import { createHmac } from "crypto"

/**
 * @param {string} context
 * @param {Buffer} plain
 */
const signed_bytes = (context, plain) =>
  Buffer.concat([Buffer.from(`\x00${context}\x00`), plain])

/** @param {NginxHTTPRequest} r */
export const is_secure = (r) =>
  (r.variables.scheme ?? "").toLowerCase() !== "http"

/** @param {string} value */
export const escape_html = (value) =>
  value
    .replace(/&/g, "&amp;")
    .replace(/"/g, "&quot;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")

/** @param {NginxHeadersOut[string]} v */
export const string_or_empty = (v) => (typeof v === "string" ? v : "")

/** @param {NginxHeadersOut[string]} v */
export const array_values = (v) =>
  (Array.isArray(v) ? v : (v ?? "").split(","))
    .map((v) => v.trim())
    .filter((v) => v)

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
  const signature = Buffer.from(
    createHmac("sha256", key).update(signed_bytes(context, plain)).digest(),
  )
  return `${signature.toString("base64")}.${plain.toString("base64")}`
}

/**
 * @param {Buffer} key
 * @param {string} context
 * @param {string} value
 */
export const verified_json = async (key, context, value) => {
  const parts = partition(value, ".")
  if (!parts) {
    return undefined
  }
  const [signature, payload] = parts
  const sig = Buffer.from(signature, "base64")
  const plain = Buffer.from(payload, "base64")
  const hmac = await crypto.subtle.importKey(
    "raw",
    key,
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["verify"],
  )
  const valid = await crypto.subtle.verify(
    "HMAC",
    hmac,
    sig,
    signed_bytes(context, plain),
  )
  if (!valid) {
    return undefined
  }

  try {
    return JSON.parse(plain.toString())
  } catch {
    return undefined
  }
}
