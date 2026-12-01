{
  config,
  lib,
  pkgs,
  ...
}:
let
  dictionary = "${pkgs.skkDictionaries.l.override { useUtf8 = true; }}/share/skk/SKK-JISYO.L.utf8";
  aquaDictionary = pkgs.runCommand "aquaskk-jisyo-l.utf8" { nativeBuildInputs = [ pkgs.nushell ]; } ''
    nu --no-config-file -c '
      let entries = (
        open --raw "${dictionary}"
        | lines
        | skip until {|line| $line == ";; okuri-ari entries." }
      )
      if ($entries | is-empty) {
        error make { msg: "Missing SKK dictionary section" }
      }
      $"($entries | str join (char nl))(char nl)" | save --raw $env.out
    '
  '';
  aquaActJRule =
    pkgs.runCommand "act-j.rule"
      {
        nativeBuildInputs = [
          pkgs.libiconv
          pkgs.nushell
        ];
        passAsFile = [ "rules" ];
        rules = ''
          ja,じゃ,ジャ,ｼﾞｬ
          ji,じぃ,ジィ,ｼﾞｨ
          ju,じゅ,ジュ,ｼﾞｭ
          je,じぇ,ジェ,ｼﾞｪ
          jo,じょ,ジョ,ｼﾞｮ
        '';
      }
      ''
        nu --no-config-file -c '^iconv -f UTF-8 -t EUC-JP $env.rulesPath out> $env.out'
      '';
  supportDirectory = "Library/Application Support/AquaSKK";
in
{
  home.file = {
    ".local/share/skk/SKK-JISYO.L.utf8".source = dictionary;
    ".local/share/skk/kana-rule-act.conf".source = pkgs.fetchurl {
      url = "https://raw.githubusercontent.com/mtgto/macSKK/2.23.0/macSKK/kana-rule-act.conf";
      hash = "sha256-tKM5F3unnOwRr6I8hfKnNik6WM1ceQYDJwooB5OG3J8=";
    };
    "${supportDirectory}/act-keys.conf".source = ./act-keys.conf;
    "${supportDirectory}/act-j.rule".source = aquaActJRule;
    "${supportDirectory}/DictionarySet.plist".text = lib.generators.toPlist { escape = true; } [
      {
        active = true;
        location = "${aquaDictionary}";
        type = 5;
      }
    ];
  };
  targets.darwin.defaults."jp.sourceforge.inputmethod.aquaskk" = {
    sub_rules = [
      "/Library/Input Methods/AquaSKK.app/Contents/Resources/act.rule"
      "${config.home.homeDirectory}/${supportDirectory}/act-j.rule"
    ];
    sub_keymaps = [ "${config.home.homeDirectory}/${supportDirectory}/act-keys.conf" ];
  };
}
