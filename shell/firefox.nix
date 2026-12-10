# WhiteSur Firefox theme laid out as the repo's install.sh does for its
# default variant (WhiteSur, not Monterey, not adaptive): the result is a
# profile `chrome/` directory.
{ pkgs }:
let
  src = pkgs.fetchFromGitHub {
    owner = "vinceliuice";
    repo = "WhiteSur-firefox-theme";
    rev = "ecc6465e2d30278a0f76604e622e3df8ac08ae1c";
    hash = "sha256-+zxD8eqnjykYQOZV739EqL5tvW6W/ZjswCjvqkTjO6Q=";
  };
in
pkgs.runCommand "whitesur-firefox-chrome" { } ''
  s=${src}/src
  mkdir -p $out/WhiteSur/parts
  cp -r $s/WhiteSur/. $out/WhiteSur/
  cp $s/customChrome.css $out/
  cp -r $s/common/icons $s/common/titlebuttons $s/common/pages $out/WhiteSur/
  cp $s/common/*.css $out/WhiteSur/
  cp $s/common/parts/*.css $out/WhiteSur/parts/
  cp $s/userChrome-WhiteSur.css $out/userChrome.css
  cp $s/userContent-WhiteSur.css $out/userContent.css
''
