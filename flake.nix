{
  inputs = {
    cabal-gild.inputs.nixpkgs.follows = "nixpkgs";
    cabal-gild.url = "github:tfausak/cabal-gild-nix";
    ghc-int-native-nix.inputs.ghc-wasm-meta.follows = "ghc-wasm-meta";
    ghc-int-native-nix.url = "github:tfausak/ghc-int-native-nix";
    ghc-wasm-meta.inputs.nixpkgs.follows = "nixpkgs";
    ghc-wasm-meta.url = "github:haskell-wasm/ghc-wasm-meta";
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  };

  outputs =
    {
      cabal-gild,
      ghc-int-native-nix,
      ghc-wasm-meta,
      nixpkgs,
      ...
    }:
    let
      forAllSystems = nixpkgs.lib.genAttrs [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-darwin"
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
      packages = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          parun = pkgs.lib.pipe (pkgs.haskellPackages.callCabal2nix "parun" source { }) [
            # Nothing in the tree uses Template Haskell, so the dynamic objects
            # GHC builds alongside the static ones are never loaded. cabal.project
            # says the same thing for local builds; this builder runs Setup
            # directly and never reads that file.
            pkgs.haskell.lib.compose.disableSharedExecutables
            pkgs.haskell.lib.compose.disableSharedLibraries
            (pkgs.haskell.lib.compose.enableCabalFlag "pedantic")
            (pkgs.haskell.lib.compose.overrideCabal (old: {
              # Setup test runs only test-suite stanzas, and there are none:
              # run the suite through the binary the build already linked.
              checkPhase = ''
                runHook preCheck
                dist/build/parun/parun test --data "$PWD/data" --timeout 120s
                runHook postCheck
              '';
              # Each shell's tab completion, printed by the binary just built.
              buildTools = (old.buildTools or [ ]) ++ [ pkgs.installShellFiles ];
              postInstall = (old.postInstall or "") + ''
                installShellCompletion --cmd parun \
                  --bash <("$out/bin/parun" completion bash) \
                  --fish <("$out/bin/parun" completion fish) \
                  --zsh <("$out/bin/parun" completion zsh)
              '';
            }))
          ];
        in
        {
          default = parun;
          benchmark = pkgs.runCommand "parun-benchmark-results" { } ''
            mkdir -p "$out"
            ${parun}/bin/parun bench --data ${source}/data --json "$out/bench.json" +RTS -T
          '';
        }
      );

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

          gild =
            pkgs.runCommand "parun-gild-check"
              { nativeBuildInputs = [ cabal-gild.packages.${system}.default ]; }
              ''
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
          # Compilers with the native big-integer backend, where built.
          native = ghc-int-native-nix.packages.${system} or { };
          ci = pkgs.mkShell {
            nativeBuildInputs = [
              pkgs.cabal-install
              pkgs.ghc
            ];
          };

          # The GHC wasm backend, for the web client (#8007). The native
          # big-integer backend keeps GMP (LGPL) out of parun.wasm;
          # ghc-int-native-nix builds it for some systems only, and the rest
          # fall back to ghc-wasm-meta's release flavour, which links GMP.
          wasm =
            let
              meta = ghc-wasm-meta.packages.${system};
              hasNative = native ? wasm32-wasi-ghc-native-9_10;
            in
            pkgs.mkShell {
              # The WASI imports a page gives the module; script/build-web.sh
              # copies it into the site.
              BROWSER_WASI_SHIM = pkgs.fetchzip {
                url = "https://registry.npmjs.org/@bjorn3/browser_wasi_shim/-/browser_wasi_shim-0.4.2.tgz";
                hash = "sha256-lfKZk1ZFchBCqon+Pr+PoT1Kb6Hq8O+0NKsalWEfCnI=";
              };

              nativeBuildInputs = [
                meta.binaryen
                meta.nodejs
                meta.wasi-sdk
                (if hasNative then native.wasm32-wasi-cabal-native-9_10 else meta.wasm32-wasi-cabal-9_10)
                (if hasNative then native.wasm32-wasi-ghc-native-9_10 else meta.wasm32-wasi-ghc-9_10)
                meta.wasmtime
              ];
            };

          # Fully static Linux executables (`--enable-executable-static`), for
          # the downloadable build. The native big-integer backend keeps GMP
          # (LGPL) out of them.
          static = pkgs.mkShell {
            nativeBuildInputs = [
              native.ghc-musl-native-9_10
              pkgs.cabal-install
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
              cabal-gild.packages.${system}.default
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
        // nixpkgs.lib.optionalAttrs (native ? ghc-musl-native-9_10) {
          inherit static;
        }
      );
    };
}
