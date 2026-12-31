let
  env = builtins.getEnv;
  root = if env "GITHUB_WORKSPACE" != "" then env "GITHUB_WORKSPACE" else env "PWD";
  repository =
    if env "GITHUB_REPOSITORY" != "" then
      env "GITHUB_REPOSITORY"
    else
      "rcouto/${builtins.baseNameOf root}";
  readJSON = path: builtins.fromJSON (builtins.readFile path);
in
import ./report.nix {
  inherit repository;
  lock = readJSON (root + "/flake.lock");
  kernel = readJSON (root + "/kernel.json");
  getText = url: builtins.readFile (builtins.fetchurl url);
  getJSON = url: readJSON (builtins.fetchurl url);
}
