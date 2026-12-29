# Performance work

Profiling and timing the engine. `CLAUDE.md` applies throughout. Rules only:
the incidents behind them are in git history.

- Find performance work with `--profiling-detail=late` (`-fprof-late`), in its
  own `--builddir`, and a GHC with profiling libraries, which the flake's lack:
  nixpkgs' `haskell.compiler.native-bignum.ghc9141`, passed by `-w`, or the
  bindist from `downloads.haskell.org`, which also wants a `libgmp.so` on
  `LIBRARY_PATH`. `--disable-library-vanilla` halves that build.
  `toplevel-functions` blocks inlining and inflates small hot
  functions, and even `late` overstates some. Time a fix on an optimized,
  unprofiled build. A fix that is neutral there still ships: clearing a
  hotspot from the profile reveals the next.

- CI's `build` job uploads each run's per-case timings as the
  `test-results-<sha>-<attempt>` artifact, and the nightly and release
  builds' test steps upload `test-results-<OS>-<arch>-<sha>-<attempt>`, one
  per platform: list a run's with `gh api
  repos/parun-mtg/parun/actions/runs/<id>/artifacts`, and `jq '.cases |
  sort_by(-.nanoseconds) | .[:20]' test-results.json` lists the 20 slowest.

- CI fails a test case that runs past 60 seconds, in an optimized build. For a
  case that walks the whole pool, time it as CI does before the push: `cabal
  run --enable-optimization --builddir=DIR parun-test-suite --
  --timeout=60s -p PATTERN`, DIR outside the checkout.

- GHC keeps only the last `-with-rtsopts`, so one flag carries every option;
  `parun +RTS --info` prints what the binary was linked with, and `+RTS -s`
  says how much of a run is collection.

- A walk over card data called from the test layer, which is `-O0`, pays for
  every dictionary it is passed. Give it a monomorphic entry point in the
  optimized module (`Children.listFaceChildren`) and check it is faster: GHC
  specialized that one only under a `SPECIALIZE` pragma. Compiling the test
  layer at `-O1` instead cost a rebuild 140 seconds to save a run 21
  (2026-12-23, four cores).

- A pool-wide lint reads `CardSpec.surveyedPool`'s shared walks, never
  `cardAuthoredEffects` or `mintedFaces` of its own over every card.
