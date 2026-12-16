# Caramel-2 local text-to-speech (PyTorch Linux port), from
# github:rksm/caramel-2-linux, checked out at ~/projects/ai/caramel-2-linux.
# Provides `caramel`, `caramel-web`, and `caramel-download` on PATH.
# Run `caramel-download` once to populate ~/.local/share/caramel-2/weights (~2.3 GB).
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
{
  options = {
    caramel-2 = {
      enable = lib.mkEnableOption "Caramel-2 local text-to-speech CLI and web UI";
      cuda = lib.mkOption {
        type = lib.types.bool;
        default = config.nvidia.enable;
        description = "Use the NVIDIA CUDA build (torchWithCuda) instead of CPU-only PyTorch.";
      };
    };
  };

  config = lib.mkIf config.caramel-2.enable {
    environment.systemPackages = [
      (
        if config.caramel-2.cuda then
          inputs.caramel-2-linux.packages.${pkgs.stdenv.hostPlatform.system}.caramel-cuda
        else
          inputs.caramel-2-linux.packages.${pkgs.stdenv.hostPlatform.system}.caramel
      )
    ];
  };
}
