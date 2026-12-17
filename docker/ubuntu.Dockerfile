FROM ubuntu:24.04

RUN apt-get update && \
  DEBIAN_FRONTEND=noninteractive apt-get install --no-install-recommends --yes -- \
  ca-certificates nix-bin nix-setup-systemd sudo && \
  rm -rf /var/lib/apt/lists/*

WORKDIR /srv
COPY . /srv

ENV LOCAL=1
RUN mkdir -p -- /usr/share/doc/avahi-daemon/examples && touch -- /.dockerenv /usr/share/doc/avahi-daemon/examples/ssh.service
RUN nix --extra-experimental-features 'nix-command flakes' develop --impure --command bash -c 'make init && make example && ./main.sh --machine -'
