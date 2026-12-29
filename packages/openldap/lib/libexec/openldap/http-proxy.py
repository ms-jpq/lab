from base64 import b64decode
from binascii import Error as Base64Error
from collections.abc import Iterator
from contextlib import contextmanager, nullcontext, suppress
from functools import lru_cache
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler
from locale import strxfrm
from logging import INFO, basicConfig, captureWarnings, getLogger
from os import environ
from os.path import join
from socketserver import ThreadingUnixStreamServer
from typing import Any

from ldap import (
    INVALID_CREDENTIALS,
    SCOPE_BASE,
    SCOPE_ONELEVEL,
    initialize,
)
from ldap.dn import escape_dn_chars
from ldap.ldapobject import LDAPObject

with nullcontext():
    captureWarnings(True)
    basicConfig(format="%(message)s", level=INFO)


def _credentials(header: str) -> tuple[str, bytes] | None:
    _, _, token = header.partition(" ")
    with suppress(UnicodeError, Base64Error):
        encoded = token.strip().encode()
        decoded = b64decode(encoded, validate=True)
        match decoded.partition(b":"):
            case login, b":", password if password:
                return login.decode(), password

    return None


@contextmanager
def _directory(*, timeout: float = 3) -> Iterator[LDAPObject]:
    d = initialize("ldapi://%2Frun%2Fopenldap%2Fldapi")
    try:
        d.network_timeout = timeout
        d.timeout = timeout
        yield d
    finally:
        d.unbind_s()


def _groups(d: LDAPObject, *, base: str) -> Iterator[str]:
    for entry in d.search_s(base, SCOPE_ONELEVEL, "(cn=*)", ["cn"]):
        match entry:
            case _, {"cn": [name, *_]}:
                yield name.decode()


@lru_cache
def _bind(user: str, *, password: bytes) -> list[str]:
    with _directory() as d:
        root = d.search_s("", SCOPE_BASE, attrlist=["namingContexts"])
        match root:
            case [("", {"namingContexts": [suffix]})] if suffix:
                base = suffix.decode()
                dn = f"uid={escape_dn_chars(user)},{base}"
                d.simple_bind_s(dn, password)
                return sorted(_groups(d, base=base), key=strxfrm)

    raise INVALID_CREDENTIALS


def _authenticate(header: str) -> tuple[str, list[str]] | None:
    match _credentials(header):
        case user, password:
            with suppress(INVALID_CREDENTIALS):
                return user, _bind(user, password=password)
    return None


class _Handler(BaseHTTPRequestHandler):
    timeout = 5

    def log_message(self, format: str, *args: Any) -> None:
        getLogger().error(format, *args)

    def log_request(self, code: object = "-", size: object = "-") -> None:
        getLogger().debug("%s %s", self.command, code)

    def do_GET(self) -> None:
        header = self.headers.get("authorization", "")

        if auth := _authenticate(header):
            user, groups = auth
            self.send_response(HTTPStatus.NO_CONTENT)
            self.send_header("X-Forwarded-User", user)
            self.send_header("X-Forwarded-Groups", ",".join(groups))
        else:
            self.send_response(HTTPStatus.UNAUTHORIZED)
            self.send_header("WWW-Authenticate", 'Basic realm="LDAP"')
        self.end_headers()


def _main() -> None:
    sock = join(environ["RUNTIME_DIRECTORY"], "http.sock")
    with ThreadingUnixStreamServer(sock, _Handler) as server:
        server.serve_forever()


if __name__ == "__main__":
    _main()
