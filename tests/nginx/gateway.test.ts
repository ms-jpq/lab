import { deepEqual, equal, match, ok } from "node:assert/strict"
import { execFileSync, spawn } from "node:child_process"
import { createHmac, randomBytes } from "node:crypto"
import { once } from "node:events"
import { existsSync, readFileSync, watch } from "node:fs"
import { mkdir, mkdtemp, rename, rm, writeFile } from "node:fs/promises"
import { type IncomingHttpHeaders, request as http } from "node:http"
import { request as https } from "node:https"
import { tmpdir } from "node:os"
import { connect } from "node:net"
import { join, resolve } from "node:path"
import { text } from "node:stream/consumers"
import { after, before, test } from "node:test"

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
const login = "/_gateway/welcome"
const password = randomBytes(16).toString("hex")
const basic = "Basic " + Buffer.from("spot:" + password).toString("base64")
const gateway = "packages/http-gateway/etc/local/nginx"
const guacamole = "packages/guacamole/etc/local/nginx"
const mail = "packages/mail/etc/local/nginx"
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
    "subjectAltName=DNS:dogs.test,DNS:cats.test,DNS:llama.test,DNS:otlp.test",
    "-keyout",
    join(dir, "key"),
    "-out",
    join(dir, "cert"),
  ])
  const files = [
    [gateway, "njs/gateway.nginx"],
    [gateway, "njs/auth.nginx"],
    ["packages/openldap/etc/local/nginx", "include/openldap.nginx"],
    [gateway, "njs/ldap_location.nginx"],
    [gateway, "njs/login.html"],
    [gateway, "http.d/1-http-gateway.nginx"],
    [gateway, "njs/cookies.js"],
    [gateway, "njs/gateway.js"],
    [gateway, "njs/mail.js"],
    [gateway, "njs/utils.js"],
    [gateway, "njs/ldap.js"],
    [guacamole, "http.d/1-guacamole.nginx"],
    [guacamole, "server.d/1-guacamole.nginx"],
    [mail, "http.d/1-mail-auth.nginx"],
    [mail, "include/mail-imap.nginx"],
    [mail, "include/mail-smtp.nginx"],
    [nginx, "http.d/0-js.nginx"],
    [nginx, "http.d/0-proxy-headers.nginx"],
    [nginx, "http.d/0-realip.nginx"],
  ] as const
  for (const sub of ["http.d", "server.d", "njs", "include", "gateway"])
    await mkdir(join(dir, sub))
  for (const [base, file] of files) {
    const source = readFileSync(join(base, file), "utf8")
      .replaceAll("/etc/local/nginx", dir)
      .replaceAll("/run/openldap-auth/http.sock", join(dir, "openldap.sock"))
      .replaceAll("/run/credentials/nginx.service", dir)
      .replaceAll("/run/local/nginx", dir)
      .replaceAll("/run/tomcat", dir)
      .replace(
        /listen\s+\[::\]:443 .*ssl(?: reuseport)?;/,
        `listen unix:${dir}/tls ssl;`,
      )
      .replace(
        /listen\s+\[::\]:443 .*quic(?: reuseport)?;/,
        `listen unix:${dir}/http;`,
      )
    ok(!/^\s*listen\s+(?!unix:)\S/m.test(source), "expected private sockets")
    await writeFile(join(dir, file), source)
  }
  await writeFile(
    join(dir, "http.d/0-auth.nginx"),
    execFileSync("m4", [
      "--prefix-builtins",
      "--fatal-warnings",
      "-DENV_GATEWAY_ROUTES=llama:llama.*,otlp:otlp.*,gateway:dogs.test,public:s3.*,public:*.x.example.test,public:example.test,root:private.x.example.test,public:blog.*,public:api.spotify.*,public:draw.*,root:draw.mcp.*",
      "packages/unix/lib/libexec/m4/prelude.m4",
      join(gateway, "http.d/0-auth.m4.nginx"),
    ]),
  )
  await writeFile(
    join(dir, "nginx.conf"),
    `
    daemon off;
    master_process off;
    pid nginx.pid;
    error_log stderr crit;
    events {}
    mail {
      server {
        listen unix:${dir}/smtp;
        include include/mail-smtp.nginx;
      }
      server {
        listen unix:${dir}/imap;
        include include/mail-imap.nginx;
      }
    }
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
      map_hash_bucket_size 128;
      map $http_upgrade $connection_upgrade { default upgrade; '' ""; }
      map $http_authorization $groups {
        "Bearer ${basic.slice(6)}" "gateway,media";
        default "";
        ${Array.from(accounts, ([credentials, groups]) => `"Basic ${Buffer.from(credentials).toString("base64")}" "${groups}";`).join("\n")}
      }
      map $http_authorization $identity {
        "Bearer ${basic.slice(6)}" "spot";
        default "";
        ${Array.from(accounts.keys(), (credentials) => `"Basic ${Buffer.from(credentials).toString("base64")}" "${credentials.split(":")[0]?.toLowerCase()}";`).join("\n")}
      }
      server {
        listen unix:${dir}/openldap.sock;
        add_header X-Forwarded-User $identity;
        if ($groups = "") { return 401; }
        add_header X-Forwarded-Groups $groups;
        return 204;
      }
      server {
        listen unix:${dir}/gateway-https.sock;
        server_name llama.* otlp.*;
        location = /backend-denied {
          add_header WWW-Authenticate 'Bearer realm="app"' always;
          return 401 "backend denied";
        }
        add_header X-Received-Host $http_host;
        add_header X-Received-Authorization $http_authorization;
        add_header X-Received-Cookie $http_cookie;
        add_header X-Received-Groups $http_x_forwarded_groups;
        location / { return 204; }
      }
      include http.d/*.nginx;
      server {
        listen unix:${dir}/gateway-https.sock default_server;
        location /esxi/ {
          absolute_redirect off;
          proxy_http_version 1.1;
          proxy_pass http://unix:${dir}/console.sock:/;
          proxy_redirect / /esxi/;
          proxy_cookie_path / /esxi/;
        }
        location = /client-ip {
          proxy_pass http://unix:${dir}/console.sock;
        }
        if ($uri = /backend-denied) { return 401 "backend denied"; }
        location / {
          return 200 "$http_x_forwarded_user|$http_x_forwarded_groups|$http_authorization|$http_cookie";
        }
      }
      server {
        listen unix:${dir}/console.sock;
        absolute_redirect off;
        include server.d/1-guacamole.nginx;
        location = /client-ip {
          return 200 "$remote_addr|$http_x_real_ip|$http_x_forwarded_for|$http_forwarded";
        }
      }
      server {
        listen unix:${dir}/guacamole.sock;
        add_header Set-Cookie "session=spot; Path=/guacamole";
        return 200 "$uri|$args|$http_upgrade|$http_content_type";
      }
    }
  `,
  )
  await start()
})

