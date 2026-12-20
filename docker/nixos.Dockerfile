FROM nixos/nix:latest

WORKDIR /srv
COPY . .

ENV PATH="/srv/var/nix/bin:${PATH}" NIX_CONFIG="experimental-features = nix-command flakes"

RUN mkdir -p -- var && nix build --impure --no-write-lock-file --no-link --profile var/nix .

ENV LOCAL=1
SHELL ["/srv/var/nix/bin/bash", "-c"]

RUN --mount=type=tmpfs,target=/etc/ssh --mount=type=tmpfs,target=/root/.gnupg --mount=type=tmpfs,target=/run/gnupg <<'EOF'
set -Eeuo pipefail
shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

touch -- /.dockerenv
if ! [[ -f /etc/os-release ]]; then
  printf -- '%s\n' ID=nix > /etc/os-release
  sed -E -e 's/^ENV_//' -- ./packages/unix/share/doc/unix/examples/os-release.env >> /etc/os-release
fi

ssh-keygen -q -t ed25519 -N '' -f /etc/ssh/ssh_host_ed25519_key
chmod -- 0700 /root/.gnupg
export -- GPG_EXTRA_SOCKET=/run/gnupg/S.gpg-agent.extra
gpg-agent --daemon --extra-socket "$GPG_EXTRA_SOCKET"
mkdir -p -- ./var/gpg
ln -sTnfr -- "$GPG_EXTRA_SOCKET" ./var/gpg/S.gpg-agent
make test.setup-crypto

./main.sh -s -m -
./main.sh -m - -- --impure --override-input hardware "path:$PWD/machines/-/hardware.nix"
EOF
