"""Splice a snippet into Toshy's `user_apps` slice between nix-managed markers."""
import pathlib
import sys

cfg, snippet = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
BEGIN = "# >>> nix-managed: orchard hyprland chords >>>\n"
END = "# <<< nix-managed: orchard hyprland chords <<<\n"
# Markers written before the project was renamed; a config that still has
# that block must have it replaced, not duplicated.
LEGACY_BEGIN = "# >>> nix-managed: macos-shell hyprland chords >>>\n"
LEGACY_END = "# <<< nix-managed: macos-shell hyprland chords <<<\n"
SLICE_END = "###  SLICE_MARK_END: user_apps"

if not cfg.is_file():
    sys.exit(0)
text = cfg.read_text()
block = BEGIN + snippet.read_text().rstrip("\n") + "\n" + END

# Drop a legacy block; remember where it was in case there is no current one.
legacy_at = None
if LEGACY_BEGIN in text and LEGACY_END in text:
    head, rest = text.split(LEGACY_BEGIN, 1)
    _, tail = rest.split(LEGACY_END, 1)
    legacy_at = len(head)
    text_wo_legacy = head + tail
else:
    text_wo_legacy = text

if BEGIN in text_wo_legacy and END in text_wo_legacy:
    head, rest = text_wo_legacy.split(BEGIN, 1)
    _, tail = rest.split(END, 1)
    new = head + block + tail
elif legacy_at is not None:
    new = text_wo_legacy[:legacy_at] + block + text_wo_legacy[legacy_at:]
elif SLICE_END in text:
    i = text.index(SLICE_END)
    new = text[:i] + block + "\n" + text[i:]
else:
    print("toshy splice: user_apps slice marker not found; skipped", file=sys.stderr)
    sys.exit(0)

if new != text:
    cfg.write_text(new)
