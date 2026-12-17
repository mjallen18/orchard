# orchard-pinentry: the pinentry gpg-agent and yubikey-agent run for PINs
# and passphrases (helpers/pinentry). It shows them in the Orchard shell and
# execs `fallback` when no shell is listening. `bin/pinentry` is for
# yubikey-agent, which looks the program up by that name on its PATH.
{
  pkgs,
  fallback ? pkgs.pinentry-gnome3,
}:
let
  script =
    pkgs.writers.writePython3Bin "orchard-pinentry"
      {
        flakeIgnore = [
          "E501"
          # Off by default in flake8; it contradicts W504.
          "W503"
        ];
      }
      (
        builtins.replaceStrings [ "@fallback@" ] [ (pkgs.lib.getExe fallback) ] (
          builtins.readFile ../helpers/pinentry/orchard-pinentry.py
        )
      );
in
pkgs.runCommand "orchard-pinentry"
  {
    meta.mainProgram = "orchard-pinentry";
    passthru = { inherit fallback; };
  }
  ''
    mkdir -p $out/bin
    ln -s ${script}/bin/orchard-pinentry $out/bin/orchard-pinentry
    ln -s orchard-pinentry $out/bin/pinentry
  ''
