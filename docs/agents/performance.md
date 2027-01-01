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

- CI fails a test case that runs past 30 seconds on a pull request, in an
  optimized build, and past 60 in the merge queue and the nightly and release
  builds, so a slow case fails on the PR that adds it. Keep a case under 15,
  a slow runner taking near twice a fast one's time. For a case that walks the
  whole pool, time it as CI does before the push: `cabal run
  --enable-optimization --builddir=DIR parun-test-suite -- --timeout=30s
  -p PATTERN`, DIR outside the checkout.

- GHC keeps only the last `-with-rtsopts`, so one flag carries every option;
  `parun +RTS --info` prints what the binary was linked with, and `+RTS -s`
  says how much of a run is collection.

- The web client's module ignores `-with-rtsopts` (`-no-hs-main`); its RTS
  reads its options from the WASI arguments, `collecting` in
  `source/web/engine.js`. `-S` there logs the live bytes after each collection
  to the console, and `-hT -i0 -A32m -po/data/parun` writes a heap census by
  constructor into the mounted directory, no profiling build needed: diff two
  samples to name what is kept. `script/build-web.sh` outside the wasm shell
  wants `BROWSER_WASI_SHIM` (`flake.nix`).

- Time the web client's loading with the harness in #16783's comments: a
  throttled server, and the page's process slowed. Tap and take times from a
  `MutationObserver` inside the page: Playwright's waits poll up to 500 ms
  apart. Before a warm visit, remove `parun-game` from `localStorage`, or the
  page picks up the last game instead of showing the home screen.

- A field or `IORef` updated at every prompt and read only as a game ends holds
  every state between, unless it is strict down to what it takes from the state
  (`Parun.Extra.Eq.whole`).

- A walk over card data called from the test layer, which is `-O0`, pays for
  every dictionary it is passed. Give it a monomorphic entry point in the
  optimized module (`Children.listFaceChildren`) and check it is faster: GHC
  specialized that one only under a `SPECIALIZE` pragma. Compiling the test
  layer at `-O1` instead cost a rebuild 140 seconds to save a run 21
  (2026-12-23, four cores).

- A pool-wide lint reads `CardSpec.surveyedPool`'s shared walks, never
  `cardAuthoredEffects` or `mintedFaces` of its own over every card.

- A cost-centre profile of the Oracle grammar does not finish: its stacks
  multiply. Sample the unprofiled binary with `perf`, and `+RTS -hT` takes a
  heap census of it by closure type. Compare allocation (`+RTS -s`) first,
  which another process does not disturb.

- A pool-wide case over what a card's Oracle text says reads
  `OracleReadingSpec.surveyed`'s verdicts, never `Oracle.readings` of its own:
  a part's readings are the suite's largest cost. A verdict holds no reading.

- Cases registered one per entry of a list, each looking over the pool, share
  what does not depend on the entry: bind it outside the loop. The phrase book's
  cases each lowering every card's text were 8% of a run.

- A lint takes a survey, or a face it doctored, by `CardSpec.Surveyable`, and
  a walk of a face's encoding goes through `CardSpec.encodingWith` the tags it
  looks for, every one of them: a face writing none is not walked.

- `Grammar.both` skips its first part where the text lacks what the second
  opens with, so an exact `opens` is what makes a grammar fast; where a
  grammar is written by hand, `Grammar.expecting` says what every reading of
  it holds. Neither applies where how far the text was followed is asked.

- A card slow in the Oracle grammar tests is most often slow to word, not to
  read: wordings of one part multiply with those of the next. Put
  `Reference.wanting` around a part with many, so that those the text lacks go
  before they multiply, and look for a text's own wording with
  `Ability.nearest`.
