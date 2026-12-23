import { deepEqual, equal, match, ok } from "node:assert/strict"
import { execFileSync, spawn } from "node:child_process"
import { createHmac, randomBytes } from "node:crypto"
import { once } from "node:events"
import { existsSync, readFileSync } from "node:fs"
import { mkdir, mkdtemp, rm, writeFile } from "node:fs/promises"
import { type IncomingHttpHeaders, request as http } from "node:http"
import { request as https } from "node:https"
import { tmpdir } from "node:os"
import { connect } from "node:net"
import { join, resolve } from "node:path"
import { text } from "node:stream/consumers"
import { after, before, test } from "node:test"
import { setTimeout } from "node:timers/promises"

const dir = await mkdtemp(join(tmpdir(), "njs-"))
let child: ReturnType<typeof spawn> | undefined
const stop = async (): Promise<void> => {
  if (child && child.exitCode === null && child.signalCode === null) {
    child.kill()
    await once(child, "exit")
  }
}
after(async () => {
  await stop()
  await rm(dir, { recursive: true, force: true })
})
const host = "dogs.test"
const login = "/-_-auth-_-/-_-"
const password = randomBytes(16).toString("hex")
const basic = "Basic " + Buffer.from("spot:" + password).toString("base64")
const gateway = "packages/http-gateway/etc/local/nginx"
const nginx = "packages/nginx/etc/local/nginx"

before(async () => {
  execFileSync("openssl", [
    "req",
    "-x509",
    "-newkey",
    "ec",
    "-pkeyopt",
    "ec_paramgen_curve:P-256",
    "-noenc",
    "-subj",
    "/CN=dogs.test",
    "-addext",
    "subjectAltName=DNS:dogs.test,DNS:cats.test",
    "-keyout",
    join(dir, "key"),
    "-out",
    join(dir, "cert"),
  ])
  const files = [
    [gateway, "auth.nginx"],
    [gateway, "js_import.nginx"],
    [gateway, "auth/index.html"],
    [gateway, "include/validate.nginx"],
    [gateway, "http.d/0-auth.nginx"],
    [gateway, "http.d/1-http-gateway.nginx"],
    [gateway, "njs/cookies.js"],
    [gateway, "njs/http_proxy_auth.js"],
    [gateway, "njs/login_page.js"],
    [gateway, "njs/utils.js"],
    [nginx, "http.d/0-optimistic-host.nginx"],
    [nginx, "http.d/0-js.nginx"],
    [nginx, "http.d/0-proxy-headers.nginx"],
    [nginx, "include/proxy-nginx.nginx"],
  ] as const
  for (const sub of ["http.d", "njs", "auth", "include"])
    await mkdir(join(dir, sub))
  for (const [base, file] of files) {
    const source = readFileSync(join(base, file), "utf8")
      .replaceAll("/etc/local/nginx", dir)
      .replaceAll("/run/credentials/nginx.service", dir)
      .replaceAll("/run/local/nginx", dir)
      .replace(
        /listen\s+\[::\]:443 .*ssl reuseport;/,
        `listen unix:${dir}/tls ssl;`,
      )
      .replace(
        /listen\s+\[::\]:443 .*quic reuseport;/,
        `listen unix:${dir}/http;`,
      )
    ok(!/^\s*listen\s+(?!unix:)\S/m.test(source), "expected private sockets")
    await writeFile(join(dir, file), source)
  }
  await writeFile(
    join(dir, "allowlist.nginx.js"),
    'export default ["dogs.test/public/*"]',
  )
  await writeFile(
    join(dir, "nginx.conf"),
    `
    daemon off;
    master_process off;
    pid nginx.pid;
    error_log stderr crit;
    events {}
    stream {
      error_log stderr error;
      include "${resolve(nginx, "stream.d/0-js.nginx")}";
      js_import ssh_proxy from "${resolve("packages/openvpn-server/etc/local/nginx/njs/ssh_proxy.js")}";
      js_var $x_ssh_detect;
      server {
        listen unix:${dir}/stream;
        preread_timeout 2s;
        js_preread ssh_proxy.detect;
        return $x_ssh_detect;
      }
    }
    http {
      types { text/html html; }
      access_log off;
      client_body_temp_path body;
      proxy_temp_path proxy;
      fastcgi_temp_path fastcgi;
      uwsgi_temp_path uwsgi;
      scgi_temp_path scgi;
      ssl_certificate cert;
      ssl_certificate_key key;
      map $http_upgrade $connection_upgrade { default upgrade; '' ""; }
      include http.d/*.nginx;
      server {
        listen unix:${dir}/gateway-https.sock;
        return 200 "$http_x_forwarded_user|$http_authorization|$http_cookie";
      }
    }
  `,
  )
  await start()
})

