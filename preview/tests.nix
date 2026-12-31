# Offline tests. The injected reader responds only to the fixture endpoints.
let
  lock = builtins.fromJSON (builtins.readFile ../flake.lock);
  revision = "0000000000000000000000000000000000000000";
  sha256 = "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef";
  kernel = {
    version = "7.4";
    inherit sha256;
  };
  mainline = v: {
    moniker = "mainline";
    version = v;
  };
  release = tag_name: {
    inherit tag_name;
    draft = false;
    prerelease = false;
  };
  data = {
    "https://www.kernel.org/releases.json".releases = [
      {
        moniker = "stable";
        version = "7.3.8";
      }
      (mainline "7.4")
    ];
    "https://api.github.com/repos/denful/den/commits/main".sha = lock.nodes.den.locked.rev;
    "https://api.github.com/repos/denful/import-tree/commits/main".sha =
      lock.nodes.import-tree.locked.rev;
    "https://api.github.com/repos/hercules-ci/flake-parts/commits/main".sha =
      lock.nodes.flake-parts.locked.rev;
    "https://api.github.com/repos/nixos/nixpkgs/commits/nixos-unstable".sha =
      lock.nodes.nixpkgs-unstable.locked.rev;
    "https://api.github.com/repos/finix-community/finix/commits/main".sha = revision;
    "https://api.github.com/repos/rcouto/libretto-kernel/releases?per_page=100" = [ ];
  };
  base = {
    inherit lock kernel;
    repository = "rcouto/libretto-kernel";
  };
  finix = {
    repository = "rcouto/libretto-finix";
    kernel = null;
    lock = lock // {
      nodes = lock.nodes // {
        root.inputs = lock.nodes.root.inputs // {
          finix = "finix";
        };
        finix = {
          original = {
            type = "github";
            owner = "finix-community";
            repo = "finix";
            ref = "main";
          };
          locked = {
            type = "github";
            owner = "finix-community";
            repo = "finix";
            rev = revision;
            narHash = lock.nodes.den.locked.narHash;
          };
          flake = false;
        };
      };
    };
  };
  preview =
    project: updates:
    import ./report.nix (
      project
      // {
        getJSON = url: (data // updates).${url};
        getText =
          url:
          assert url == "https://cdn.kernel.org/pub/linux/kernel/v7.x/sha256sums.asc";
          "signed index\n${sha256}  linux-7.4.tar.xz\nother archives\n";
      }
    );
  fails = project: updates: !(builtins.tryEval (preview project updates)).success;
  contains = pattern: text: builtins.match (".*" + pattern + ".*") text != null;
  linux = versions: { "https://www.kernel.org/releases.json".releases = map mainline versions; };
  releases = values: {
    "https://api.github.com/repos/rcouto/libretto-kernel/releases?per_page=100" = values;
  };
  tests = {
    unchanged = !(contains "would move" (preview base { }));
    mainlineOnly = contains "Linux mainline stays at `7[.]4`" (preview base { });
    candidate = contains "to `7[.]5-rc1`" (preview base (linux [ "7.5-rc1" ]));
    finalAfterRc = contains "to `7[.]4`" (
      preview (
        base
        // {
          kernel = kernel // {
            version = "7.4-rc7";
          };
        }
      ) { }
    );
    updatedInput = contains "den would move" (
      preview base {
        "https://api.github.com/repos/denful/den/commits/main".sha = revision;
      }
    );
    firstReleasePending = contains "Waiting for the first" (preview finix { });
    firstRelease = contains "candidate `7[.]10`" (
      preview finix (releases [
        (release "v7.9")
        ((release "v8.0") // { draft = true; })
        ((release "v8.1") // { prerelease = true; })
        (release "v7.10")
      ])
    );
    noMainline = fails base (linux [ ]);
    duplicateMainline = fails base (linux [
      "7.4"
      "7.5"
    ]);
    olderKernel = fails base (linux [ "7.3" ]);
    badHash = fails (
      base
      // {
        kernel = kernel // {
          sha256 = "bad";
        };
      }
    ) { };
    wrongDigest = fails (
      base
      // {
        kernel = kernel // {
          sha256 = builtins.hashString "sha256" "unexpected archive";
        };
      }
    ) { };
    badRevision = fails base {
      "https://api.github.com/repos/denful/den/commits/main".sha = "invalid";
    };
    unknownProject = fails (base // { repository = "example/other"; }) { };
    wrongSource = fails (
      base
      // {
        lock = lock // {
          nodes = lock.nodes // {
            den = lock.nodes.den // {
              original = lock.nodes.den.original // {
                owner = "other";
              };
            };
          };
        };
      }
    ) { };
    badTag = fails finix (releases [ (release "unreviewed-tag") ]);
    disappeared = fails (finix // { inherit kernel; }) { };
  };
  failed = builtins.filter (name: !tests.${name}) (builtins.attrNames tests);
in
if failed == [ ] then
  { passed = builtins.length (builtins.attrNames tests); }
else
  throw "Failed preview tests: ${builtins.concatStringsSep ", " failed}"
