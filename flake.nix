{
  # ghc-int-native-nix's CI pushes its compilers here. A hit needs the exact
  # store paths it built, so that input is taken as pinned, with no `follows`.
  nixConfig = {
    extra-substituters = [ "https://tfausak.cachix.org" ];
    extra-trusted-public-keys = [
      "tfausak.cachix.org-1:De2UA/+hOi8kIAUC/6Byb33XQj5lTVY2JzERcNf+k/I="
    ];
  };

  inputs = {
    ghc-int-native-nix.url = "github:tfausak/ghc-int-native-nix";
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  };

  outputs =
    {
      ghc-int-native-nix,
      nixpkgs,
      ...
    }:
    let
      # The systems ghc-int-native-nix builds an integer-native compiler for.
      forAllSystems = nixpkgs.lib.genAttrs [
        "aarch64-darwin"
        "x86_64-linux"
      ];

      inherit (nixpkgs.lib) fileset;

      source = fileset.toSource {
        root = ./.;
        fileset = fileset.unions [
          ./cabal.project
          ./CHANGELOG.md
          ./data
          ./LICENSE.txt
          ./parun.cabal
          ./README.md
          ./source
        ];
      };
    in
    {
      checks = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          ast-grep =
            let
              tree = fileset.toSource {
                root = ./.;
                fileset = fileset.unions [
                  ./rules
                  ./sgconfig.yml
                  ./source
                ];
              };
            in
            pkgs.runCommand "parun-ast-grep-check" { nativeBuildInputs = [ pkgs.ast-grep ]; } ''
              cd ${tree}
              ast-grep scan source
              touch "$out"
            '';

          cabal = pkgs.runCommand "parun-cabal-check" { nativeBuildInputs = [ pkgs.cabal-install ]; } ''
            cd ${source}
            cabal check --ignore=option-optimize
            touch "$out"
          '';

          gild = pkgs.runCommand "parun-gild-check" { nativeBuildInputs = [ pkgs.cabal-gild ]; } ''
            cd ${source}
            cabal-gild --mode check parun.cabal
            touch "$out"
          '';

          hlint = pkgs.runCommand "parun-hlint-check" { nativeBuildInputs = [ pkgs.hlint ]; } ''
            cd ${source}
            hlint --hint=${./.hlint.yaml} --threads="$NIX_BUILD_CORES" source
            touch "$out"
          '';

          nixfmt = pkgs.runCommand "parun-nixfmt-check" { nativeBuildInputs = [ pkgs.nixfmt ]; } ''
            nixfmt --check ${./flake.nix}
            touch "$out"
          '';

          ormolu = pkgs.runCommand "parun-ormolu-check" { nativeBuildInputs = [ pkgs.ormolu ]; } ''
            cd ${source}
            find source -name '*.hs' -print0 | xargs -0 ormolu --mode check
            touch "$out"
          '';
        }
      );

      devShells = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          native = ghc-int-native-nix.packages.${system};

          # The integer-native GHC the downloadable build uses, so local
          # builds match Nightly and Release (build.yml). On Linux, the musl
          # GHC that links fully statically (`--enable-executable-static`);
          # its sem_open names differ from the glibc cabal's, so
          # `--semaphore` cannot work here. On macOS, the same bindist
          # build.yml installs, though executables built here load libffi
          # and libiconv from the Nix store. nixpkgs' HLS matches neither.
          ci = pkgs.mkShell {
            nativeBuildInputs = [
              pkgs.cabal-install
              (native.ghc-musl-native-9_14 or native.ghc-darwin-native-9_14)
            ];
          };

          # The wasm GHC, set to end a function by calling the next rather than
          # returning it to a loop in the runtime, which was 40% of the web
          # client's time. GHC takes the flag from its settings alone, not from
          # -optc. Its own libraries, built without it, still return (#16314).
          tailCallingGhc = pkgs.runCommand "wasm32-wasi-ghc-tail-call" { } ''
            ghc=$(dirname "$(dirname "$(readlink -f ${native.all_native_9_14}/bin/wasm32-wasi-ghc)")")
            mkdir -p "$out/bin" "$out/lib"
            ln -s "$ghc"/lib/* "$out/lib/"
            rm "$out/lib/settings"
            sed '/"C compiler flags"/s/", "/", "-mtail-call /' "$ghc/lib/settings" > "$out/lib/settings"
            grep -q -e -mtail-call "$out/lib/settings"
            ln -s "$ghc"/bin/wasm32-wasi-* "$out/bin/"
            rm "$out/bin/wasm32-wasi-ghc"
            printf '#!%s\nexec %s -B%s "$@"\n' ${pkgs.runtimeShell} "$ghc/bin/wasm32-wasi-ghc" "$out/lib" > "$out/bin/wasm32-wasi-ghc"
            chmod +x "$out/bin/wasm32-wasi-ghc"
          '';

          # The GHC wasm backend, for the web client (#8007), with the native
          # big-integer backend, which keeps GMP (LGPL) out of parun.wasm. The
          # bundle carries cabal, wasi-sdk, binaryen and node too.
          wasm = pkgs.mkShell {
            # The WASI imports a page gives the module; script/build-web.sh
            # copies it into the site.
            BROWSER_WASI_SHIM = pkgs.fetchzip {
              url = "https://registry.npmjs.org/@bjorn3/browser_wasi_shim/-/browser_wasi_shim-0.4.2.tgz";
              hash = "sha256-lfKZk1ZFchBCqon+Pr+PoT1Kb6Hq8O+0NKsalWEfCnI=";
            };
            # What the stage (source/web/stage.html) draws with, copied
            # likewise.
            THREE_JS = pkgs.fetchzip {
              url = "https://registry.npmjs.org/three/-/three-0.188.0.tgz";
              hash = "sha256-nmdQn2XXbx8PEFrIsIIivZrUuhRgfC/2mPSQTGRknPQ=";
            };

            # The bundle's own wasm GHC comes second on the PATH.
            nativeBuildInputs = [
              tailCallingGhc
              native.all_native_9_14
            ];
          };
        in
        {
          inherit ci wasm;

          default = pkgs.mkShell {
            inputsFrom = [
              ci
              wasm
            ];

            nativeBuildInputs = [
              # Ahead of the wasm bundle's clang, which cannot target the host:
              # cabal hands GHC the first clang on the PATH.
              pkgs.stdenv.cc
              pkgs.cabal-gild
              pkgs.ast-grep
              pkgs.bash
              pkgs.gh
              pkgs.git
              pkgs.haskellPackages.hasktags
              pkgs.hlint
              pkgs.hooky
              pkgs.jq
              pkgs.nixfmt
              pkgs.ormolu
              pkgs.ripgrep
            ];

            shellHook = ''
              if test -d .git && ! test -f .git/hooks/pre-commit
              then hooky install
              fi
            '';
          };
        }
      );
    };
}
