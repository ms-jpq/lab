/**
 * @param {Buffer} a
 * @param {Buffer} b
 */
export const timingSafeEqual = (a, b) => {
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
export const hostPathGlobToRegExp = (glob) => {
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
export const escapeHtml = (value) =>
  value
    .replace(/&/g, "&amp;")
    .replace(/"/g, "&quot;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")

/** @param {string | string[] | undefined} v */
export const stringOrEmpty = (v) => (typeof v === "string" ? v : "")

const LOCAL_PATH_RE = /^\/(?![\/\\])/

/**
 * @param {string} requested
 * @param {string} origin
 */
export const localRedirect = (requested, origin) => {
  const url = requested.replace(/[\t\n\r]/g, "")
  const path = url.startsWith(origin + "/") ? url.slice(origin.length) : url

  return LOCAL_PATH_RE.test(path) ? path : "/"
}

/**
 * @param {NginxHeadersOut[string]} user
 * @param {NginxHeadersOut[string]} rawGroups
 */
export const parseIdentity = (user, rawGroups) => ({
  user: stringOrEmpty(user),
  groups:
    typeof rawGroups === "string" ? rawGroups.split(",") : (rawGroups ?? []),
})
