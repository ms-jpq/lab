/// <reference path="../../../../../../node_modules/njs-types/ngx_http_js_module.d.ts" />

/** @param {string} value */
export const escapeHtml = (value) =>
  value
    .replace(/&/g, "&amp;")
    .replace(/"/g, "&quot;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")

export default {
  /** @param {NginxHTTPRequest} r */
  redirect: (r) => escapeHtml(r.variables.request_uri ?? "/"),

  /** @param {NginxHTTPRequest} r */
  user: (r) => escapeHtml(r.variables["upstream_http_x_auth_user"] ?? ""),
}
