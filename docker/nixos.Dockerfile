FROM nixos/nix:latest

WORKDIR /srv
COPY . /srv

ENV PATH="/srv/var/nix/bin:${PATH}"
ENV NIX_CONFIG="experimental-features = nix-command flakes"
RUN --mount=type=tmpfs,target=/etc/ssh --mount=type=tmpfs,target=/root/.gnupg touch -- /.dockerenv && \
  mkdir -p -- var && \
  nix build --impure --no-write-lock-file --no-link --profile var/nix . && \
  if [ ! -f /etc/os-release ]; then { echo ID=nix; sed -E -e 's/^ENV_//' packages/unix/share/doc/unix/examples/os-release.env; } > /etc/os-release; fi && \
  ssh-keygen -q -t ed25519 -N '' -f /etc/ssh/ssh_host_ed25519_key && \
  gpg --batch --passphrase '' --quick-generate-key lab-ci default default 1d && \
  LOCAL=1 ./libexec/build-secrets.sh - && \
  LOCAL=1 ./main.sh -m - -- --impure
