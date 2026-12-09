# Adapted from the archived https://github.com/tfausak/linear-nix.
# `just update-linear-cli` pins the latest release.
{
  lib,
  stdenv,
  stdenvNoCC,
  fetchurl,
  fetchFromGitHub,
  makeWrapper,
  patchelf,
}:

let
  source =
    {
      x86_64-linux = {
        target = "x86_64-unknown-linux-gnu";
        hash = "sha256-re8Gob13NflkVhrHSjpT8keNgq9zAsReR/hxgho0fZo=";
      };
      aarch64-darwin = {
        target = "aarch64-apple-darwin";
        hash = "sha256-2cbfcS5aYLyu9+FyNufxZpJwruZg09jsSgwk/+l/Ajk=";
      };
    }
    .${stdenvNoCC.hostPlatform.system};
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "linear-cli";
  version = "4.1.0";

  src = fetchurl {
    url = "https://github.com/schpet/linear-cli/releases/download/v${finalAttrs.version}/linear-${source.target}.tar.xz";
    inherit (source) hash;
  };
  sourceRoot = "linear-${source.target}";
  skillSource = fetchFromGitHub {
    owner = "schpet";
    repo = "linear-cli";
    tag = "v${finalAttrs.version}";
    hash = "sha256-ChpYFqk0D1T7qtpG3IdV8o7nVY4Ukr1IQWhk+3jGaSU=";
  };

  nativeBuildInputs = lib.optionals stdenvNoCC.hostPlatform.isLinux [
    makeWrapper
    patchelf
  ];

  # The Deno executable carries its JavaScript payload at the end of the file.
  # A full fixup with patchelf corrupts that payload, and starting it through
  # ld.so breaks the /proc/self/exe lookup that finds it. Setting only the
  # interpreter keeps the payload intact, so the binary runs on hosts without
  # nix-ld. LD_LIBRARY_PATH points it at libstdc++.
  dontFixup = true;
  installPhase = ''
    runHook preInstall
  ''
  + (
    if stdenvNoCC.hostPlatform.isLinux then
      ''
        install -Dm755 linear $out/libexec/linear
        patchelf --set-interpreter "${stdenv.cc.bintools.dynamicLinker}" $out/libexec/linear
        makeWrapper $out/libexec/linear $out/bin/linear \
          --set LD_LIBRARY_PATH "${lib.makeLibraryPath [ stdenv.cc.cc.lib ]}"
      ''
    else
      ''
        install -Dm755 linear $out/bin/linear
      ''
  )
  + ''
    mkdir -p $out/share/linear-cli/skills/linear-cli
    # Since 4.0 the skill is a stub that defers to `linear skill show`.
    cp $skillSource/skills/linear-cli/SKILL.md $out/share/linear-cli/skills/linear-cli/
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    test -f $out/share/linear-cli/skills/linear-cli/SKILL.md
    # The build sandbox has no nix-ld, so this fails if the binary needs it.
    HOME=$TMPDIR $out/bin/linear --version | grep -qF "${finalAttrs.version}"
    runHook postInstallCheck
  '';

  meta = {
    description = "Linear issue tracker CLI";
    homepage = "https://github.com/schpet/linear-cli";
    license = lib.licenses.mit;
    platforms = [
      "x86_64-linux"
      "aarch64-darwin"
    ];
    mainProgram = "linear";
  };
})
