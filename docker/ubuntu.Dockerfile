FROM ubuntu:24.04

RUN apt-get update && \
  DEBIAN_FRONTEND=noninteractive apt-get install --no-install-recommends --yes -- \
  ca-certificates make nix-bin nix-setup-systemd sudo && \
  rm -rf /var/lib/apt/lists/*

WORKDIR /srv
COPY . /srv

ENV LOCAL=1
ENV PATH="/srv/var/nix/bin:${PATH}"
RUN mkdir -p -- /usr/share/doc/avahi-daemon/examples && touch -- /.dockerenv /usr/share/doc/avahi-daemon/examples/ssh.service
RUN make init && make example && ./main.sh --machine -
