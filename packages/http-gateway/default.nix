{ ... }:
{
  imports = [
    ../certbot
    ../console
    ../mtls
    ../nginx
  ];

  tracks = [
    {
      unit = "nginx";
      patterns = [
        "etc/local/credentials/allowlist[.]nginx[.]js[.]age[.]hash"
        "etc/local/credentials/.*[.]htpasswd([.]js)?[.]age[.]hash"
      ];
      replace = true;
    }
  ];
}