const mailPassword = `${password} +%`
const otherMailPassword = randomBytes(16).toString("hex")
const accounts = new Map([
  [`spot:${password}`, "gateway,media"],
  [`Spot:${password}`, "gateway,media"],
  [`Spot@${host}:${mailPassword}`, "email"],
  [`spot@${host}:${mailPassword}`, "email"],
  [`spot@cats.test:${otherMailPassword}`, "email"],
  [`spot@localhost:${mailPassword}`, "email"],
  [`rover@${host}:${mailPassword}`, "gateway"],
  ["llama:grass", "llama"],
  ["otlp:logs", "otlp"],
  ["rover:bones", "llama-extra,otlp-extra,gateway-extra"],
])
const sessionKey = randomBytes(256).toString("hex")
const signedCookie = (
  payload: string,
  key = sessionKey,
  domain = host,
): string => {
  const signature = createHmac(
    "sha256",
    Buffer.from(key, "hex").subarray(0, 32),
  )
    .update(`\x00${domain}\x00${payload}`)
    .digest("base64")
  return `__Secure-gateway=${signature}.${Buffer.from(payload).toString("base64")}`
}
const future = Date.now() + 3_600_000
const session = { user: "spot", groups: ["gateway", "media"], exp: future }
const sessionCookie = (
  fields: Record<string, unknown>,
  key = sessionKey,
  domain = host,
) => signedCookie(JSON.stringify({ ...session, ...fields }), key, domain)
const validSession = sessionCookie({})
const expiredSession = sessionCookie({ user: "rover", exp: 1 })

