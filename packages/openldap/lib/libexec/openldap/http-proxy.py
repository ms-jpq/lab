from base64 import b64decode
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler
from logging import getLogger
from os import environ
from os.path import join
from re import compile
from socketserver import ThreadingUnixStreamServer
from typing import Any

from ldap import (
    INVALID_CREDENTIALS,
    SCOPE_BASE,
    SCOPE_ONELEVEL,
    LDAPError,
    initialize,
)

_NAME = compile(r"[a-zA-Z0-9_.@-]+")


def _authenticate(header: str) -> tuple[str, str]:
    scheme, _, token = header.partition(" ")
    if scheme.lower() != "basic":
        raise ValueError

    login, _, password = b64decode(token, validate=True).partition(b":")
    user = login.decode("ascii").lower()
    if not _NAME.fullmatch(user) or not password or b"\0" in password:
        raise ValueError

    directory = initialize("ldapi://%2Frun%2Fopenldap%2Fldapi")
    try:
        directory.network_timeout = 3
        directory.timeout = 3
        root = directory.search_s("", SCOPE_BASE, attrlist=["namingContexts"])
        (suffix,) = root[0][1]["namingContexts"]
        base = suffix.decode()
        directory.simple_bind_s(f"uid={user},{base}", password)
        entries = directory.search_s(
            base, SCOPE_ONELEVEL, "(objectClass=groupOfNames)", ["cn"]
        )
    finally:
        directory.unbind_s()
    groups = sorted(attrs["cn"][0].decode("ascii") for _, attrs in entries)
    if not all(_NAME.fullmatch(group) for group in groups):
        raise ValueError
    return user, ",".join(groups)


class _Handler(BaseHTTPRequestHandler):
    timeout = 5

    def log_message(self, format: str, *args: Any) -> None:
        getLogger().info(format, *args)

    def do_GET(self) -> None:
        try:
            user, groups = _authenticate(self.headers.get("Authorization", ""))
        except (ValueError, INVALID_CREDENTIALS):
            self.send_response_only(HTTPStatus.UNAUTHORIZED)
            self.send_header("WWW-Authenticate", 'Basic realm="LDAP"')
        except LDAPError:
            self.send_response_only(HTTPStatus.SERVICE_UNAVAILABLE)
        else:
            self.send_response_only(HTTPStatus.NO_CONTENT)
            self.send_header("X-Forwarded-User", user)
            self.send_header("X-Forwarded-Groups", groups)
        self.end_headers()


def _main() -> None:
    sock = join(environ["RUNTIME_DIRECTORY"], "http.sock")
    with ThreadingUnixStreamServer(sock, _Handler) as server:
        server.serve_forever()


if __name__ == "__main__":
    _main()
