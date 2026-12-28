from base64 import b64decode
from binascii import Error as Base64Error
from collections.abc import Iterator
from contextlib import contextmanager, nullcontext, suppress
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
    LDAPError,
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
            case login, b":", password:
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


def _fuck(user: bytes, password: bytes) -> tuple[bytes, bytes]:
    raise NotImplemented


def _authenticate(header: str) -> tuple[str, str] | None:
    with _directory() as d:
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
            self.send_header("X-Forwarded-Groups", groups)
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
