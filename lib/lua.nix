{ lib }:
rec {
  # Lua double-quoted string escapes; also valid in JS/QML string literals.
  escapeString = s: ''"${builtins.replaceStrings [ "\\" "\"" "\n" ] [ "\\\\" "\\\"" "\\n" ] s}"'';

  luaKeywords = [
    "and"
    "break"
    "do"
    "else"
    "elseif"
    "end"
    "false"
    "for"
    "function"
    "goto"
    "if"
    "in"
    "local"
    "nil"
    "not"
    "or"
    "repeat"
    "return"
    "then"
    "true"
    "until"
    "while"
  ];

  key =
    k:
    if builtins.match "[A-Za-z_][A-Za-z0-9_]*" k != null && !(lib.elem k luaKeywords) then
      k
    else
      "[${escapeString k}]";

  # Nix value -> Lua expression. Attrset keys come out sorted (Nix order).
  toLua =
    v:
    if v == null then
      "nil"
    else if lib.isBool v then
      lib.boolToString v
    else if lib.isInt v then
      toString v
    else if lib.isFloat v then
      builtins.toJSON v
    else if lib.isString v then
      escapeString v
    else if lib.isList v then
      if v == [ ] then "{}" else "{ ${lib.concatMapStringsSep ", " toLua v} }"
    else if lib.isAttrs v then
      if v == { } then
        "{}"
      else
        "{ ${lib.concatStringsSep ", " (lib.mapAttrsToList (k: x: "${key k} = ${toLua x}") v)} }"
    else
      throw "toLua: unsupported value of type ${builtins.typeOf v}";
}
