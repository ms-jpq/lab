{
  pkgs,
  run,
  tools,
  ...
}:
run "openldap-passwd"
  (with pkgs; [
    gnum4
    jq
  ])
  [
    ../../libexec/ldap-passwd.sh
    ../../libexec/read-facts.sh
    ../../packages/unix/lib/libexec/m4
    ../../packages/openldap/etc/local/credentials/data.m4.ldif
  ]
  ''
    cp -R libexec packages "$TMPDIR/"
    cd "$TMPDIR"
    chmod -R u+w libexec packages
    patchShebangs --build libexec packages
    DIR=.facts/machines/dogs
    mkdir -p var "$DIR" .facts/machines/hounds
    ln -s ${tools} var/nix
    echo '{}' > "$DIR/.json"
    for ACCOUNT in spot ungrouped; do
      ./libexec/ldap-passwd.sh "$ACCOUNT" dogs > "$TMPDIR/password"
      grep -Eq '^[a-f0-9]{128}$' "$TMPDIR/password"
    done
    grep '^ungrouped:' "$DIR/.passwd" > "$TMPDIR/unchanged"
    grep '^spot:' "$DIR/.passwd" > "$TMPDIR/old"
    ./libexec/ldap-passwd.sh spot dogs hounds > "$TMPDIR/password"
    grep -q '^spot:{SSHA}' .facts/machines/hounds/.passwd
    grep -Eq '^[a-f0-9]{128}$' "$TMPDIR/password"
    grep '^ungrouped:' "$DIR/.passwd" | cmp - "$TMPDIR/unchanged"
    test "$(grep -c '^spot:' "$DIR/.passwd")" = 1
    if grep -Fxqf "$TMPDIR/old" "$DIR/.passwd"; then exit 1; fi
    test "$(stat -c %a "$DIR/.passwd")" = 600
    echo '{"ENV_LDAP_GROUPS":["media"],"ENV_LDAP_USERS":["spot@media"]}' > "$DIR/.json"
    ./libexec/read-facts.sh "$DIR/" | ./packages/unix/lib/libexec/m4/m4.sh ./packages/openldap/etc/local/credentials/data.m4.ldif > "$TMPDIR/data"
    grep -qx "member: uid=media,domainComponent=arpa" "$TMPDIR/data"
    grep -qx "member: uid=spot,domainComponent=arpa" "$TMPDIR/data"
    test "$(grep -c '^member:' "$TMPDIR/data")" = 2
    awk '/^uid: / { USERNAME = $2 } /^userPassword: / { print USERNAME ":" $2 }' "$TMPDIR/data" | cmp - "$DIR/.passwd"
  ''
