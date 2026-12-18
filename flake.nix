{
  outputs =
    _:
    let
      src = import ./libexec/shellrc.nix;
      inherit (import src { }) channels toolchains;
      inherit (channels) stable;

      nix = stable.buildEnv {
        name = "lab-tools";
        paths =
          (
            with toolchains;
            conv
            ++ docker
            ++ javascript
            ++ m4
            ++ toolchains.nix
            ++ python
            ++ s3
            ++ sh
            ++ terraform
            ++ toml
            ++ unix
          )
          ++ (with stable; [
            awscli2
            deploy-rs
            kompose
            kubectl
            kubernetes-helm
            kustomize
            libossp_uuid
            rsync
          ]);
      };
    in
    {
      packages.${builtins.currentSystem} = {
        default = nix;
        sh = stable.runCommandLocal "shell-rc" { } "ln -sTnf -- '${src}' \"$out\"";
      };
      devShells.${builtins.currentSystem}.default = stable.mkShellNoCC {
        packages = [ nix ];
      };
    };
}
