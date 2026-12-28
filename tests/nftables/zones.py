import os
import sys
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

_PORTS = {
    SOCK_STREAM: {
        "exposed": [22, 80, 443, 465, 587, 993, 1194, 6443, 8443],
        "masq": [53],
        "restricted": [
            25,
            143,
            445,
            631,
            1080,
            2049,
            3260,
            5357,
            5432,
            10250,
        ],
        "closed": [123, 1081, 4317, 4318, 51820, 30000],
    },
    SOCK_DGRAM: {
        "exposed": [443, 1194, 51820],
        "masq": [53, 67, 123, 547, 5353],
        "restricted": [3702],
        "closed": [22, 80, 5432, 6443, 8443, 10250],
    },
}


def _setns(fd: int) -> None:
    if sys.platform == "linux":
        os.setns(fd)
    else:
        raise NotImplementedError


def probe(address: str, *, port: int, kind: int) -> bool:
    family = AF_INET6 if ":" in address else AF_INET
    with socket(family, kind) as listener:
        listener.setsockopt(SOL_SOCKET, SO_REUSEADDR, 1)
        listener.bind((address, port))
        listener.settimeout(3)
        if kind == SOCK_STREAM:
            listener.listen()
        with open("/proc/self/ns/net") as host, open("/run/netns/client") as client:
            _setns(client.fileno())
            try:
                with socket(family, kind) as sender:
                    if kind == SOCK_STREAM:
                        sender.setblocking(False)
                        result = sender.connect_ex((address, port))
                        assert result in (0, EINPROGRESS), (address, port, result)
                    else:
                        sender.sendto(b"probe", (address, port))
                    return bool(select([listener], [], [], 0.2)[0])
            finally:
                _setns(host.fileno())


if __name__ == "__main__":
    zone = sys.argv[1]
    ipv6 = "2001:db8::1" if zone == "external" else "fd42::1"
    allowed = {
        "external": {"exposed"},
        "masq": {"exposed", "masq"},
        "authorized_input": {"exposed", "restricted"},
    }[zone]
    for protocol, ports in _PORTS.items():
        for scope, numbers in ports.items():
            for number in numbers:
                for ip in ("192.0.2.1", ipv6):
                    expected = scope in allowed
                    actual = probe(ip, port=number, kind=protocol)
                    assert actual == expected, (
                        zone,
                        ip,
                        protocol.name,
                        number,
                        actual,
                        expected,
                    )
