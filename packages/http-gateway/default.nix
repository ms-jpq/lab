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
        "etc/local/credentials/gateway[.]session[.]js[.]age[.]hash"
      ];
      replace = true;
    }
  ];
}
