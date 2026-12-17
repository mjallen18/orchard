{
  description = "Orchard: a macOS-inspired desktop shell (Hyprland + Quickshell)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      ...
    }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f system nixpkgs.legacyPackages.${system});
    in
    {
      nixosModules.default = import ./modules/nixos.nix;
      homeManagerModules.default = import ./modules/home.nix;

      # nixfmt >= 1.0 reads stdin when given no files, so a bare `nix fmt`
      # would fail; this wrapper formats every .nix file in the tree.
      formatter = forAllSystems (
        _: pkgs:
        pkgs.writeShellScriptBin "fmt" ''
          ${pkgs.findutils}/bin/find . -name '*.nix' -not -path './.git/*' -print0 \
            | ${pkgs.findutils}/bin/xargs -0 ${pkgs.lib.getExe pkgs.nixfmt} "$@"
        ''
      );
      # Helpers: the BlueZ pairing agent the shell starts (System Settings >
      # Bluetooth) and the pinentry behind the PIN dialog.
      packages = forAllSystems (
        _: pkgs: {
          orchard-bt-agent = (import ./lib { inherit (pkgs) lib; }).btAgent { inherit pkgs; };
          # The pinentry gpg-agent / yubikey-agent run (YubiKey PIN dialog).
          orchard-pinentry = (import ./lib { inherit (pkgs) lib; }).pinentry { inherit pkgs; };
        }
      );
      checks = forAllSystems (
        _: pkgs:
        import ./tests/checks.nix { inherit pkgs; }
        // import ./tests/eval.nix { inherit pkgs self; }
        # Only built and run on x86_64 so far.
        // nixpkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isx86_64 {
          vm-session = import ./tests/vm.nix { inherit pkgs self; };
        }
      );
    };
}
