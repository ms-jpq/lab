import sys
from collections.abc import Collection
from contextlib import ExitStack
from errno import EINPROGRESS
from select import select
from socket import (
    AF_INET,
    AF_INET6,
    SO_REUSEADDR,
    SOCK_DGRAM,
    SOCK_STREAM,
    SOL_SOCKET,
    socket,
)
from time import monotonic

_PORTS = {
    SOCK_STREAM: {
        "exposed": [22, 80, 443, 465, 587, 993, 1194, 6443, 8443],
        "masq": [53],
        "restricted": [
            25,
            143,
            445,
            631,
            2049,
            3260,
            5357,
            5432,
            10250,
        ],
        "closed": [123, 1080, 1081, 4317, 4318, 51820, 30000],
    },
    SOCK_DGRAM: {
        "exposed": [443, 1194, 51820],
        "masq": [53, 67, 123, 547, 5353],
        "restricted": [3702],
        "closed": [22, 80, 5432, 6443, 8443, 10250],
    },
}


if sys.platform == "linux":
    from os import setns as _setns
else:

    def _setns(fd: int) -> None:
        raise NotImplementedError


def _probe(
    address: str, *, port: int, kind: int, sockets: ExitStack, client: int, host: int
) -> socket:
    family = AF_INET6 if ":" in address else AF_INET
    listener = sockets.enter_context(socket(family=family, type=kind))
    listener.setsockopt(SOL_SOCKET, SO_REUSEADDR, 1)
    listener.bind((address, port))
    if kind == SOCK_STREAM:
        listener.listen()
    _setns(client)
    try:
        sender = sockets.enter_context(socket(family=family, type=kind))
    finally:
        _setns(host)
    if kind == SOCK_STREAM:
        sender.setblocking(False)
        result = sender.connect_ex((address, port))
        assert result in (0, EINPROGRESS), (address, port, result)
    else:
        sender.sendto(b"probe", (address, port))
    return listener


def _received(listeners: Collection[socket]) -> set[socket]:
    pending = set(listeners)
    deadline = monotonic() + 0.2
    while pending:
        ready, _, _ = select(list(pending), [], [], max(0, deadline - monotonic()))
        if not ready:
            break
        pending.difference_update(ready)
    return set(listeners) - pending


def _check(zone: str) -> None:
    ipv6 = "2001:db8::1" if zone == "external" else "fd42::1"
    allowed = {
        "external": {"exposed"},
        "masq": {"exposed", "masq"},
        "authorized_input": {"exposed", "restricted"},
    }[zone]
    with (
        ExitStack() as sockets,
        open("/proc/self/ns/net") as host,
        open("/run/netns/client") as client,
    ):
        probes = {
            _probe(
                ip,
                port=number,
                kind=protocol,
                sockets=sockets,
                client=client.fileno(),
                host=host.fileno(),
            ): (ip, protocol.name, number, scope in allowed)
            for protocol, ports in _PORTS.items()
            for scope, numbers in ports.items()
            for number in numbers
            for ip in ("192.0.2.1", ipv6)
        }
        received = _received(probes)
        for listener, (ip, transport, port, expected) in probes.items():
            actual = listener in received
            assert actual == expected, (zone, ip, transport, port, actual, expected)


if __name__ == "__main__":
    _, zone = sys.argv
    _check(zone)
