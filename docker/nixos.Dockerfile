FROM nixos/nix:latest

WORKDIR /srv
COPY . /srv

ENV PATH="/srv/var/nix/bin:${PATH}"
RUN touch -- /.dockerenv && \
  mkdir -p -- var && \
  nix build --extra-experimental-features 'nix-command flakes' --impure --no-write-lock-file --no-link --profile var/nix . && \
  make init NIX=nix && \
  if [ ! -f /etc/os-release ]; then { echo ID=nix; sed -E -e 's/^ENV_//' packages/unix/share/doc/unix/examples/os-release.env; } > /etc/os-release; fi && \
  make example NIX=nix MACHINE=- LOCAL=1 && \
  LOCAL=1 ./main.sh -m - -- --impure
