# orchard-bt-agent: the BlueZ pairing agent the shell runs as a child
# process (helpers/bt-agent). flake8 runs at build time; string annotations
# ("o", "s") are D-Bus signatures, not Python names, hence F821/F722.
{ pkgs }:
pkgs.writers.writePython3Bin "orchard-bt-agent" {
  libraries = [ pkgs.python3Packages.dbus-fast ];
  flakeIgnore = [
    "E501"
    "F821"
    "F722"
    # Off by default in flake8; it contradicts W504.
    "W503"
  ];
} (builtins.readFile ../helpers/bt-agent/orchard-bt-agent.py)
