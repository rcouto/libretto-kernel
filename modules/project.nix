{ inputs, ... }:
{
  imports = [ inputs.den.flakeModule ];
  systems = [ "x86_64-linux" ];

  flake.lib.libretto = {
    host = "i586-unknown-linux-gnu";
    cpu = "pentium-mmx";
    kernel = builtins.fromJSON (builtins.readFile ../kernel.json);
  };

  perSystem =
    { system, ... }:
    let
      pkgs = inputs.nixpkgs-unstable.legacyPackages.${system};
    in
    {
      formatter = pkgs.nixfmt;
      devShells.default = pkgs.mkShellNoCC {
        packages = [
          pkgs.actionlint
          pkgs.nixfmt
        ];
      };
    };
}
