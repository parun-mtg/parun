# Performance work

Profiling and timing the engine. `CLAUDE.md` applies throughout. Rules only:
the incidents behind them are in git history.

- Find performance work with `--profiling-detail=late` (`-fprof-late`), in its
  own `--builddir`, and a GHC with profiling libraries, which the flake's lack:
  nixpkgs' `haskell.compiler.native-bignum.ghc9141`, passed by `-w`.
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
  run --enable-optimization --builddir=DIR parun -- test --timeout=60s -p
  PATTERN`, DIR outside the checkout.
