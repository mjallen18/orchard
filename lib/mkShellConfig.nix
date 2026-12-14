{ lib }:
let
  render = import ./render.nix { inherit lib; };
in
# The QML tree Quickshell runs: the shell sources with Machine.qml rendered
# from `machine`, `icons/` replaced by a resolveIcons output, and the QML
# unit tests left out.
{
  pkgs,
  machine,
  icons,
}:
pkgs.runCommand "orchard-qml" { } ''
  cp -r ${../shell/qml} $out
  chmod -R u+w $out
  rm -rf $out/tests $out/icons
  cp ${pkgs.writeText "Machine.qml" (render.renderMachineQml machine)} $out/Machine.qml
  ln -s ${icons} $out/icons
''
