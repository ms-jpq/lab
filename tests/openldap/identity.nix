{ ... }:
let
  src = ../../packages/openldap;
  base = "dc=arpa";
in
{
  name = "openldap-identity";
  nodes.machine =
    { pkgs, ... }:
    let
      data =
        pkgs.runCommand "openldap-fixture.ldif"
          {
            nativeBuildInputs = [ pkgs.gnum4 ];
          }
          ''
            set -Eeuo pipefail
            HASH='{SSHA}zvWzX6K/WFImjDvKqLHI099OmZPmdMXX'
            m4 --prefix-builtins --fatal-warnings \
              -DENV_LDAP_GROUPS=media,root,med,gateway,llama,otlp \
              -DENV_LDAP_USERS=testuser@media,spot@gateway \
              -DSEC_LDAP_PASSWD="testuser:$HASH,ungrouped:$HASH,spot:$HASH,llama:$HASH,otlp:$HASH" \
              ${../../packages/unix/lib/libexec/m4/prelude.m4} ${src}/etc/local/credentials/data.m4.ldif > "$out"
          '';
    in
    {
      imports = [ (import src { inherit pkgs; }).nixos ];
      services.nginx = {
        enable = true;
        commonHttpConfig = builtins.readFile (src + "/etc/local/nginx/http.d/1-openldap.nginx");
      };
      environment.etc = {
        "local/nginx/include/openldap.nginx".source = src + "/etc/local/nginx/include/openldap.nginx";
        "local/openldap/slapd.ldif".source = "${src}/etc/local/openldap/slapd.ldif";
      };
      systemd = {
        tmpfiles.rules = [ "d /run/local/nginx 0755 nginx nginx -" ];
        services.slapd = {
          overrideStrategy = "asDropin";
          serviceConfig.LoadCredential = [
            ""
            "data.ldif:${data}"
          ];
        };
        packages = [ (pkgs.linkFarm "openldap-units" { lib = src + "/lib"; }) ];
        targets =
          (import ../../packages/nix/etc/local/nix/libexec/utils.nix { inherit (pkgs) lib; }).systemdTargets
            (src + "/lib/systemd/system");
      };
    };

  testScript = ''
    from base64 import b64encode

    machine.wait_for_unit("slapd.service")
    machine.succeed("test ! -e /etc/local/openldap/data.ldif")
    machine.succeed("runuser -u openldap -- test -r /run/credentials/slapd.service/data.ldif")
    machine.fail("runuser -u nobody -- test -r /run/credentials/slapd.service/data.ldif")
    machine.succeed("slapschema -F /run/openldap/slapd.d -b ${base}")
    uri = "ldapi://%2Frun%2Fopenldap%2Fldapi"
    base = "${base}"
    user = f"uid=testuser,{base}"
    machine.succeed("test -S /run/openldap/ldapi")
    assert not machine.succeed("ss -ltnH '( sport = :389 or sport = :636 )'").strip()
    search = f"ldapsearch -LLL -H {uri} -b {user} -s base"
    for auth in ["-x", "-Q -Y EXTERNAL"]:
        assert not machine.succeed(f"{search} {auth}").strip()
        error = machine.fail(f"ldapsearch -LLL -H {uri} {auth} -b cn=config -s base 2>&1")
        assert "(32)" in error, error
    error = machine.fail(f"ldapdelete -H {uri} -Q -Y EXTERNAL {user} 2>&1")
    assert "(53)" in error, error
    machine.succeed("systemctl restart slapd.service")
    bind = f"ldapwhoami -H {uri} -x -D {user}"
    assert machine.succeed(f"{bind} -w test-only").strip() == f"dn:{user}"
    error = machine.fail(f"{bind} -w wrong 2>&1")
    assert "(49)" in error, error
    assert not machine.succeed(f"{search} -x -D {user} -w test-only").strip()
    groups = f"ldapsearch -LLL -H {uri} -x -b {base} -s one"
    assert not machine.succeed(f"{groups} '(cn=*)'").strip()
    visible = machine.succeed(f"{groups} -D {user} -w test-only '(cn=*)'").strip()
    assert visible.splitlines() == [f"dn: cn=media,{base}", "cn: media"], visible
    machine.wait_for_open_unix_socket("/run/openldap-auth/http.sock")
    machine.succeed("test $(stat -c %U:%G /run/openldap-auth/http.sock) = openldap:openldap")
    machine.fail("runuser -u nobody -- test -w /run/openldap-auth/http.sock")
    machine.wait_for_open_unix_socket("/run/local/nginx/openldap.sock")
    curl = "curl -si --unix-socket /run/local/nginx/openldap.sock -H 'X-Forwarded-Groups: root' -H 'X-Forwarded-User: other' http://localhost/"
    token = b64encode(b"testuser:test-only").decode()
    for scheme in ["Basic", "Bearer", "Custom"]:
        headers = machine.succeed(f"{curl} -H 'Authorization: {scheme} {token}'").lower().splitlines()
        assert "204" in headers[0], headers
        assert "x-forwarded-user: testuser" in headers, headers
        assert "x-forwarded-groups: media" in headers, headers
    for account in ["llama", "otlp"]:
        headers = machine.succeed(f"{curl} -u {account}:test-only").lower().splitlines()
        assert f"x-forwarded-groups: {account}" in headers, headers
    headers = machine.succeed(f"{curl} -u ungrouped:test-only").lower().splitlines()
    assert "204" in headers[0] and "x-forwarded-user: ungrouped" in headers, headers
    assert "x-forwarded-groups:" in [h.strip() for h in headers], headers
    for auth in ["", "-u testuser:", "-u testuser:wrong", "-u other:test-only", "-H 'Authorization: Bearer invalid'"]:
        response = machine.succeed(f"{curl} {auth}").lower()
        assert "401" in response.splitlines()[0] and "x-forwarded-" not in response, response
  '';
}