const renderMail = (file: string, domains: string) =>
  execFileSync(
    "m4",
    [
      "--prefix-builtins",
      "--fatal-warnings",
      `-DSEC_MAIL_DOMAINS=${domains}`,
      "packages/unix/lib/libexec/m4/prelude.m4",
      resolve(mail, "../credentials", file),
    ],
    { encoding: "utf8" },
  )

const start = async (
  key = sessionKey,
  domains = `${host},cats.test`,
): Promise<void> => {
  await writeFile(
    join(dir, "mail.domain.js"),
    renderMail("mail.domain.m4.js", domains),
  )
  await writeFile(join(dir, "gateway/session.js"), `export default "${key}"`)
  const controller = new AbortController()
  const signal = AbortSignal.any([controller.signal, AbortSignal.timeout(5000)])
  const watcher = watch(dir)
  try {
    child = spawn("nginx", ["-p", dir, "-c", "nginx.conf", "-e", "stderr"], {
      stdio: "inherit",
    })
    const stopped = once(child, "exit", { signal }).then(([code, reason]) => {
      throw new Error(`nginx stopped during startup: ${code ?? reason}`)
    })
    do {
      await Promise.race([once(watcher, "change", { signal }), stopped])
    } while (
      !existsSync(join(dir, "nginx.pid")) ||
      !existsSync(join(dir, "tls"))
    )
  } finally {
    controller.abort()
    watcher.close()
  }
}

