{ lib }:
let
  render = import ./render.nix { inherit lib; };
in
# The QML tree Quickshell runs: the shell sources with Settings.qml rendered
# from `settings`, `icons/` replaced by a resolveIcons output, and the QML
# unit tests left out.
{
  pkgs,
  settings,
  icons,
}:
pkgs.runCommand "orchard-qml" { } ''
  cp -r ${../shell/qml} $out
  chmod -R u+w $out
  rm -rf $out/tests $out/icons
  cp ${pkgs.writeText "Settings.qml" (render.renderSettingsQml settings)} $out/Settings.qml
  ln -s ${icons} $out/icons
''
