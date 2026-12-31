{ inputs, ... }:
let
  pin = builtins.fromJSON (builtins.readFile ../kernel.json);
in
{
  imports = [ inputs.den.flakeModule ];
  systems = [ "x86_64-linux" ];

  flake.lib.libretto = {
    host = "i586-unknown-linux-gnu";
    cpu = "pentium-mmx";
    kernel = pin;
  };

  perSystem =
    { system, ... }:
    let
      pkgs = inputs.nixpkgs-unstable.legacyPackages.${system};
      kernel = pkgs.callPackage ../kernel.nix { inherit pin; };
    in
    {
      packages = {
        inherit kernel;
        kernel-config = kernel.configfile;
        kernel-modules = kernel.modules;
      };

      checks.boot = import ../tests/boot.nix { inherit pkgs kernel; };

      formatter = pkgs.nixfmt;
      devShells.default = pkgs.mkShellNoCC {
        packages = [
          pkgs.actionlint
          pkgs.nixfmt
          pkgs.shellcheck
        ];
      };
    };
}
