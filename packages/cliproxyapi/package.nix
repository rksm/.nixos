# CLIProxyAPI built from the dev branch. `just update-ai` runs
# nix-update --version=branch=dev on this file, which rewrites
# version, rev, hash, and vendorHash. Point owner at a fork to use it.
{
  lib,
  buildGoModule,
  fetchFromGitHub,
  fetchurl,
  go,
}:

let
  # Upstream go.mod requires a newer Go patch release than nixpkgs ships.
  # lessismore: pinned Go toolchain must be bumped by hand. Revisit when
  # nixpkgs go reaches the version in upstream go.mod, then drop this override.
  go_1_26_10 = go.overrideAttrs (finalAttrs: _: {
    version = "1.26.10";
    src = fetchurl {
      url = "https://go.dev/dl/go${finalAttrs.version}.src.tar.gz";
      hash = "sha256-/WPog7ovK/ypPBZGsx6+9j4rHk0rMXyXidl2po2B828=";
    };
  });
in
(buildGoModule.override { go = go_1_26_10; }) (finalAttrs: {
  pname = "cliproxyapi";
  version = "8.1.20-unstable-2026-12-10";

  src = fetchFromGitHub {
    owner = "router-for-me";
    repo = "CLIProxyAPI";
    rev = "fbd0bc92f746df2bc57ffbe747bf8bd7af82826c";
    hash = "sha256-8dePRauH4vbS/vAtgVxUeDSXAl354pk0r6ELWurmbyg=";
  };

  vendorHash = "sha256-WUbMD30d1CU1KWFey8dIG0K/lO4TCObiuDJowITRwk8=";

  # The remote catalog also replaces the embedded one at runtime. Fill the
  # gap only for tiers with Astra, and defer to upstream once it lists 6.3.
  postPatch = ''
    signature='func WithCodexBuiltins(models []*ModelInfo) []*ModelInfo {'
    substituteInPlace internal/registry/model_definitions.go \
      --replace-fail "$signature" "$signature"'
      if prev := findStaticModel(models, "gpt-6.2-astra"); prev != nil && findStaticModel(models, "gpt-6.3-astra") == nil {
        astra := *prev
        astra.ID = "gpt-6.3-astra"
        astra.Version = "gpt-6.3"
        astra.DisplayName = "GPT-6.3-Astra"
        astra.Description = "Our most capable model for complex coding and professional work."
        astra.Thinking = &ThinkingSupport{Levels: []string{"low", "medium", "high", "xhigh", "max", "ultra", "persistent"}}
        models = append(models, &astra)
      }'
  '';

  subPackages = [ "cmd/server" ];

  ldflags = [
    "-s"
    "-w"
    "-X main.Version=${finalAttrs.version}"
    "-X main.Commit=${finalAttrs.src.rev}"
    "-X main.BuildDate=1970-01-01T00:00:00Z"
  ];

  # Upstream releases ship the cmd/server binary under this name.
  postInstall = ''
    mv $out/bin/server $out/bin/cli-proxy-api
  '';

  meta = {
    description = "Unified proxy providing OpenAI/Gemini/Claude/Codex compatible APIs for AI coding CLI tools";
    homepage = "https://github.com/router-for-me/CLIProxyAPI";
    license = lib.licenses.mit;
    mainProgram = "cli-proxy-api";
  };
})
