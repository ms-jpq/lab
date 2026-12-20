FROM nixos/nix:latest

WORKDIR /srv
COPY . .

ENV PATH="/srv/var/nix/bin:${PATH}" NIX_CONFIG="experimental-features = nix-command flakes"

RUN mkdir -p -- var && nix build --impure --no-write-lock-file --no-link --profile var/nix .

ENV LOCAL=1

RUN --mount=type=tmpfs,target=/etc/ssh --mount=type=tmpfs,target=/root/.gnupg --mount=type=tmpfs,target=/run/user <<'EOF'
set -eu
touch -- /.dockerenv
if [ ! -f /etc/os-release ]; then
  echo ID=nix > /etc/os-release
  sed -E -e 's/^ENV_//' packages/unix/share/doc/unix/examples/os-release.env >> /etc/os-release
fi

ssh-keygen -q -t ed25519 -N '' -f /etc/ssh/ssh_host_ed25519_key
chmod 0700 /root/.gnupg
install -d -m 0700 /run/user/0 /run/user/0/gnupg
make test.setup-crypto

SOCKET="$(gpgconf --list-dirs agent-extra-socket)"
BUILDERS="$(awk -F: '/^nixbld[0-9]+:/ { print $3 }' /etc/passwd)"
for ID in $BUILDERS; do
  install -d -m 0700 -o "$ID" "/run/user/$ID" "/run/user/$ID/gnupg"
  ln -- "$SOCKET" "/run/user/$ID/gnupg/S.gpg-agent"
done

./libexec/build-secrets.sh -
./main.sh -m - -- --impure
EOF
