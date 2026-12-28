{ pkgs, run, ... }:
let
  python = pkgs.python3.withPackages (ps: [ ps.python-ldap ]);
in
run "openldap-auth" [ python ] [ ../../packages/openldap ] ''
  python3 - <<'PY'
  from base64 import b64encode
  from runpy import run_path
  from unittest.mock import patch

  header = "Basic " + b64encode(b"rover:test-only").decode()
  with patch("ldap.initialize") as initialize:
      authenticate = run_path("packages/openldap/lib/libexec/openldap/http-proxy.py")["_authenticate"]
      directory = initialize.return_value
      for root in [[], [("", {})], [("", {"namingContexts": []})],
                   [("", {"namingContexts": [b""]})],
                   [("", {"namingContexts": [b"dc=arpa", b"dc=example"]})]]:
          directory.search_s.return_value = root
          assert authenticate(header) is None, root
      directory.simple_bind_s.assert_not_called()

      directory.search_s.side_effect = [[("", {"namingContexts": [b"dc=arpa"]})], []]
      assert authenticate(header) == ("rover", [])
      directory.simple_bind_s.assert_called_once_with("uid=rover,dc=arpa", b"test-only")
  PY
''
