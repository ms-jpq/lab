{ ... }:
let
  src = ../../packages/openldap;
  data = "local/openldap/data";
  base = "dc=home,dc=arpa";
in
{
  name = "openldap-identity";
  nodes.machine =
    { pkgs, ... }:
    {
      imports = [ (import src { inherit pkgs; }).nixos ];
      environment.etc = {
        "local/openldap/slapd.ldif".source = "${src}/etc/local/openldap/slapd.ldif";
        "${data}/${base}.ldif".source = "${src}/etc/${data}/${base}.ldif";
        "${data}/${base}/uid=testuser.ldif".text = ''
          dn: uid=testuser
          objectClass: account
          objectClass: simpleSecurityObject
          structuralObjectClass: account
          uid: testuser
          userPassword: {SSHA}zvWzX6K/WFImjDvKqLHI099OmZPmdMXX
        '';
      };
      systemd.packages = [ (pkgs.linkFarm "openldap-units" { lib = src + "/lib"; }) ];
    };

  testScript = ''
    machine.wait_for_unit("slapd.service")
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
  '';
}
