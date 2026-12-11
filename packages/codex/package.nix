stock:
let
  # numtide's llm-agents still ships Codex 0.175.0. Linux builds the release in
  # hashes.json from numtide's own recipe, with the fork-cache patch ported to
  # it; macOS keeps stock 0.175.0 with family.patch.
  # lessismore: a hand-pinned release, Linux only. Revisit when llm-agents ships
  # 0.177.1 or newer: move family-0.177.1.patch to family.patch, and delete
  # hashes.json and this block.
  pin = builtins.fromJSON (builtins.readFile ./hashes.json);
  base =
    if stock.stdenv.hostPlatform.isLinux && builtins.compareVersions stock.version pin.version < 0 then
      stock.override { versionData = pin; }
    else
      stock;
  patch = if base.version == pin.version then ./family-0.177.1.patch else ./family.patch;
in
if builtins.pathExists ./family.patch then
  base.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ patch ];
  })
else
  base
