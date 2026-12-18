FROM nixos/nix:latest

WORKDIR /srv
COPY . /srv

ENV PATH="/srv/var/nix/bin:${PATH}"
RUN mkdir -p -- var && \
  nix build --extra-experimental-features 'nix-command flakes' --impure --no-write-lock-file --no-link --profile var/nix . && \
  make init example NIX=nix && \
  ./main.sh -m -
