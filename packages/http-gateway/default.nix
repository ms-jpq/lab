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
        "etc/local/credentials/gateway[.]session[.]js[.]age[.]hash"
      ];
      replace = true;
    }
  ];
}
