/// <reference path="../../../../../../node_modules/njs-types/ngx_http_js_module.d.ts" />

import { escapeHtml } from "./utils.js"

export default {
  /** @param {NginxHTTPRequest} r */
  redirect: (r) => escapeHtml(r.variables.request_uri ?? "/"),

  /** @param {NginxHTTPRequest} r */
  user: (r) => escapeHtml(r.variables["upstream_http_x_auth_user"] ?? ""),
}
