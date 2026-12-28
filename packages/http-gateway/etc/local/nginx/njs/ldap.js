/// <reference path="../../../../../../node_modules/njs-types/ngx_http_js_module.d.ts" />

import { parseIdentity } from "./utils.js"

/**
 * @param {NginxHTTPRequest} r
 * @param {string} authorization
 * @param {string} group
 */
export const authenticate = async (r, authorization, group = "gateway") => {
  r.variables["gateway_authz"] = authorization
  const { status, headersOut } = await r.subrequest("/_gateway/ldap", {
    method: "GET",
  })
  if (status !== 204) {
    return undefined
  }
  return parseIdentity(
    headersOut["X-Forwarded-User"],
    headersOut["X-Forwarded-Groups"],
    group,
  )
}

/**
 * @param {NginxHTTPRequest} r
 * @param {string} username
 * @param {string} password
 */
export const authenticatePassword = (r, username, password) => {
  const token = Buffer.from(`${username}:${password}`).toString("base64")
  return authenticate(r, `Basic ${token}`)
}
