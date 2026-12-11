{
  config,
  machine,
  pkgs,
  lib,
  ...
}:

let
  localProxy = config.services.cli-proxy-api.enableLocal;
  proxyUrl = if localProxy then "http://127.0.0.1:8317" else "https://agent-1.taileff843.ts.net:8317";
  authDir = "${config.home.homeDirectory}/configs/ai/cli-proxy-api/auths/${machine}";

  claudeCode = pkgs.llm-agents.claude-code;
  cliProxyApi = pkgs.cliproxyapi;
  cliProxyKey = "sk-local-cli-proxy-api";
  # codex links aws-lc as libssl.so and libcrypto.so, the same names OpenSSL
  # uses. Dev shells often put OpenSSL on LD_LIBRARY_PATH, which the loader
  # searches before RUNPATH, so codex loaded OpenSSL and failed with
  # "undefined symbol: EC_group_p384". Absolute paths skip that search.
  codexCli =
    pkgs.runCommand "codex-${pkgs.llm-agents.codex.version}"
      {
        nativeBuildInputs = [ pkgs.patchelf ];
        meta.mainProgram = "codex";
      }
      ''
        cp -r ${pkgs.llm-agents.codex} $out
        chmod -R u+w $out
        for bin in $out/libexec/codex/bin/*; do
          for dir in $(patchelf --print-rpath $bin | tr : ' '); do
            for lib in libssl.so libcrypto.so; do
              if [ -e $dir/$lib ]; then
                patchelf --replace-needed $lib $dir/$lib $bin
              fi
            done
          done
        done
      '';
  grokCli = pkgs.llm-agents.grok;
  grokAuthProvider = pkgs.writeShellScript "grok-cli-proxy-auth" ''
    ${pkgs.coreutils}/bin/printf '%s\n' ${lib.escapeShellArg cliProxyKey}
  '';

  requireCliProxyApi = lib.optionalString localProxy ''
    if ! ${pkgs.systemd}/bin/systemctl --user is-active --quiet cli-proxy-api.service; then
      echo "CLIProxyAPI is not running." >&2
      echo "Check it with: systemctl --user status cli-proxy-api.service" >&2
      echo "View logs with: journalctl --user -u cli-proxy-api.service" >&2
      exit 1
    fi
  '';

  claudeCommands =
    pkgs.runCommand "claude-commands"
      {
        nativeBuildInputs = [ pkgs.makeWrapper ];
      }
      ''
        mkdir -p "$out/bin"

        makeWrapper ${lib.getExe claudeCode} "$out/bin/claude" \
          --run ${lib.escapeShellArg requireCliProxyApi} \
          --unset ANTHROPIC_API_KEY \
          --set ANTHROPIC_BASE_URL "${proxyUrl}" \
          --set ANTHROPIC_AUTH_TOKEN ${lib.escapeShellArg cliProxyKey}

        makeWrapper "$out/bin/claude" "$out/bin/claude-gpt" \
          --add-flag "--dangerously-skip-permissions" \
          --set CLAUDE_CODE_ENABLE_GATEWAY_MODEL_DISCOVERY "1" \
          --set ANTHROPIC_MODEL "gpt-6-astra-fast(high)" \
          --set ANTHROPIC_DEFAULT_OPUS_MODEL "gpt-6-astra(high)" \
          --set ANTHROPIC_DEFAULT_FABLE_MODEL "gpt-6-astra(high)" \
          --set ANTHROPIC_DEFAULT_SONNET_MODEL "gpt-5.6-sol" \
          --set ANTHROPIC_DEFAULT_HAIKU_MODEL "gpt-5.6-luna" \
          --set CLAUDE_CODE_SUBAGENT_MODEL "gpt-5.6-sol"

        ln -s ${lib.getExe claudeCode} "$out/bin/claude-plain"
      '';

  # Custom providers use Codex's bundled catalog. Reuse the richer catalog
  # refreshed by codex-plain when this Codex home has one.
  useCodexCatalog = ''
    catalog="''${CODEX_HOME:-$HOME/.codex}/models_cache.json"
    if [[ -r "$catalog" ]] && ${lib.getExe pkgs.jq} -e '.models | type == "array" and length > 0' "$catalog" >/dev/null 2>&1; then
      set -- -c "model_catalog_json=\"$catalog\"" "$@"
    fi
  '';

  codexCommands =
    pkgs.runCommand "codex-commands"
      {
        nativeBuildInputs = [ pkgs.makeWrapper ];
      }
      ''
        mkdir -p "$out/bin"

        makeWrapper ${lib.getExe codexCli} "$out/bin/codex" \
          --run ${lib.escapeShellArg requireCliProxyApi} \
          --run ${lib.escapeShellArg useCodexCatalog} \
          --set CLI_PROXY_API_KEY ${lib.escapeShellArg cliProxyKey} \
          --add-flag "-c" \
          --add-flag ${lib.escapeShellArg ''model_provider="cli_proxy_api"''} \
          --add-flag "-c" \
          --add-flag ${lib.escapeShellArg ''model_providers.cli_proxy_api.name="CLIProxyAPI"''} \
          --add-flag "-c" \
          --add-flag ${lib.escapeShellArg ''model_providers.cli_proxy_api.base_url="${proxyUrl}/v1"''} \
          --add-flag "-c" \
          --add-flag ${lib.escapeShellArg ''model_providers.cli_proxy_api.env_key="CLI_PROXY_API_KEY"''} \
          --add-flag "-c" \
          --add-flag ${lib.escapeShellArg ''model_providers.cli_proxy_api.wire_api="responses"''} \
          --add-flag "-c" \
          --add-flag "features.apps=false"

        ln -s ${lib.getExe codexCli} "$out/bin/codex-plain"
      '';

  grokCommands =
    pkgs.runCommand "grok-commands"
      {
        nativeBuildInputs = [ pkgs.makeWrapper ];
      }
      ''
        mkdir -p "$out/bin"

        makeWrapper ${lib.getExe grokCli} "$out/bin/grok" \
          --run ${lib.escapeShellArg requireCliProxyApi} \
          --set GROK_AUTH_PROVIDER_COMMAND ${lib.escapeShellArg grokAuthProvider} \
          --set GROK_MODELS_BASE_URL "${proxyUrl}/v1"

        ln -s ${lib.getExe grokCli} "$out/bin/grok-plain"
      '';

  agyCli = pkgs.llm-agents.antigravity-cli;
  # agy keeps only 32 of the models the proxy lists, so name the useful ones.
  # agy offers each ID listed here, also one that the proxy does not list.
  # For a Gemini ID, it sends the name without the effort suffix, such as
  # gemini-4-hydrogen, and the effort as reasoning_effort, which the proxy
  # passes on. The oauth-model-alias entries in config.yaml map the bare names
  # to the proxy's models. So each effort of a family needs its ID here.
  agyModels = [
    "gemini-4-hydrogen-low"
    "gemini-4-hydrogen-medium"
    "gemini-4-hydrogen-high"
    "gemini-4-hydrogen-xhigh"
    "gemini-4-neon-low"
    "gemini-4-neon-medium"
    "gemini-4-neon-high"
    "gemini-4-neon-xhigh"
    "gemini-4-argon-low"
    "gemini-4-argon-medium"
    "gemini-4-argon-high"
    "gemini-4-carbon-low"
    "gemini-4-carbon-medium"
    "gemini-4-carbon-high"
    "gemini-3.8-flash-low"
    "gemini-3.8-flash-medium"
    "gemini-3.8-flash-high"
    "claude-fable-5-2"
    "claude-opus-5-5"
    "claude-sonnet-5-5"
    "claude-haiku-5-5"
    "gpt-6-astra"
    "gpt-6-astra-fast"
    "gpt-5.6-sol"
    "gpt-5.6-luna"
    "grok-4.7"
  ];

  agyCommands =
    pkgs.runCommand "agy-commands"
      {
        nativeBuildInputs = [ pkgs.makeWrapper ];
      }
      ''
        mkdir -p "$out/bin"

        # The default genai protocol drops tool call IDs when the proxy
        # translates to Claude, so Claude models fail on their first tool call.
        makeWrapper ${lib.getExe agyCli} "$out/bin/agy" \
          --run ${lib.escapeShellArg requireCliProxyApi} \
          --set AGY_LLM_GATEWAY_URL "${proxyUrl}" \
          --set AGY_LLM_GATEWAY_API_KEY ${lib.escapeShellArg cliProxyKey} \
          --set AGY_LLM_GATEWAY_WIRE_PROTOCOL "openai" \
          --set AGY_LLM_GATEWAY_MODELS ${lib.escapeShellArg (lib.concatStringsSep "," agyModels)}

        ln -s ${lib.getExe agyCli} "$out/bin/agy-plain"
      '';
in
{
  options.services.cli-proxy-api.enableLocal = lib.mkOption {
    type = lib.types.bool;
    default = machine == "agent-1";
    description = "Run CLI Proxy API locally as a systemd user service (Linux only) and connect agents to it instead of agent-1.";
  };

  config = {
    # Every host reads the same synced config.yaml, and CLIProxyAPI does not expand
    # variables in auth-dir, so config.yaml names ~/.cli-proxy-api/auths and this
    # symlink points that at one directory per host under ~/configs. Each host then
    # owns its credential files instead of overwriting the other hosts' copies.
    #
    # Give each host its own login per provider. A provider rotates the refresh
    # token on every refresh and revokes the previous one, so two hosts holding
    # copies of one grant lock each other out however the files are stored.
    # cli-proxy-api -config ~/.cli-proxy-api/config.yaml -claude-login
    # cli-proxy-api -config ~/.cli-proxy-api/config.yaml -codex-login
    # cli-proxy-api -config ~/.cli-proxy-api/config.yaml -xai-login
    home.activation.cliProxyApiAuthDir = lib.mkIf localProxy (
      lib.hm.dag.entryBefore [ "writeBoundary" ] ''
        run ${pkgs.coreutils}/bin/mkdir -p ${lib.escapeShellArg authDir}
      ''
    );

    home.file.".cli-proxy-api/config.yaml" = lib.mkIf localProxy {
      source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/configs/ai/cli-proxy-api/config.yaml";
      force = true;
    };

    home.file.".cli-proxy-api/auths" = lib.mkIf localProxy {
      source = config.lib.file.mkOutOfStoreSymlink authDir;
      force = true;
    };

    systemd.user.services.cli-proxy-api = lib.mkIf localProxy {
      Unit.Description = "CLIProxyAPI";
      Service = {
        Type = "simple";
        ExecStart = "${lib.getExe cliProxyApi} -config ${config.home.homeDirectory}/.cli-proxy-api/config.yaml";
        Restart = "on-failure";
        RestartSec = 5;
      };
      Install.WantedBy = [ "default.target" ];
    };

    home.packages = [
      agyCommands
      grokCommands
      codexCommands
      claudeCommands
    ]
    ++ lib.optional localProxy cliProxyApi;
  };
}
