# Read only data from the calling project. Never evaluate its flake or follow
# a URL supplied by a proposed lock file.
{
  repository,
  lock,
  kernel,
  getJSON,
  getText,
}:
let
  inherit (builtins)
    all
    attrNames
    compareVersions
    concatStringsSep
    filter
    head
    isString
    length
    match
    replaceStrings
    sort
    substring
    ;
  valid = re: value: isString value && match re value != null;
  revision = valid "[0-9a-f]{40}";
  version = valid "[1-9][0-9]*[.][0-9]+(-rc[1-9][0-9]*)?";
  ordered = replaceStrings [ "-rc" ] [ "pre" ];
  compare = a: b: compareVersions (ordered a) (ordered b);
  finix = repository == "rcouto/libretto-finix";
  repos = {
    den = "denful/den";
    flake-parts = "hercules-ci/flake-parts";
    import-tree = "denful/import-tree";
    nixpkgs-unstable = "nixos/nixpkgs";
  }
  // (if finix then { finix = "finix-community/finix"; } else { });
  roots = lock.nodes.${lock.root}.inputs;
  input = name: lock.nodes.${roots.${name}};
  branch = name: if name == "nixpkgs-unstable" then "nixos-unstable" else "main";
  fromExpectedRepo =
    name: spec: spec.type == "github" && "${spec.owner}/${spec.repo}" == repos.${name};
  checkInput =
    name:
    let
      n = input name;
    in
    fromExpectedRepo name n.original
    && fromExpectedRepo name n.locked
    && (n.original.ref or "main") == branch name
    && !(n.original ? rev)
    && revision n.locked.rev
    && valid "sha256-[a-zA-Z0-9+/]{43}=" n.locked.narHash;
  checkGraph =
    lock.version == 7
    && attrNames roots == attrNames repos
    && all checkInput (attrNames repos)
    && (input "flake-parts").inputs.nixpkgs-lib == [ "nixpkgs-unstable" ];
  short = substring 0 12;
  previewInput =
    name:
    let
      current = (input name).locked.rev;
      next = (getJSON "https://api.github.com/repos/${repos.${name}}/commits/${branch name}").sha;
    in
    if !revision next then
      throw "Invalid upstream revision for ${name}"
    else if next == current then
      "- ${name} stays at `${short current}`"
    else
      "- ${name} would move from `${short current}` to `${short next}`";

  mainline =
    let
      results =
        filter (r: r.moniker == "mainline")
          (getJSON "https://www.kernel.org/releases.json").releases;
    in
    if length results != 1 || !version (head results).version then
      throw "Expected one Linux mainline release"
    else
      (head results).version;

  # A release listing is a hint only. Promotion also needs verified provenance
  # and an archive digest, which this read-only preview never generates.
  published =
    let
      releases = getJSON "https://api.github.com/repos/rcouto/libretto-kernel/releases?per_page=100";
      tags = map (r: r.tag_name) (filter (r: !r.draft && !r.prerelease) releases);
      versions = map (t: builtins.substring 1 (builtins.stringLength t) t) tags;
    in
    if tags == [ ] then
      null
    else if !all (valid "v[1-9][0-9]*[.][0-9]+(-rc[1-9][0-9]*)?") tags then
      throw "Unexpected kernel release tag"
    else
      head (sort (a: b: compare a b > 0) versions);

  # Final releases have a checksum index. For release candidates kernel.org
  # points to a different archive service. Leave those for release verification.
  checkTarball =
    let
      major = head (builtins.split "[.]" kernel.version);
      index = getText "https://cdn.kernel.org/pub/linux/kernel/v${major}.x/sha256sums.asc";
      entry = "${kernel.sha256}  linux-${kernel.version}.tar.xz";
    in
    builtins.elem entry (builtins.split "\n" index);
  candidate = if finix then published else mainline;
  target = if finix then "Libretto kernel" else "Linux mainline";
  kernelLine =
    if kernel == null && !finix then
      throw "Missing mainline kernel pin"
    else if kernel != null && !(version kernel.version && valid "[0-9a-f]{64}" kernel.sha256) then
      throw "Invalid kernel version or SHA-256 pin"
    else if !finix && valid "[0-9]+[.][0-9]+" kernel.version && !checkTarball then
      throw "Pinned checksum does not match the kernel.org tarball index"
    else if candidate == null && kernel == null then
      "- Waiting for the first published Libretto kernel"
    else if candidate == null then
      throw "No published kernel for the existing pin"
    else if kernel == null then
      "- First ${target} candidate `${candidate}` needs verification"
    else if compare candidate kernel.version < 0 then
      throw "Refusing an older kernel candidate"
    else if candidate == kernel.version then
      "- ${target} stays at `${candidate}`"
    else
      "- ${target} would move from `${kernel.version}` to `${candidate}` after verification";
in
if !finix && repository != "rcouto/libretto-kernel" then
  throw "Unsupported project"
else if !checkGraph then
  throw "Unexpected source, branch or lock data"
else
  concatStringsSep "\n" (
    [
      "## Dependency preview for ${repository}"
      ""
      kernelLine
    ]
    ++ map previewInput (attrNames repos)
    ++ [
      ""
      "Read-only preview. No files or releases changed."
      ""
    ]
  )
