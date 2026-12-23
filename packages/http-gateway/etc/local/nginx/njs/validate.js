/// <reference path="../../../../../../node_modules/njs-types/ngx_http_js_module.d.ts" />

/**
 * @param {NginxHTTPRequest} r
 * @param {string} creds
 */
export const validate = async (r, creds) => {
  const ip = r.remoteAddress ?? ""
  r.variables["htpasswd_authz"] = `Basic ${creds}`
  r.variables["htpasswd_ip"] = ip === "unix:" ? "::" : ip

  const { status } = await r.subrequest("/-_-validate", { method: "GET" })
  return status >= 200 && status < 300
}

/**
 * @param {NginxHTTPRequest} r
 * @param {string} username
 * @param {string} password
 */
export const validatePassword = (r, username, password) =>
  validate(r, Buffer.from(`${username}:${password}`).toString("base64"))
