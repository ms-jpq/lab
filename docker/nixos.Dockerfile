FROM nixos/nix:latest

WORKDIR /srv
COPY . /srv

ENV PATH="/srv/var/nix/bin:${PATH}"
RUN mkdir -p -- var && \
  nix build --extra-experimental-features 'nix-command flakes' --impure --no-write-lock-file --no-link --profile var/nix . && \
  make init NIX=nix && \
  if [ ! -f /etc/os-release ]; then { echo ID=nix; sed -E -e 's/^ENV_//' packages/unix/share/doc/unix/examples/os-release.env; } > /etc/os-release; fi && \
  make example NIX=nix MACHINE=- && \
  make local MACHINE=- && \
  touch -- /.dockerenv && \
  make test.host
