#!/usr/bin/env -S -- PYTHONSAFEPATH= python3

from argparse import ArgumentParser, Namespace
from collections.abc import Iterator
from fnmatch import fnmatchcase
from functools import cache
from ipaddress import IPv4Network, IPv6Network, ip_network
from itertools import chain, repeat
from json import loads
from os import linesep
from pathlib import Path
from subprocess import check_output
from typing import assert_never

_ULA = IPv6Network("fc00::/7")

_RFC1918 = (
    IPv4Network("10.0.0.0/8"),
    IPv4Network("172.16.0.0/12"),
    IPv4Network("192.168.0.0/16"),
)


@cache
def _records(cmd: tuple[str, ...]) -> list[object]:
    match loads(check_output(cmd)):
        case {"nftables": list(items)} | list(items):
            return items
        case data:
            assert_never(data)


def _interfaces(zone: str) -> Iterator[str]:
    cmd = ("nft", "--json", "list", "set", "inet", "user", zone)
    for item in _records(cmd):
        match item:
            case {"set": {"elem": list(names)}}:
                yield from names


def _domains(patterns: tuple[str, ...]) -> Iterator[str]:
    cmd = ("resolvectl", "--json=short", "domain")
    for link in _records(cmd):
        match link:
            case {"ifname": str(dev), "searchDomains": list(entries)} if any(
                fnmatchcase(dev, pattern) for pattern in patterns
            ):
                for entry in entries:
                    match entry:
                        case {"name": str(domain)} if domain.endswith(".home.arpa"):
                            yield domain


def _routes(patterns: tuple[str, ...]) -> Iterator[str]:
    seen = set[IPv6Network | IPv4Network]()
    for family in ("-6", "-4"):
        cmd = ("ip", "-j", family, "route", "show", "type", "unicast")
        for route in _records(cmd):
            match route:
                case {"flags": flags} if "linkdown" in flags:
                    continue
                case {"dev": str(dev), "dst": str(dst)} if dst != "default" and any(
                    fnmatchcase(dev, pattern) for pattern in patterns
                ):
                    net = ip_network(dst)
                case _:
                    continue

            match net:
                case _ if net in seen:
                    continue
                case IPv6Network() if net.subnet_of(_ULA):
                    yield f'push "route-ipv6 {net}"'
                case IPv4Network() if any(net.subnet_of(n) for n in _RFC1918):
                    yield f'push "route {net.network_address} {net.netmask}"'
            seen.add(net)


def _push(patterns: tuple[str, ...]) -> Iterator[str]:
    for domain in sorted(set(_domains(patterns))):
        yield f'push "dns server 0 resolve-domains {domain}"'

    yield from _routes(patterns)


def _parse_args() -> Namespace:
    parser = ArgumentParser()
    parser.add_argument("runtime_directory", type=Path)
    return parser.parse_args()


def _main() -> None:
    root = _parse_args().runtime_directory
    current = root / "current"
    a, b = root / "a", root / "b"

    a.mkdir(exist_ok=True)
    b.mkdir(exist_ok=True)
    pending = b if current.resolve() == a.resolve() else a

    authorized = set(_interfaces("authorized_input_ifs"))
    transit = set(_interfaces("transit_ifs")) | set(_interfaces("masq_ifs"))
    files = {
        name: "".join(chain.from_iterable(zip(_push(tuple(patterns)), repeat(linesep))))
        for name, patterns in (
            ("transit.conf", transit - authorized),
            ("authorized.conf", authorized),
        )
    }
    if current.exists() and all(
        (current / name).is_file() and (current / name).read_text() == data
        for name, data in files.items()
    ):
        return

    for name, data in files.items():
        (pending / name).write_text(data)

    link = pending / "next"
    link.unlink(missing_ok=True)
    link.symlink_to(pending.name)
    link.replace(current)


if __name__ == "__main__":
    _main()