const accounts = `spot:{PLAIN}${password}\n`
const sessionCookie = (payload: string, key = accounts): string => {
  const signature = createHmac("sha256", key)
    .update(`\x00${host}\x00${payload}`)
    .digest("base64")
  return `__Secure-htpasswd=${signature}.${Buffer.from(payload).toString("base64")}`
}
const future = Date.now() + 3_600_000
const validSession = sessionCookie(`spot:${future}`)

const start = async (htpasswd = accounts): Promise<void> => {
  const credentials = join(dir, "machines/test/etc/local/credentials")
  await mkdir(credentials, { recursive: true })
  await writeFile(join(credentials, "gateway.htpasswd"), htpasswd)
  const secret = execFileSync(
    "m4",
    [
      "--prefix-builtins",
      "--fatal-warnings",
      "-DENV_MACHINE=test",
      resolve("packages/unix/share/m4/prelude.m4"),
      resolve(gateway, "../credentials/gateway.htpasswd.m4.js"),
    ],
    { cwd: dir },
  )
  await writeFile(join(dir, "gateway.htpasswd.js"), secret)
  await writeFile(join(dir, "gateway.htpasswd"), htpasswd)
  child = spawn("nginx", ["-p", dir, "-c", "nginx.conf", "-e", "stderr"], {
    stdio: "inherit",
  })
  for (let i = 0; i < 500; i++) {
    if (existsSync(join(dir, "tls"))) return
    equal(child.exitCode, null, "nginx stopped during startup")
    await setTimeout(10)
  }
  throw new Error("nginx did not start")
}

type Options = {
  headers?: Record<string, string>
  body?: string
  secure?: boolean
  hostname?: string
}
type Response = { status: number; headers: IncomingHttpHeaders; body: string }
const send = async (
  path: string,
  { headers, body, secure = true, hostname = host }: Options = {},
): Promise<Response> =>
  new Promise((resolve, reject) => {
    const req = (secure ? https : http)(
      {
        agent: false,
        path,
        hostname,
        ca: readFileSync(join(dir, "cert")),
        socketPath: join(dir, secure ? "tls" : "http"),
        method: body === undefined ? "GET" : "POST",
        headers: { host: hostname, ...headers },
      },
      (res) => {
        text(res).then(
          (content) =>
            resolve({
              status: res.statusCode ?? 0,
              headers: res.headers,
              body: content,
            }),
          reject,
        )
      },
    )
    req.on("error", reject)
    req.setTimeout(5000, () => req.destroy(new Error("nginx timeout")))
    req.end(body)
  })

const form = (redirect = "/", pass = password): string =>
  new URLSearchParams({ username: "spot", password: pass, redirect }).toString()

