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
  version = "8.1.29-unstable-2026-12-17";

  src = fetchFromGitHub {
    owner = "router-for-me";
    repo = "CLIProxyAPI";
    rev = "c12a09696574d1c87a3ea47906a84027956ffee1";
    hash = "sha256-uxv87u954y4wP8/cSn24KWME2qQdF2Wx7BfRL9OAy3M=";
  };

  vendorHash = "sha256-6+KqDPTFFzgTkSvtsb26kUCwT5N6VfcS7qPDMAdFFQM=";

  # Upstream blocks an account for a model for 12h after one bare 404. The
  # Antigravity backend sometimes returns a one-off 404 for a model the account
  # serves, so one blip took Neon away for half a day. Block for 1 minute.
  # lessismore: upstream tests that use a 404 as a long block fail with this
  # patch; the build runs only cmd/server tests. Revisit when the patch stops
  # applying after `just update-ai`, or upstream makes this configurable.
  patches = [ ./404-cooldown.patch ];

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
