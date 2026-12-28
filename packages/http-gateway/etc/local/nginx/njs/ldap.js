/// <reference path="../../../../../../node_modules/njs-types/ngx_http_js_module.d.ts" />

import { array_values, string_or_empty } from "./utils.js"

/**
 * @param {NginxHTTPRequest} r
 * @param {string} auth_header
 */
export const authenticate = async (r, auth_header) => {
  r.variables["gateway_authz"] = auth_header

  const {
    status,
    headersOut: { "X-Forwarded-User": user, "X-Forwarded-Groups": groups },
  } = await r.subrequest("/_gateway/ldap", {
    method: "GET",
  })

  if (status !== 204) {
    return undefined
  }

  return { user: string_or_empty(user), groups: array_values(groups) }
}

/**
 * @param {NginxHTTPRequest} r
 * @param {string} username
 * @param {string} password
 */
export const authenticate_password = (r, username, password) => {
  const token = Buffer.from(`${username}:${password}`).toString("base64")
  return authenticate(r, `Basic ${token}`)
}
