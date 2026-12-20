FROM nixos/nix:latest

WORKDIR /srv
COPY . .

ENV PATH="/srv/var/nix/bin:${PATH}" NIX_CONFIG="experimental-features = nix-command flakes"

RUN mkdir -p -- var && nix build --impure --no-write-lock-file --no-link --profile var/nix .

ENV LOCAL=1

RUN --mount=type=tmpfs,target=/etc/ssh --mount=type=tmpfs,target=/root/.gnupg --mount=type=tmpfs,target=/srv/var/gpg <<'EOF'
set -eu
touch -- /.dockerenv
if [ ! -f /etc/os-release ]; then
  echo ID=nix > /etc/os-release
  sed -E -e 's/^ENV_//' packages/unix/share/doc/unix/examples/os-release.env >> /etc/os-release
fi

ssh-keygen -q -t ed25519 -N '' -f /etc/ssh/ssh_host_ed25519_key
chmod 0700 /root/.gnupg
export -- GPG_EXTRA_SOCKET=/srv/var/gpg/S.gpg-agent
gpg-agent --daemon --extra-socket "$GPG_EXTRA_SOCKET"
make test.setup-crypto

./main.sh -s -m -
./main.sh -m - -- --impure
EOF