test("private requests require validation", async () => {
  const res = await send("/private", {
    headers: { "X-Forwarded-User": "guest" },
  })
  equal(res.status, 401)
  equal(res.headers["www-authenticate"], 'Basic realm="-"')
})
test("the allowlist applies to its configured host and path", async () => {
  equal((await send("/public/dogs")).status, 200)
  equal((await send("/public/dogs", { hostname: "cats.test" })).status, 401)
  equal((await send("/publicity")).status, 401)
  equal((await send("/private?next=/public/dogs")).status, 401)
  equal((await send("/public")).status, 401)
})
test("public routes receive no claimed identity or session cookies", async () => {
  const res = await send("/public/dogs", {
    headers: {
      "X-Forwarded-User": "guest",
      Cookie: `theme=dark; ${validSession}; htpasswd=old`,
    },
  })
  equal(res.status, 200)
  equal(res.body, "||theme=dark")
})
for (const [reason, Authorization] of [
  ["missing credentials", "Basic"],
  ["wrong scheme", "Bearer " + basic.slice(6)],
  ["wrong password", "Basic " + Buffer.from("spot:wrong").toString("base64")],
  ["missing password", "Basic " + Buffer.from("spot:").toString("base64")],
] as const) {
  test(`private route denies ${reason}`, async () => {
    const res = await send("/private", {
      headers: { Authorization, "X-Forwarded-User": "guest" },
    })
    equal(res.status, 401)
    equal(res.headers["www-authenticate"], 'Basic realm="-"')
    equal(res.headers["set-cookie"], undefined)
  })
}
test("only the verified identity reaches the backend", async () => {
  const res = await send("/private", {
    headers: {
      Authorization: basic,
      "X-Forwarded-User": "guest",
      Cookie: "theme=dark; htpasswd=old; __Secure-htpasswd=old; lang=en",
    },
  })
  equal(res.status, 200)
  equal(res.body, "spot||theme=dark; lang=en")
})
for (const [reason, headers] of [
  ["missing origin and referer", {}],
  [
    "foreign origin despite local referer",
    { Origin: "https://cats.test", Referer: "https://dogs.test/" },
  ],
  ["opaque origin", { Origin: "null" }],
  ["different scheme", { Origin: "http://dogs.test" }],
  ["different port", { Origin: "https://dogs.test:8443" }],
  ["foreign referer", { Referer: "https://cats.test/" }],
  [
    "referer with a shared host prefix",
    { Referer: "https://dogs.test.cats.test/" },
  ],
] as const) {
  test(`login rejects ${reason}`, async () => {
    const res = await send(login, { headers, body: form() })
    equal(res.status, 403)
    equal(res.headers["set-cookie"], undefined)
  })
}
for (const [reason, body] of [
  ["wrong password", form("/", "wrong")],
  ["empty form", ""],
  ["missing username", new URLSearchParams({ password }).toString()],
  ["missing password", "username=spot"],
  ["duplicate username", form() + "&username=guest"],
  ["duplicate password", form() + "&password=wrong"],
] as const) {
  test(`login denies ${reason}`, async () => {
    const res = await send(login, {
      headers: { Origin: "https://dogs.test" },
      body,
    })
    equal(res.status, 401)
    equal(res.headers["set-cookie"], undefined)
  })
}
test("failed browser login shows the form again with the original destination", async () => {
  const res = await send(login, {
    headers: { Origin: "https://dogs.test", Accept: "text/html" },
    body: form("/private?a=1&b=2", "wrong"),
  })
  equal(res.status, 401)
  equal(res.headers["set-cookie"], undefined)
  equal(res.headers["www-authenticate"], undefined)
  match(res.body, /name="password"/)
  match(res.body, /value="\/private\?a=1&amp;b=2"/)
})
test("secure sessions are host bound and excluded from upstream cookies", async () => {
  const res = await send(login, {
    headers: { Origin: "https://dogs.test" },
    body: form("/profile"),
  })
  equal(res.status, 303)
  equal(res.headers.location, "https://dogs.test/profile")
  const cookie = res.headers["set-cookie"]?.[0]
  ok(cookie)
  match(cookie, /^__Secure-htpasswd=/)
  for (const flag of [
    "Secure",
    "HttpOnly",
    "SameSite=Strict",
    "Path=/",
    "Domain=dogs.test",
    "Max-Age=604800",
  ])
    ok(cookie.split("; ").includes(flag))
  const headers = { Cookie: cookie.split(";")[0] ?? "" }
  const valid = await send("/private", { headers })
  equal(valid.status, 200)
  equal(valid.body, "spot||")
  const mixed = await send("/private", {
    headers: {
      Cookie: `__Secure-htpasswd=invalid; theme=dark==; ${headers.Cookie}; lang=en`,
    },
  })
  equal(mixed.status, 200)
  equal(mixed.body, "spot||theme=dark==; lang=en")
  equal(
    (await send("/private", { headers, hostname: "cats.test" })).status,
    401,
  )
  equal((await send("/private", { headers, secure: false })).status, 401)
})
test("sessions survive restarts until the gateway account list changes", async () => {
  const res = await send(login, {
    headers: { Origin: "https://dogs.test" },
    body: form(),
  })
  const Cookie = res.headers["set-cookie"]?.[0]?.split(";")[0]
  ok(Cookie)
  const probe = () => send("/private", { headers: { Cookie } })
  await stop()
  await start()
  equal((await probe()).status, 200)
  await stop()
  try {
    await start(accounts + "rover:{PLAIN}bones\n")
    equal((await probe()).status, 401)
    equal(
      (await send("/private", { headers: { Authorization: basic } })).status,
      200,
    )
  } finally {
    await stop()
    await start()
  }
})
test("an empty account list leaves public routes available and denies login", async () => {
  await stop()
  try {
    await start("")
    equal((await send("/public/dogs")).status, 200)
    const Cookie = sessionCookie(`spot:${Date.now() + 60_000}`, "")
    equal((await send("/private", { headers: { Cookie } })).status, 401)
    const res = await send(login, {
      headers: { Origin: "https://dogs.test" },
      body: form(),
    })
    equal(res.status, 401)
    equal(res.headers["set-cookie"], undefined)
    const headers = { Authorization: basic }
    equal((await send("/private", { headers })).status, 401)
  } finally {
    await stop()
    await start()
  }
})
for (const [redirect, path] of [
  ["/profile?dog=spot&age=3", "/profile?dog=spot&age=3"],
  ["https://dogs.test/home", "/home"],
  ["https://cats.test/", "/"],
  ["//cats.test", "/"],
  ["https://dogs.test//cats.test", "/"],
  ["/\\cats.test", "/"],
  ["http://dogs.test/home", "/"],
  ["https://dogs.test.cats.test/home", "/"],
  ["relative", "/"],
  ["", "/"],
  ["/home\tpage", "/"],
  ["/home\npage", "/"],
  ["/home\rpage", "/"],
] as const) {
  test(`login keeps redirect ${JSON.stringify(redirect)} local`, async () => {
    const res = await send(login, {
      headers: { Referer: "https://dogs.test/" },
      body: form(redirect),
    })
    equal(res.status, 303)
    equal(res.headers.location, "https://dogs.test" + path)
  })
}
test("logout clears both cookies", async () => {
  const res = await send("/die/die/die")
  equal(res.status, 307)
  const cookies = res.headers["set-cookie"] ?? []
  deepEqual(
    cookies.map((value) => value.split("=")[0]),
    ["htpasswd", "__Secure-htpasswd"],
  )
  for (const cookie of cookies) match(cookie, /; Max-Age=0;/)
})
test("login page escapes the requested URI", async () => {
  const res = await send("/private?a=1&b=2", {
    headers: { Accept: "text/html" },
  })
  equal(res.status, 401)
  match(res.body, /value="\/private\?a=1&amp;b=2"/)
})