type Options = {
  headers?: Record<string, string>
  body?: string
  secure?: boolean
  hostname?: string
  socket?: string
}
type Response = { status: number; headers: IncomingHttpHeaders; body: string }
const send = async (
  path: string,
  { headers, body, secure = true, hostname = host, socket }: Options = {},
): Promise<Response> =>
  new Promise((resolve, reject) => {
    const req = (secure ? https : http)(
      {
        agent: false,
        path,
        hostname,
        ca: readFileSync(join(dir, "cert")),
        socketPath: join(dir, socket ?? (secure ? "tls" : "http")),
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

test("LDAP socket outages deny access and recover without restarting nginx", async () => {
  const socket = join(dir, "openldap.sock")
  const probe = () => send("/private", { headers: { Authorization: basic } })
  await rename(socket, socket + ".offline")
  try {
    equal((await probe()).status, 401)
  } finally {
    await rename(socket + ".offline", socket)
  }
  equal((await probe()).status, 200)
})
test("the LDAP subrequest is private", async () => {
  const res = await send("/_gateway/ldap", {
    headers: { Authorization: basic },
  })
  equal(res.status, 404)
})
test("private requests require validation", async () => {
  const res = await send("/private", {
    headers: { "X-Forwarded-User": "guest" },
  })
  equal(res.status, 401)
  equal(res.headers["www-authenticate"], 'Basic realm="gateway"')
})
test("a public-looking path alone grants no access", async () => {
  equal((await send("/public/dogs")).status, 401)
  equal((await send("/public/dogs", { hostname: "cats.test" })).status, 401)
  equal((await send("/publicity")).status, 401)
  equal((await send("/private?next=/public/dogs")).status, 401)
  equal((await send("/public")).status, 401)
})
for (const hostname of [
  "s3.dogs.test",
  "example.test",
  "chat.x.example.test",
  "blog.example.test",
  "blog.example.test.other",
  "draw.example.test",
  "api.spotify.example.test",
]) {
  test(`public route ${hostname} filters gateway credentials and identity`, async () => {
    const cookie = sessionCookie({}, sessionKey, hostname).replace(
      "__Secure-",
      "",
    )
    const headers = {
      Cookie: `${cookie}; __Secure-gateway=old; theme=dark`,
      "X-Forwarded-User": "spot",
      "X-Forwarded-Groups": "root",
    }
    const request = (Authorization: string) =>
      send("/dogs", {
        hostname,
        secure: false,
        headers: { ...headers, Authorization },
      })
    equal((await request(basic)).body, `||${basic}|theme=dark`)
    equal((await request("Bearer app")).body, "||Bearer app|theme=dark")
    equal(
      (await request("AWS4-HMAC-SHA256 test")).body,
      "||AWS4-HMAC-SHA256 test|theme=dark",
    )
  })
}
test("nested Guacamole keeps its Tomcat context behind the console prefix", async () => {
  const headers = { Cookie: validSession }
  const root = "/esxi/guacamole"
  const redirect = await send(root + "?lang=en", { headers })
  equal(redirect.status, 307)
  equal(redirect.headers.location, root + "/?lang=en")
  const login = await send(root + "/api/tokens", {
    headers,
    body: "token=spot",
  })
  equal(login.body, "/guacamole/api/tokens|||application/x-www-form-urlencoded")
  deepEqual(login.headers["set-cookie"], ["session=spot; Path=" + root])
  const tunnel = await send(root + "/websocket-tunnel?token=spot", {
    headers: { ...headers, Connection: "upgrade", Upgrade: "websocket" },
  })
  equal(tunnel.body, "/guacamole/websocket-tunnel|token=spot|websocket|")
})
for (const ip of ["192.0.2.10", "2001:db8::10"]) {
  test(`trusted Unix proxies preserve ${ip} through the console`, async () => {
    const res = await send("/client-ip", {
      headers: {
        Cookie: validSession,
        "X-Real-IP": ip,
        "X-Forwarded-For": "10.0.0.1",
        Forwarded: "for=10.0.0.1",
      },
    })
    equal(res.body, `${ip}|${ip}|${ip}|`)
  })
}
test("the gateway replaces claimed identity and strips both session cookies", async () => {
  const res = await send("/public/dogs", {
    headers: {
      "X-Forwarded-User": "guest",
      "X-Forwarded-Groups": "root",
      Cookie: `theme=dark; ${validSession}; token=a=b==; gateway=old; lang=en`,
    },
  })
  equal(res.status, 200)
  equal(res.body, "spot|gateway,media||theme=dark; token=a=b==; lang=en")
})
for (const [reason, Authorization] of [
  ["missing credentials", "Basic"],
  ["invalid token", "Bearer invalid"],
  ["wrong password", "Basic " + Buffer.from("spot:wrong").toString("base64")],
  ["missing password", "Basic " + Buffer.from("spot:").toString("base64")],
] as const) {
  test(`private route denies ${reason}`, async () => {
    const res = await send("/private", {
      headers: { Authorization, "X-Forwarded-User": "guest" },
    })
    equal(res.status, 401)
    equal(res.headers["www-authenticate"], 'Basic realm="gateway"')
    equal(res.headers["set-cookie"], undefined)
  })
}
test("Bearer credentials authenticate without reaching the backend", async () => {
  const res = await send("/private", {
    headers: { Authorization: "Bearer " + basic.slice(6) },
  })
  equal(res.status, 200)
  equal(res.body, "spot|gateway,media||")
})
test("Basic authentication preserves application cookies and replaces claimed identity", async () => {
  const res = await send("/private", {
    headers: {
      Authorization: basic,
      "X-Forwarded-User": "guest",
      "X-Forwarded-Groups": "root",
      Cookie: "theme=dark; gateway=old; __Secure-gateway=old; lang=en",
    },
  })
  equal(res.status, 200)
  equal(res.body, "spot|gateway,media||theme=dark; lang=en")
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
    equal(res.headers["www-authenticate"], 'Basic realm="gateway"')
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
  match(res.body, /name="username"\s+value="spot"/)
  equal(res.body.includes("wrong"), false)
  match(res.body, /value="\/private\?a=1&amp;b=2"/)
})
test("login escapes the username and substitutes each field once", async () => {
  const res = await send(login, {
    headers: { Origin: "https://dogs.test", Accept: "text/html" },
    body: new URLSearchParams({
      username: 'spot"<&@REDIRECT',
      password: "wrong",
      redirect: "/@USER",
    }).toString(),
  })
  equal(res.status, 401)
  match(res.body, /value="spot&quot;&lt;&amp;@REDIRECT"/)
  match(res.body, /value="\/@USER"/)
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
  match(cookie, /^__Secure-gateway=/)
  ok(!/;\s*domain=/i.test(cookie))
  for (const flag of [
    "Secure",
    "HttpOnly",
    "SameSite=Strict",
    "Path=/",
    "Max-Age=604800",
  ])
    ok(cookie.split("; ").includes(flag))
  const headers = {
    Cookie: cookie.split(";")[0] ?? "",
    "X-Forwarded-Groups": "root",
  }
  const valid = await send("/private", { headers })
  equal(valid.status, 200)
  equal(valid.body, "spot|gateway,media||")
  const mixed = await send("/private", {
    headers: {
      Cookie: `__Secure-gateway=invalid; theme=dark==; ${headers.Cookie}; lang=en`,
    },
  })
  equal(mixed.status, 200)
  equal(mixed.body, "spot|gateway,media||theme=dark==; lang=en")
  equal(
    (await send("/private", { headers, hostname: "cats.test" })).status,
    401,
  )
  equal((await send("/private", { headers, secure: false })).status, 401)
})
test("a subdomain rejects a replayed parent session even with the right group", async () => {
  const Cookie = sessionCookie({ groups: ["llama"] }).replace("__Secure-", "")
  const res = await send("/", {
    hostname: "llama.dogs.test",
    secure: false,
    headers: { Cookie },
  })
  equal(res.status, 401)
})
test("login issues a session before the destination checks membership", async () => {
  const res = await send(login, {
    headers: { Origin: "https://dogs.test" },
    body: new URLSearchParams({
      username: "llama",
      password: "grass",
      redirect: "/llama/chat",
    }).toString(),
  })
  equal(res.status, 303)
  equal(res.headers.location, "https://dogs.test/llama/chat")
  const Cookie = res.headers["set-cookie"]?.[0]?.split(";")[0]
  ok(Cookie)
  const headers = { Cookie, Accept: "text/html" }
  const denied = await send("/llama/chat", { headers })
  equal(denied.status, 403)
  equal(denied.headers["www-authenticate"], undefined)
})

for (const [hostname, path, group] of [
  ["dogs.test", "/llama/chat", "gateway"],
  ["dogs.test", "/llama", "gateway"],
  ["dogs.test", "/Llama/chat", "gateway"],
  ["dogsXtest", "/llama/chat", "root"],
  ["private.example.test", "/", "root"],
  ["private.x.example.test", "/", "root"],
  ["draw.mcp.example.test", "/", "root"],
  ["dogs.test", "/private?next=/llama/chat", "gateway"],
  ["llama.dogs.test", "/logs/stream", "llama"],
  ["llama.dogs.test", "/chat", "llama"],
  ["otlp.dogs.test", "/v1/logs", "otlp"],
] as const) {
  test(`group for ${hostname}${path} is ${group}`, async () => {
    const res = await send(path, { hostname, secure: false })
    equal(res.status, 401)
    equal(res.headers["www-authenticate"], `Basic realm="${group}"`)
  })
}

test("unmatched hosts require root membership", async () => {
  const hostname = "cats.test"
  for (const [group, status] of [
    ["gateway", 403],
    ["root", 200],
  ] as const) {
    const Cookie = sessionCookie({ groups: [group] }, sessionKey, hostname)
    const res = await send("/", { hostname, headers: { Cookie } })
    equal(res.status, status, group)
  }
})

test("login uses the username returned by LDAP", async () => {
  const res = await send(login, {
    headers: { Origin: "https://dogs.test" },
    body: new URLSearchParams({ username: "Spot", password }).toString(),
  })
  const Cookie = res.headers["set-cookie"]?.[0]?.split(";")[0]
  ok(Cookie)
  equal(
    (await send("/private", { headers: { Cookie } })).body,
    "spot|gateway,media||",
  )
})
test("sessions survive restarts until the signing key changes", async () => {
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
    await start(randomBytes(256).toString("hex"))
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
test("the gateway protects formerly public service paths", async () => {
  const res = await send("/public/dogs", {
    hostname: "llama.test",
    secure: false,
    headers: { Authorization: "Bearer app", Cookie: "theme=dark" },
  })
  equal(res.status, 401)
  equal(res.headers["www-authenticate"], 'Basic realm="llama"')
  equal(res.headers["x-received-groups"], undefined)
})

for (const service of ["llama", "otlp"]) {
  test(`${service} accepts a session with its group`, async () => {
    const hostname = service + ".test"
    const Cookie = sessionCookie({ groups: [service] }, sessionKey, hostname)
    const res = await send("/", {
      hostname,
      headers: { Cookie },
    })
    equal(res.status, 204)
    equal(res.headers["x-received-groups"], service)
    equal(res.headers["x-received-cookie"], undefined)
  })
  test(`${service} preserves the upstream challenge`, async () => {
    const hostname = service + ".test"
    const res = await send("/backend-denied", {
      hostname,
      headers: {
        Cookie: sessionCookie({ groups: [service] }, sessionKey, hostname),
      },
    })
    equal(res.status, 401)
    equal(res.headers["www-authenticate"], 'Bearer realm="app"')
    equal(res.body, "backend denied")
  })
  test(`${service} requires its own LDAP group`, async () => {
    for (const [credentials, groups] of accounts) {
      const headers = {
        Authorization: "Basic " + Buffer.from(credentials).toString("base64"),
        Cookie: "theme=dark",
        "X-Forwarded-Groups": service,
      }
      const res = await send("/", {
        hostname: service + ".test",
        headers,
      })
      const allowed = groups.split(",").includes(service)
      equal(res.status, allowed ? 204 : 403, groups)
      equal(res.headers["www-authenticate"], undefined)
      equal(res.headers["x-received-authorization"], undefined)
      equal(
        res.headers["x-received-cookie"],
        allowed ? "theme=dark" : undefined,
      )
      equal(
        res.headers["x-received-host"],
        allowed ? service + ".test" : undefined,
      )
      equal(res.headers["x-received-groups"], allowed ? groups : undefined)
    }
  })
}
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
  ["/home\tpage", "/homepage"],
  ["/home\r\npage", "/homepage"],
  ["/\t/cats.test", "/"],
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
  const res = await send("/_gateway/die")
  equal(res.status, 307)
  const cookies = res.headers["set-cookie"] ?? []
  deepEqual(
    cookies.map((value) => value.split("=")[0]),
    ["gateway", "__Secure-gateway"],
  )
  for (const cookie of cookies) {
    match(cookie, /; Max-Age=0;/)
    ok(!/;\s*domain=/i.test(cookie))
  }
})
test("login page escapes the requested URI", async () => {
  const res = await send("/private?a=1&b=2", {
    headers: { Accept: "text/html" },
  })
  equal(res.status, 401)
  ok(res.body.includes(`action="${login}" method="POST"`))
  equal(res.headers["www-authenticate"], undefined)
  match(res.body, /value="\/private\?a=1&amp;b=2"/)
})
test("browser login handles a bad password without a Basic prompt", async () => {
  const res = await send("/private", {
    headers: { Accept: "text/html", Authorization: "Basic c3BvdDp3cm9uZw==" },
  })
  equal(res.status, 401)
  equal(res.headers["www-authenticate"], undefined)
  match(res.body, /name="password"/)
})
test("the gateway preserves backend authentication failures", async () => {
  const res = await send("/backend-denied", {
    headers: { Accept: "text/html", Authorization: basic },
  })
  equal(res.status, 401)
  equal(res.body, "backend denied")
})
test("upgrade requests still require authentication", async () => {
  const headers = { Connection: "upgrade", Upgrade: "websocket" }
  equal((await send("/private", { headers })).status, 401)
})

test("protected routes strip authorization and retain app cookies", async () => {
  const headers = {
    Authorization: "Bearer application",
    Cookie: `${validSession}; theme=dark`,
  }
  equal(
    (await send("/public/dogs", { headers })).body,
    "spot|gateway,media||theme=dark",
  )
  equal(
    (await send("/private", { headers })).body,
    "spot|gateway,media||theme=dark",
  )
})
test("a current signed session supplies only its verified identity", async () => {
  const res = await send("/private", {
    headers: { Cookie: validSession, "X-Forwarded-User": "guest" },
  })
  equal(res.status, 200)
  equal(res.body, "spot|gateway,media||")
})

test("signed JSON preserves colons in identity fields", async () => {
  const Cookie = sessionCookie({
    user: "spot:guest",
    groups: ["gateway", "media:read"],
  })
  const res = await send("/private", { headers: { Cookie } })
  equal(res.body, "spot:guest|gateway,media:read||")
})

for (const [reason, Cookie] of [
  ["missing signature separator", "__Secure-gateway=invalid"],
  ["short signature", "__Secure-gateway=AA==.AA=="],
  ["different key", sessionCookie({}, "ab".repeat(32))],
  ["legacy session", signedCookie(`spot:gateway,media:${future}`)],
  ["malformed JSON", signedCookie("{")],
  ["null payload", signedCookie("null")],
  ["string groups", sessionCookie({ groups: "gateway" })],
  [
    "tampered groups",
    validSession.split(".")[0] +
      "." +
      Buffer.from(
        JSON.stringify({ ...session, groups: ["gateway", "root"] }),
      ).toString("base64"),
  ],
  ["missing expiry", sessionCookie({ exp: undefined })],
  ["expired", expiredSession],
  ["invalid expiry", sessionCookie({ exp: String(future) })],
  ["empty username", sessionCookie({ user: "" })],
  ["HTTP cookie on HTTPS", validSession.replace("__Secure-", "")],
] as const) {
  test(`session rejected for ${reason}`, async () => {
    const res = await send("/private", { headers: { Cookie } })
    equal(res.status, 401)
    equal(res.headers["set-cookie"], undefined)
  })
}

test("a session without gateway access cannot hide an authorized session", async () => {
  const Cookie = `${sessionCookie({ groups: ["media"] })}; ${validSession}`
  const res = await send("/private", { headers: { Cookie } })
  equal(res.body, "spot|gateway,media||")
})

test("an expired cookie cannot hide a current session", async () => {
  const Cookie = `${expiredSession}; ${validSession}; theme=dark`
  const res = await send("/private", { headers: { Cookie } })
  equal(res.status, 200)
  equal(res.body, "spot|gateway,media||theme=dark")
})

test("a gateway session takes precedence over authorization credentials", async () => {
  const Cookie = sessionCookie({ user: "rover" })
  const res = await send("/private", {
    headers: { Cookie, Authorization: basic },
  })
  equal(res.body, "rover|gateway,media||")
})

test("a session without gateway access falls back to LDAP", async () => {
  const Cookie = sessionCookie({ groups: ["media"] })
  const res = await send("/private", {
    headers: { Cookie, Authorization: basic },
  })
  equal(res.body, "spot|gateway,media||")
})

test("failed Basic fallback preserves an authenticated session's 403", async () => {
  const Cookie = sessionCookie({ groups: ["media"] })
  const res = await send("/private", {
    headers: { Cookie, Authorization: "Basic invalid" },
  })
  equal(res.status, 403)
  equal(res.headers["www-authenticate"], undefined)
})

test("an expired session falls back to verified Basic credentials", async () => {
  const res = await send("/private", {
    headers: { Cookie: expiredSession, Authorization: basic },
  })
  equal(res.status, 200)
  equal(res.body, "spot|gateway,media||")
})

const mailAuth = (
  path: "/smtp" | "/imap",
  headers: Record<string, string>,
): Promise<Response> =>
  send(path, {
    secure: false,
    socket: "mail-auth.sock",
    headers,
  })

test("SMTP routes to Exim without a mailbox login", async () => {
  const { status, headers } = await mailAuth("/smtp", {
    "Auth-Protocol": "smtp",
    "Auth-Method": "none",
  })
  equal(status, 200)
  equal(headers["auth-status"], "OK")
  equal(headers["auth-server"], "127.0.0.53")
  equal(headers["auth-port"], "2525")
  equal(headers["auth-user"], undefined)
})

test("the SMTP route rejects IMAP requests", async () => {
  const { headers } = await mailAuth("/smtp", { "Auth-Protocol": "imap" })
  equal(headers["auth-status"], "Invalid login or password")
  equal(headers["auth-server"], undefined)
  equal(headers["auth-port"], undefined)
})

const imapAuth = (headers: Record<string, string>): Promise<Response> =>
  mailAuth("/imap", {
    "Auth-Protocol": "imap",
    "Auth-Method": "plain",
    "Auth-User": "spot",
    "Auth-Pass": mailPassword.replaceAll("%", "%25").replaceAll(" ", "%20"),
    "Client-IP": "192.0.2.1",
    ...headers,
  })

for (const user of ["spot", "Spot", "spot@", "spot@dogs.test"]) {
  test(`IMAP routes ${user} to the verified mailbox`, async () => {
    const { status, headers } = await imapAuth({ "Auth-User": user })
    equal(status, 200)
    equal(headers["auth-status"], "OK")
    equal(headers["auth-user"], "spot@dogs.test")
    equal(headers["auth-server"], "127.0.0.53")
    equal(headers["auth-port"], "2443")
    equal(headers["set-cookie"], undefined)
  })
}

test("IMAP, Exim and Dovecot use the first mail domain or localhost", async () => {
  equal(renderMail("mail.m4.domain", "dogs.test,cats.test"), "dogs.test")
  equal(renderMail("mail.m4.domain", ""), "localhost")
  await stop()
  try {
    await start(sessionKey, "")
    const { headers } = await imapAuth({})
    equal(headers["auth-user"], "spot@localhost")
  } finally {
    await stop()
    await start()
  }
})

test("IMAP preserves the domain of a qualified mailbox", async () => {
  const { headers } = await imapAuth({
    "Auth-User": "spot@cats.test",
    "Auth-Pass": otherMailPassword,
  })
  equal(headers["auth-status"], "OK")
  equal(headers["auth-user"], "spot@cats.test")
})

for (const [reason, input] of [
  ["wrong password", { "Auth-Pass": "wrong" }],
  ["empty password", { "Auth-Pass": "" }],
  ["unknown mailbox", { "Auth-User": "fido" }],
  ["gateway access alone", { "Auth-User": "rover" }],
  ["another domain's password", { "Auth-User": "spot@cats.test" }],
  [
    "short login with another domain's password",
    { "Auth-Pass": otherMailPassword },
  ],
  ["unknown domain", { "Auth-User": "spot@birds.test" }],
  ["missing local part", { "Auth-User": "@dogs.test" }],
  ["invalid encoding", { "Auth-User": "spot%" }],
  ["wrong protocol", { "Auth-Protocol": "smtp" }],
  ["wrong method", { "Auth-Method": "none" }],
  [
    "web credentials",
    { "Auth-Pass": password, Authorization: basic, Cookie: validSession },
  ],
] as const) {
  test(`IMAP denies ${reason} without routing to Dovecot`, async () => {
    const { status, headers } = await imapAuth(input)
    equal(status, 200)
    equal(headers["auth-status"], "Invalid login or password")
    equal(headers["auth-user"], undefined)
    equal(headers["auth-server"], undefined)
    equal(headers["auth-port"], undefined)
  })
}

test("the IMAP listener rejects a bad login through HTTP auth", async () => {
  const socket = connect(join(dir, "imap"))
  socket.setTimeout(5000, () => socket.destroy(new Error("IMAP timeout")))
  try {
    const [greeting] = await once(socket, "data")
    match(greeting.toString(), /^\* OK/)
    socket.write("a LOGIN spot wrong\r\n")
    const [response] = await once(socket, "data")
    match(response.toString(), /^a NO Invalid login or password/)
  } finally {
    socket.destroy()
  }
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
