{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  src = inputs.telegram-mcp;
  state = "${config.home.homeDirectory}/.config/telegram-mcp";
  port = "18765";
  # The stable nixpkgs SDKs predate the server's API layer. Use the pure Python
  # wheels and hashes pinned by this release, with their dependencies from Nix.
  locked = (builtins.fromTOML (builtins.readFile "${src}/uv.lock")).package;
  python = pkgs.python313.withPackages (
    p:
    let
      wheel =
        name: dependencies:
        let
          package = lib.findSingle (x: x.name == name) null null locked;
          artifact = lib.findFirst (w: lib.hasSuffix "-py3-none-any.whl" w.url) null package.wheels;
        in
        p.buildPythonPackage {
          pname = name;
          inherit (package) version;
          inherit dependencies;
          format = "wheel";
          src = pkgs.fetchurl {
            inherit (artifact) url;
            sha256 = lib.removePrefix "sha256:" artifact.hash;
          };
        };
    in
    [
      (wheel "telethon" [
        p.pyaes
        p.rsa
      ])
      (wheel "mcp" (
        p.mcp.dependencies
        ++ [
          p.typing-extensions
          p.typing-inspection
        ]
      ))
      p.python-dotenv
      p.click
      p.httpx
      p.pillow
      p.pypdf
      p.python-json-logger
      p.qrcode
    ]
  );
  serve = pkgs.writeShellScript "telegram-mcp-server" ''
    set -eu
    umask 077
    test -s '${state}/.env' || exit 0
    cd '${state}'
    # Upstream accepts unauthenticated HTTP when this variable is missing.
    TELEGRAM_MCP_HTTP_TOKEN="$(${python}/bin/python -m dotenv -f .env get TELEGRAM_MCP_HTTP_TOKEN)"
    export TELEGRAM_MCP_HTTP_TOKEN TELEGRAM_EXPOSED_TOOLS=read-only
    exec ${python}/bin/python -m dotenv -f .env run --no-override -- \
      ${python}/bin/python ${src}/main.py --transport http --host 127.0.0.1 --port ${port}
  '';
  client = pkgs.writeShellScriptBin "telegram-mcp" ''
    set -eu
    if ! test -s '${state}/.env'; then
      echo 'Run telegram-mcp-login in your terminal first.' >&2
      exit 1
    fi
    API_ACCESS_TOKEN="$(${python}/bin/python -m dotenv -f '${state}/.env' get TELEGRAM_MCP_HTTP_TOKEN)"
    export API_ACCESS_TOKEN
    exec ${lib.getExe pkgs.mcp-proxy} --transport streamablehttp http://127.0.0.1:${port}/mcp
  '';
  login = pkgs.writeShellScriptBin "telegram-mcp-login" ''
    set -eu
    umask 077
    mkdir -p '${state}'
    cd '${state}'
    ${python}/bin/python ${./telegram-mcp-login.py}
    ${
      if pkgs.stdenv.isDarwin then
        ''exec /bin/launchctl kickstart -k "gui/$(id -u)/org.nix-community.home.telegram-mcp"''
      else
        "exec ${pkgs.systemd}/bin/systemctl --user restart telegram-mcp.service"
    }
  '';
in
{
  home.packages = [
    client
    login
  ];
  systemd.user.services.telegram-mcp = lib.mkIf pkgs.stdenv.isLinux {
    Unit.Description = "Read-only Telegram MCP server";
    Install.WantedBy = [ "default.target" ];
    Service = {
      ExecStart = serve;
      Restart = "on-failure";
      RestartSec = 10;
    };
  };
  launchd.agents.telegram-mcp = lib.mkIf pkgs.stdenv.isDarwin {
    enable = true;
    config = {
      ProgramArguments = [ "${serve}" ];
      RunAtLoad = true;
      KeepAlive.SuccessfulExit = false;
      ThrottleInterval = 10;
      StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/telegram-mcp.log";
    };
  };
}
