{ pkgs, ... }:
let
  llama = pkgs.llama-cpp.override { vulkanSupport = true; };
in
{
  tracks = [
    {
      unit = "0-llama";
      patterns = [
        "etc/local/default/llama[.]env"
        "etc/local/default/model[.]llama[.]ini"
      ];
      nixValues = [ llama ];
      replace = true;
    }
  ];

  nixos = {
    environment.systemPackages = [ llama ];

    users.groups.nginx = { };
  };
}
