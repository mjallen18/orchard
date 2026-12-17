{ lib }:
{
  lua = import ./lua.nix { inherit lib; };
  render = import ./render.nix { inherit lib; };
  icons = import ./icons.nix { inherit lib; };
  mkShellConfig = import ./mkShellConfig.nix { inherit lib; };
  btAgent = import ./btAgent.nix;
  pinentry = import ./pinentry.nix;
  lockCmd = import ./lockCmd.nix;
  screenshotCmd = import ./screenshotCmd.nix;
  themeCmd = import ./themeCmd.nix;
  serviceCmd = import ./serviceCmd.nix;
}
