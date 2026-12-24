{ ... }:
let
  src = ../../packages/openldap;
  data = "local/openldap/data";
  base = "dc=home,dc=arpa";
in
{
  name = "openldap-identity";
  requiredFeatures.kvm = false;
  nodes.machine =
    { pkgs, ... }:
    {
      imports = [ (import src { inherit pkgs; }).nixos ];
      environment.etc = {
        "local/openldap/slapd.conf".source = "${src}/etc/local/openldap/slapd.conf";
        "${data}/${base}.ldif".source = "${src}/etc/${data}/${base}.ldif";
        "${data}/${base}/uid=testuser.ldif".text = ''
          dn: uid=testuser
          objectClass: account
          objectClass: simpleSecurityObject
          uid: testuser
          userPassword: {SSHA}zvWzX6K/WFImjDvKqLHI099OmZPmdMXX
        '';
      };
      systemd.packages = [ (pkgs.linkFarm "openldap-units" { lib = src + "/lib"; }) ];
    };

  testScript = ''
    machine.wait_for_unit("slapd.service")
    uri = "ldapi://%2Frun%2Fopenldap%2Fldapi"
    base = "${base}"
    user = f"uid=testuser,{base}"
    machine.succeed("test -S /run/openldap/ldapi")
    assert not machine.succeed("ss -ltnH '( sport = :389 or sport = :636 )'").strip()
    tree = machine.succeed(f"ldapsearch -LLL -H {uri} -Q -Y EXTERNAL -b {base} dn")
    entries = {line[4:] for line in tree.splitlines() if line.startswith("dn: ")}
    assert entries == {base, user}
    error = machine.fail(f"ldapdelete -H {uri} -Q -Y EXTERNAL {user} 2>&1")
    assert "(53)" in error, error
    machine.succeed("systemctl restart slapd.service")
    machine.succeed(f"ldapwhoami -H {uri} -x -D {user} -w test-only")
    machine.fail(f"ldapwhoami -H {uri} -x -D {user} -w wrong")
    search = f"ldapsearch -LLL -H {uri} -x -b {user} -s base"
    result = machine.succeed(f"{search} -D {user} -w test-only")
    assert "uid: testuser" in result and "userPassword" not in result
    machine.fail(f"{search} | grep testuser")
  '';
}
