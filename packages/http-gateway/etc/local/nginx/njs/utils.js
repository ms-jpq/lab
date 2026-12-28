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

const INVALID_IDENTITY_CHAR_RE = /[:\x00-\x1f\x7f]/

/** @param {string} user */
export const parseUser = (user) =>
  user && user === user.trim() && !INVALID_IDENTITY_CHAR_RE.test(user)
    ? user
    : undefined

/**
 * @param {NginxHeadersOut[string]} user
 * @param {NginxHeadersOut[string]} groups
 * @param {string} group
 */
export const parseIdentity = (user, groups, group) => {
  if (typeof user !== "string" || !parseUser(user)) {
    return undefined
  }
  if (typeof groups !== "string" || INVALID_IDENTITY_CHAR_RE.test(groups)) {
    return undefined
  }
  if (!groups.split(",").includes(group)) {
    return undefined
  }
  return { user, groups }
}

const LOCAL_PATH_RE = /^\/(?![\/\\])/
const TAB_OR_NEWLINE_RE = /[\t\n\r]/

/**
 * @param {string} requested
 * @param {string} origin
 */
export const localRedirect = (requested, origin) => {
  const path = requested.startsWith(origin + "/")
    ? requested.slice(origin.length)
    : requested

  return LOCAL_PATH_RE.test(path) && !TAB_OR_NEWLINE_RE.test(path) ? path : "/"
}