test("a current signed session supplies only its verified identity", async () => {
  const res = await send("/private", {
    headers: { Cookie: validSession, "X-Forwarded-User": "guest" },
  })
  equal(res.status, 200)
  equal(res.body, "spot||")
})

for (const [reason, Cookie] of [
  ["missing signature separator", "__Secure-htpasswd=invalid"],
  ["short signature", "__Secure-htpasswd=AA==.AA=="],
  ["different key", sessionCookie(`spot:${future}`, "old accounts")],
  ["empty payload", sessionCookie("")],
  ["missing separator", sessionCookie("spot")],
  ["missing expiry", sessionCookie("spot:")],
  ["expired", sessionCookie(`spot:${Date.now() - 1}`)],
  ["zero expiry", sessionCookie("spot:0")],
  ["negative expiry", sessionCookie("spot:-1")],
  ["invalid expiry", sessionCookie("spot:tomorrow")],
  ["infinite expiry", sessionCookie("spot:Infinity")],
  ["overflowing expiry", sessionCookie("spot:1e999")],
  ["empty username", sessionCookie(`:${future}`)],
  ["leading whitespace", sessionCookie(` spot:${future}`)],
  ["trailing whitespace", sessionCookie(`spot :${future}`)],
  ["colon in username", sessionCookie(`spot:guest:${future}`)],
  ["tab in username", sessionCookie(`sp\tot:${future}`)],
  ["newline in username", sessionCookie(`sp\not:${future}`)],
  ["carriage return in username", sessionCookie(`sp\rot:${future}`)],
  ["NUL in username", sessionCookie(`sp\x00ot:${future}`)],
  ["DEL in username", sessionCookie(`sp\x7fot:${future}`)],
  ["HTTP cookie on HTTPS", validSession.replace("__Secure-", "")],
] as const) {
  test(`session rejected for ${reason}`, async () => {
    const res = await send("/private", { headers: { Cookie } })
    equal(res.status, 401)
    equal(res.headers["set-cookie"], undefined)
  })
}

test("an expired cookie cannot hide a current session", async () => {
  const Cookie = `${sessionCookie("rover:1")}; ${validSession}; theme=dark`
  const res = await send("/private", { headers: { Cookie } })
  equal(res.status, 200)
  equal(res.body, "spot||theme=dark")
})

test("an expired session falls back to verified Basic credentials", async () => {
  const res = await send("/private", {
    headers: { Cookie: sessionCookie("rover:1"), Authorization: basic },
  })
  equal(res.status, 200)
  equal(res.body, "spot||")
})

test("stream preread distinguishes SSH from VPN traffic", async () => {
  for (const [prefix, protocol] of [
    ["SSH-", "ssh"],
    ["VPN!", "ovpn"],
  ] as const) {
    const socket = connect(join(dir, "stream"))
    try {
      socket.write(prefix)
      const [reply] = await once(socket, "data")
      equal(reply.toString(), protocol)
    } finally {
      socket.destroy()
    }
  }
})
