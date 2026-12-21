{
  description = "A flake to provision my environment";

  inputs = {
    nixpkgs = {
      url = "github:nixos/nixpkgs?ref=nixos-unstable";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-darwin = {
      url = "github:nix-darwin/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    flix.url = "github:Cj-bc/flix.nix";
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    trello-cli-2 = {
      url = "git+https://github.com/tsukimizake/trello-cli-2";
      flake = false;
    };
    google-rust-style-skill = {
      url = "github:0xMassi/google-rust-style-skill";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
      nix-darwin,
      flix,
      rust-overlay,
      trello-cli-2,
      google-rust-style-skill,
    }:
    let
      mkDarwinSystem =
        hostname:
        nix-darwin.lib.darwinSystem {
          system = "aarch64-darwin";

          modules = [
            (
              { config, pkgs, ... }:
              let
                rust = pkgs.rust-bin.fromRustupToolchainFile "${trello-cli-2}/rust-toolchain.toml";
                trello2 =
                  (pkgs.makeRustPlatform {
                    cargo = rust;
                    rustc = rust;
                  }).buildRustPackage
                    {
                      pname = "trello2";
                      version = "0.1.0";
                      src = trello-cli-2;
                      cargoLock.lockFile = "${trello-cli-2}/Cargo.lock";
                    };
                nvimOpenerRust = pkgs.rust-bin.fromRustupToolchainFile ./nvim-opener/rust-toolchain.toml;
                nvimOpener =
                  (pkgs.makeRustPlatform {
                    cargo = nvimOpenerRust;
                    rustc = nvimOpenerRust;
                  }).buildRustPackage
                    {
                      pname = "nvim-opener-mcp";
                      version = "1.0.0";
                      src = ./nvim-opener;
                      cargoLock.lockFile = ./nvim-opener/Cargo.lock;
                    };
              in
              {
                home-manager.extraSpecialArgs = { inherit nvimOpener; };
                nixpkgs.overlays = [ rust-overlay.overlays.default ];
                system = {
                  stateVersion = 5;
                  primaryUser = "tsukimizake";
                };
                users.users.tsukimizake = {
                  name = "tsukimizake";
                  home = "/Users/tsukimizake";
                };

                nix.settings.experimental-features = [
                  "nix-command"
                  "flakes"
                ];
                nix.linux-builder = {
                  enable = true;
                  ephemeral = true;
                  maxJobs = 4;
                  config.virtualisation = {
                    qemu.options = [
                      "-machine"
                      "virt,gic-version=3,accel=hvf:tcg"
                    ];
                    cores = 6;
                    darwin-builder = {
                      diskSize = 40 * 1024;
                      memorySize = 8 * 1024;
                    };
                  };
                };

                environment.systemPath = [
                  "/opt/homebrew/bin"
                  "/opt/homebrew/sbin"
                ];
                environment.systemPackages = [
                  (pkgs.writeTextFile {
                    name = "nu_in_nvim";
                    destination = "/bin/nu_in_nvim";
                    executable = true;
                    text = builtins.readFile ./nu_in_nvim;
                  })
                  (pkgs.writeShellScriptBin "claude-code-acp" ''
                    exec ${pkgs.nodejs}/bin/npx @zed-industries/claude-code-acp "$@"
                  '')
                  pkgs.nixfmt
                  pkgs.nodejs
                  pkgs.qmk
                  pkgs.tmux
                  pkgs.ninja
                  pkgs.cmake
                  pkgs.ripgrep
                  pkgs.fzf
                  pkgs.git
                  pkgs.direnv
                  pkgs.autoconf
                  pkgs.automake
                  pkgs.cmigemo
                  pkgs.gh
                  pkgs.just
                  pkgs.luarocks
                  pkgs.neovim-remote
                  pkgs.goredo
                  pkgs.rlwrap
                  pkgs.terminal-notifier
                  pkgs.tree-sitter
                  pkgs.wasm-tools
                  pkgs.wasmtime
                  pkgs.mise
                  pkgs.emacs
                  pkgs.elan
                  pkgs.ffmpeg
                  pkgs.isabelle
                  pkgs.rocqPackages.rocq-core
                  pkgs.anthy
                  pkgs.croc
                  pkgs.dotnet-sdk_10
                  pkgs.fantomas
                  pkgs.typst
                  trello2
                  nvimOpener
                  pkgs.colima
                  pkgs.docker-client
                  pkgs.docker-credential-helpers
                  flix.packages.aarch64-darwin.flix_0_73_0
                ];
                environment.variables = {
                  # nix の dotnet は nix の ICU と macOS の libicucore のシンボル衝突で SIGABRT するため globalization を無効化
                  DOTNET_SYSTEM_GLOBALIZATION_INVARIANT = "1";
                  # dotnet tool の apphost が runtime を探すのに必要 (PATH は見ない)
                  DOTNET_ROOT = "${pkgs.dotnet-sdk_10}/share/dotnet";
                };
                # バイナリは ~/.local/spacemouse-arbiter で `just build` する
                # (nix でビルドすると再ビルドのたびに Accessibility 許可の手動再登録が必要になるため)
                launchd.user.agents.spacemouse-arbiter = {
                  serviceConfig = {
                    Label = "local.spacemouse-arbiter";
                    ProgramArguments = [ "/Users/tsukimizake/.local/bin/spacemouse-arbiter" ];
                    RunAtLoad = true;
                    KeepAlive = true;
                    StandardOutPath = "/Users/tsukimizake/Library/Logs/spacemouse-arbiter.log";
                    StandardErrorPath = "/Users/tsukimizake/Library/Logs/spacemouse-arbiter.log";
                  };
                };
                launchd.user.agents.colima =
                  let
                    homeDirectory = config.users.users.${config.system.primaryUser}.home;
                    logPath = "${homeDirectory}/Library/Logs/colima.log";
                  in
                  {
                    command = "${pkgs.colima}/bin/colima start --foreground --memory 8";
                    path = [
                      pkgs.docker-client
                      "/usr/bin"
                      "/bin"
                      "/usr/sbin"
                      "/sbin"
                    ];
                    serviceConfig = {
                      Label = "local.colima";
                      RunAtLoad = true;
                      WorkingDirectory = homeDirectory;
                      StandardOutPath = logPath;
                      StandardErrorPath = logPath;
                    };
                  };
                homebrew = {
                  enable = true;
                  user = "tsukimizake";
                  onActivation = {
                    autoUpdate = true;
                    upgrade = true;
                  };
                  taps = [
                    {
                      name = "daipeihust/tap";
                      trusted = true;
                    }
                  ];
                  brews = [
                    "pi-coding-agent"
                    "nushell"
                    "im-select"
                    "unixodbc"
                    {
                      name = "neovim";
                      args = [ "HEAD" ];
                    }
                    "swi-prolog"
                  ];
                  casks = [
                    "ghostty"
                    "amethyst"
                    "discord"
                    "figma"
                    "neovide-app"
                    "prusaslicer"
                    "slack"
                    "steam"
                    "azookey"
                    "aquaskk"
                    "copilot-cli"
                    "forklift"
                    "codex"
                    "antigravity"
                    "chatgpt"
                  ];
                };
              }
            )
            home-manager.darwinModules.home-manager
            (
              { config, ... }:
              {
                home-manager = {
                  users.tsukimizake =
                    {
                      pkgs,
                      config,
                      lib,
                      darwinConfig,
                      nvimOpener,
                      ...
                    }:
                    let
                      workdir = "/Users/tsukimizake/workdir";
                      nvimOpenerMarketplaceDir = ".local/share/codex-marketplaces/local-workdir";
                      nvimOpenerMarketplacePath = "${config.home.homeDirectory}/${nvimOpenerMarketplaceDir}";
                      nvimOpenerUi = pkgs.buildNpmPackage {
                        pname = "nvim-opener-ui";
                        version = "1.0.0";
                        src = ./nvim-opener/ui;
                        npmDepsHash = "sha256-Yp0RchEgTGesUm3YzeFWWUHKfz8NG0p5pl0d2ZqQDyk=";
                        nativeBuildInputs = [ pkgs.elmPackages.elm ];
                        preBuild = pkgs.elmPackages.fetchElmDeps {
                          elmPackages = import ./nvim-opener/ui/elm-srcs.nix;
                          elmVersion = "0.19.2";
                          registryDat = ./nvim-opener/ui/registry.dat;
                        };
                        installPhase = ''
                          runHook preInstall
                          mkdir -p $out
                          cp dist/index.html $out/index.html
                          runHook postInstall
                        '';
                      };
                      nvimOpenerMcpConfig = pkgs.writeText "mcp_config.json" (
                        builtins.toJSON {
                          mcpServers.nvim_opener = {
                            command = "${nvimOpener}/bin/nvim-opener-mcp";
                            args = [
                              "--plugin-root"
                              "\${PLUGIN_ROOT}"
                              "--data-dir"
                              "\${PLUGIN_DATA}"
                            ];
                          };
                        }
                      );
                      nvimOpenerCodexAssets = pkgs.linkFarm "nvim-opener-codex-assets" [
                        {
                          name = "assets/app.html";
                          path = "${nvimOpenerUi}/index.html";
                        }
                      ];
                      nvimOpenerCodexMcpConfig = pkgs.writeText ".mcp.json" (
                        builtins.toJSON {
                          mcpServers.nvim_opener = {
                            command = "${nvimOpener}/bin/nvim-opener-mcp";
                            args = [
                              "--plugin-root"
                              "${nvimOpenerCodexAssets}"
                              "--data-dir"
                              "${config.home.homeDirectory}/.local/share/nvim-opener/codex"
                            ];
                          };
                        }
                      );
                      nvimOpenerGeminiPlugin = pkgs.linkFarm "nvim-opener-gemini-plugin" [
                        {
                          name = "plugin.json";
                          path = ./nvim-opener/plugin.json;
                        }
                        {
                          name = "mcp_config.json";
                          path = nvimOpenerMcpConfig;
                        }
                        {
                          name = "rules/AGENTS.md";
                          path = ./nvim-opener/rules/AGENTS.md;
                        }
                        {
                          name = "assets/app.html";
                          path = "${nvimOpenerUi}/index.html";
                        }
                        {
                          name = "assets/logo.svg";
                          path = ./nvim-opener/assets/logo.svg;
                        }
                      ];
                      nvimOpenerMarketplaceManifest = pkgs.writeText "marketplace.json" (
                        builtins.toJSON {
                          name = "local-workdir";
                          interface.displayName = "Local Workdir Plugins";
                          plugins = [
                            {
                              name = "nvim-opener";
                              version = "1.0.0";
                              description = "Render clickable code links and open files at specific lines in Neovim.";
                              source = {
                                source = "local";
                                path = "./plugins/nvim-opener";
                              };
                              policy = {
                                installation = "AVAILABLE";
                                authentication = "ON_INSTALL";
                              };
                              category = "Developer Tools";
                            }
                          ];
                        }
                      );
                      nvimOpenerMarketplace = pkgs.runCommand "nvim-opener-marketplace" { } ''
                        ${pkgs.nushell}/bin/nu --no-config-file -c '
                          let catalog = ($env.out | path join ".agents/plugins")
                          let plugin = ($env.out | path join "plugins/nvim-opener")
                          mkdir $catalog ($plugin | path join ".codex-plugin") ($plugin | path join "skills/nvim-opener") ($plugin | path join "assets")
                          cp ${nvimOpenerMarketplaceManifest} ($catalog | path join "marketplace.json")
                          cp ${./nvim-opener/.codex-plugin/plugin.json} ($plugin | path join ".codex-plugin/plugin.json")
                          cp ${nvimOpenerCodexMcpConfig} ($plugin | path join ".mcp.json")
                          cp ${./nvim-opener/skills/nvim-opener/SKILL.md} ($plugin | path join "skills/nvim-opener/SKILL.md")
                          cp ${./nvim-opener/assets/logo.svg} ($plugin | path join "assets/logo.svg")
                        '
                      '';
                      piPackages = [
                        "npm:pi-figma-mcp"
                        "npm:pi-review"
                        "npm:pi-web-access"
                        "npm:pi-mcp-adapter"
                        "npm:pi-btw"
                        "git:github.com/AkisySama/pi-quiet-tool-calls"
                      ];
                    in
                    {
                      imports = [ ./skk ];
                      home.stateVersion = "23.11";
                      # force = true はファイル/symlinkしか上書きできないため、
                      # nushellが生成した実ディレクトリはリンク作成前に消す
                      home.activation.removeNushellConfigDir = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
                        nushellDir="$HOME/Library/Application Support/nushell"
                        if [ -e "$nushellDir" ] && [ ! -L "$nushellDir" ]; then
                          run rm -rf "$nushellDir"
                        fi
                      '';
                      home.activation.removeNvimOpenerPluginDir = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
                        pluginDir="$HOME/.gemini/config/plugins/nvim-opener"
                        if [ -e "$pluginDir" ] && [ ! -L "$pluginDir" ]; then
                          run rm -rf "$pluginDir"
                        fi
                      '';
                      home.packages = [
                        pkgs.hackgen-nf-font
                        (pkgs.writeShellScriptBin "vncviewer" "exec ${pkgs.tigervnc}/Applications/TigerVNC.app/Contents/MacOS/vncviewer \"$@\"")
                      ];
                      home.file."Library/Application Support/nushell" = {
                        source = config.lib.file.mkOutOfStoreSymlink "${workdir}/nushell-config";
                        force = true;
                      };
                      home.file."Library/Application Support/com.mitchellh.ghostty/config" = {
                        source = config.lib.file.mkOutOfStoreSymlink "${workdir}/ghostty-config";
                        force = true;
                      };
                      home.file.".codex/AGENTS.md" = {
                        source = config.lib.file.mkOutOfStoreSymlink "${workdir}/codex-config/AGENTS.md";
                        force = true;
                      };
                      home.activation.installAgentPackages = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
                        run ${pkgs.nushell}/bin/nu --no-config-file -c '
                          $env.PATH = ($env.PATH | prepend [
                            "/opt/homebrew/bin"
                            "${darwinConfig.system.path}/bin"
                            "/usr/bin"
                            "/bin"
                          ])
                          /opt/homebrew/bin/codex plugin marketplace add michael-denyer/pstack-claude
                          /opt/homebrew/bin/codex plugin add pstack@pstack-claude
                          let nvim_opener_marketplace_path = ("${nvimOpenerMarketplacePath}" | path expand)
                          let nvim_opener_marketplace_source = (
                            /opt/homebrew/bin/codex plugin marketplace list --json
                            | from json
                            | get marketplaces
                            | where name == "local-workdir"
                            | get marketplaceSource.source
                            | get 0?
                          )
                          if $nvim_opener_marketplace_source != $nvim_opener_marketplace_path {
                            if $nvim_opener_marketplace_source != null {
                              if not ($nvim_opener_marketplace_source =~ "^/nix/store/[0-9a-z]+-nvim-opener-marketplace$") {
                                error make {msg: "local-workdir は別の marketplace に使用されています"}
                              }
                              /opt/homebrew/bin/codex plugin marketplace remove local-workdir
                            }
                            /opt/homebrew/bin/codex plugin marketplace add $nvim_opener_marketplace_path
                          }
                          /opt/homebrew/bin/codex plugin add nvim-opener@local-workdir
                          for source in ${builtins.toJSON piPackages} {
                            /opt/homebrew/bin/pi install $source
                          }
                        '
                      '';
                      home.file.".pi/agent/AGENTS.md" = {
                        source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.codex/AGENTS.md";
                        force = true;
                      };
                      home.file.".gemini/AGENTS.md" = {
                        source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.codex/AGENTS.md";
                        force = true;
                      };
                      home.file.".pi/agent/mcp-adapter.json" = {
                        source = config.lib.file.mkOutOfStoreSymlink "${workdir}/pi-config/mcp-adapter.json";
                        force = true;
                      };
                      home.file.".pi/agent/web-search.json" = {
                        source = config.lib.file.mkOutOfStoreSymlink "${workdir}/pi-config/web-search.json";
                        force = true;
                      };
                      home.file.".agents/skills/nvim-review" = {
                        source = config.lib.file.mkOutOfStoreSymlink "${workdir}/codex-config/skills/nvim-review";
                        force = true;
                      };
                      home.file.${nvimOpenerMarketplaceDir} = {
                        source = nvimOpenerMarketplace;
                        force = true;
                      };
                      home.file.".gemini/config/skills/nvim-review" = {
                        source = config.lib.file.mkOutOfStoreSymlink "${workdir}/codex-config/skills/nvim-review";
                        force = true;
                      };
                      home.file.".gemini/config/plugins/nvim-opener" = {
                        source = nvimOpenerGeminiPlugin;
                      };
                      home.file.".agents/skills/google-rust-style" = {
                        source = "${google-rust-style-skill}/skills/google-rust-style";
                        force = true;
                      };
                      home.file.".gemini/config/skills/google-rust-style" = {
                        source = "${google-rust-style-skill}/skills/google-rust-style";
                        force = true;
                      };
                      home.file.".config/spacemouse-arbiter/apps.txt" = {
                        source = config.lib.file.mkOutOfStoreSymlink "/Users/tsukimizake/.local/spacemouse-arbiter/apps.txt";
                        force = true;
                      };
                      home.file.".config/spacemouse-arbiter/settings.txt" = {
                        source = config.lib.file.mkOutOfStoreSymlink "/Users/tsukimizake/.local/spacemouse-arbiter/settings.txt";
                        force = true;
                      };
                      programs.tmux = {
                        enable = true;
                        extraConfig = builtins.readFile ./tmux.conf;
                      };
                    };
                };
              }
            )
          ];
        };
    in
    {
      darwinConfigurations =
        let
          hostname = builtins.getEnv "HOST";
        in
        {
          ${hostname} = mkDarwinSystem hostname;
        };
    };
}
