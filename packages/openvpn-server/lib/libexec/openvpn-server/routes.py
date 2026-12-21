#!/usr/bin/env -S -- PYTHONSAFEPATH= python3

from collections.abc import Iterator
from fnmatch import fnmatchcase
from ipaddress import IPv4Network, IPv6Network, ip_network
from itertools import chain, repeat
from json import loads
from os import linesep
from subprocess import check_output
from sys import argv, stdout
from typing import assert_never

_ULA = IPv6Network("fc00::/7")

_RFC1918 = (
    IPv4Network("10.0.0.0/8"),
    IPv4Network("172.16.0.0/12"),
    IPv4Network("192.168.0.0/16"),
)


def _records(cmd: tuple[str, ...]) -> Iterator[object]:
    match loads(check_output(cmd)):
        case {"nftables": list(items)} | list(items):
            yield from items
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


def _routes(patterns: tuple[str, ...], *, tunnel: str) -> Iterator[str]:
    seen = set[IPv6Network | IPv4Network]()
    for family in ("-6", "-4"):
        cmd = ("ip", "-j", family, "route", "show", "type", "unicast")
        for route in _records(cmd):
            match route:
                case {"flags": flags} if "linkdown" in flags:
                    continue
                case {"dev": str(dev), "dst": str(dst)} if (
                    dev != tunnel
                    and dst != "default"
                    and any(fnmatchcase(dev, pattern) for pattern in patterns)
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


def _push(tunnel: str) -> Iterator[str]:
    patterns = (*_interfaces("internal_ifs"), *_interfaces("trusted_ifs"))
    for domain in sorted(set(_domains(patterns))):
        yield f'push "dns server 0 resolve-domains {domain}"'

    yield from _routes(patterns, tunnel=tunnel)


if __name__ == "__main__":
    tunnel = argv[1]
    stdout.writelines(chain.from_iterable(zip(_push(tunnel), repeat(linesep))))
