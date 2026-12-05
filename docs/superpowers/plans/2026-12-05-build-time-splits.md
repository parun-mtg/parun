# Build-time splits

What bounds the build's clean and incremental times, and which splits shorten
them, ranked by measured gain (#11009). Nothing here moves code; each accepted
split is its own issue.

## How it was measured

On `a8561ef7d` (`origin/main`, 2026-12-05), four cores, GHC 9.10.3,
cabal-install 3.16.1.0, optimized like CI (`--enable-optimization`, a
`--semaphore` jobserver, `+RTS -A64m`), each build in its own `--builddir`:

- `script/build-timings.sh JOBS BUILDDIR [--timings]`: a clean build's wall
  time; `--timings` leaves each module's `-ddump-timings`.
- `script/build-graph.py BUILDDIR`: per-module and per-component time, the
  critical path, a list-scheduled makespan by core count, single-edge cuts, and
  the 20 most-edited engine modules' importers. The model treats a component
  as a barrier, as cabal schedules them (the `-j4` log confirms it: `registry`
  configures only after `Parun.Engine.Driver`, `test` only after `web`'s last
  module; `--semaphore` shares cores among components ready together, and
  does not lift the barrier, related to #10694), and leaves out linking,
  archiving and registration.
- `script/build-fanout.sh JOBS BUILDDIR FILE...`: appends an exported binding
  to each file in turn and times the rebuild.

The single-library numbers come from a throwaway package (every library but
`browser` in one, test modules kept at `-O0` by pragma) built the same way.

## What bounds the build

Clean wall time: 1291s at `-j1`, 568s at `-j4`, 552s at `-j8` (on the same
four cores). The graph, not the machine, is the limit: the simulation below
gives eight real cores 8% over four.

Serial compile time is 968s, but the critical path is 362s (114 modules), and
the simulated compile-only makespan is 968s, 514s, 400s, 369s and 362s at 1, 2,
4, 8 and 64 cores. The other 170s of the `-j4` wall time is per-component
overhead: configuring, archiving, registering and re-checking 29 components. A
no-op `cabal build all` alone takes 17.4s.

The critical path by component:

| Component | Serial | Modules | Span on the path |
| --- | ---: | ---: | ---: |
| types | 110s | 1188 | 17s |
| engine | 350s | 197 | 198s |
| registry, interpreter, scenario | 33s | 15 | 30s |
| play | 29s | 29 | 16s |
| web | 90s | 63 | 47s |
| test | 204s | 178 | 51s |
| executable | 3s | 1 | 3s |

`codec` (2017 modules, 92s) and `oracle` run beside the engine and never reach
the path. The engine is a tower: 36 of its modules sit on one chain, so its
350s of work runs at an average parallelism of 1.8.

The single slowest module is `Parun.Test`, 33-35s at `-O0`: one `do` block of
1250 spec calls, 963 of them codec specs, typechecked in a polymorphic monad
(64 GB allocated by the typechecker). Without the codec calls it compiles in 1.4s.

## Incremental builds

An interface-changing edit recompiles the module and exactly its direct
importers, in all 20 of the most-edited engine modules; the cascade stops
there. Each such edit also re-checks all 11 components downstream of the
engine, so even the smallest costs 82s:

| Module (3-month edits) | Recompiled | Wall |
| --- | ---: | ---: |
| Children (501) | 22 | 179s |
| Interchangeable.Mentions (377) | 6 | 86s |
| Resolve.Slots (294) | 26 | 183s |
| Projection (290) | 207 | 299s |
| Resolve.Common (262) | 25 | 136s |
| Cost (255) | 46 | 173s |
| Filter (232) | 81 | 240s |
| Event.Match (223) | 5 | 82s |
| Keyword (216) | 55 | 238s |
| Projection.Rewrite (216) | 24 | 124s |
| Count (202) | 25 | 163s |
| Game (201) | 271 | 330s |
| Resolve.Effect (191) | 32 | 119s |
| Cast (188) | 41 | 136s |
| PlayerEffect (175) | 59 | 204s |
| Event.Trigger (163) | 24 | 160s |
| Replacement (151) | 38 | 179s |
| Event.Binding (144) | 13 | 99s |
| Engine (144) | 136 | 168s |
| Projection.View (133) | 135 | 281s |
| `Parun.Types.Effect` | 115 | 209s |
| `Parun.CardSpec` | 7 | 84s |

A body-only edit at `-O1` changes the interface too (`cabal.project`'s note
measured 653s for one in `Parun.Engine.Event`). CI restores `dist-newstyle`
from the last `main` build, so CI pays these, not the clean build.

## Candidates, ranked

1. **One library** (#11115). Every sublibrary but the Wasm-only `browser`
   merged into one. Measured at `-j4`: clean 568s to 432s (-24%), no-op
   17.4s to 0.6s, and each edit 30-60s faster (Event.Match 82s to 28s,
   Children 179s to 123s, Game 330s to 270s, `Parun.Types.Effect` 209s to
   155s, `Parun.CardSpec` 84s to 54s). The model agrees on the compile part:
   without barriers the 4-core makespan is 335s, not 400s. The components'
   guarantees move to tools: HLint's `modules` restrictions keep the layering
   (the engine never imports the client, no two layers import each other);
   test modules carry `{-# OPTIONS_GHC -O0 #-}`; each module carries its own
   `Safe` or `Trustworthy` pragma, which `-Wmissing-safe-haskell-mode` (in
   `-Weverything`, fatal under `pedantic`) enforces. A library-wide
   `default-extensions: Safe` cannot stay: GHC rejects a `Trustworthy`
   pragma under `-XSafe`. Rejected: keeping `trustworthy` a library of its
   own, which also works but splits the rule. No import cycle blocks it; the
   rules core and the DSL stay in their own module trees, and the HLint rules
   state the boundary. Splitting `test` into sublibraries by area was the
   smaller alternative: modelled at -34s at 4 cores, a subset of this.

2. **Codec specs out of `Parun.Test`** (#11116). The 963 codec spec calls in a
   module of their own, which imports nothing past `codec` and so compiles
   beside the engine. `Parun.Test` measured 33.4s to 1.4s; modelled at -32s
   on the critical path (400s to 366s at 4 cores today, 335s to 304s after
   the merge). Independent of 1.

3. **Cut `Parun.Engine.Modal`'s import of `Parun.Engine.Filter`** (#11117).
   Modal uses only `renameBound`, whose closure (`overBoundSlots`,
   `overBoundSlotsWith`, 17 lines) needs only `Children` and `Binding`.
   Moving it to a module below Filter takes Filter (6.9s) off the chain:
   modelled at -6.8s. The cheapest cut in the tower.

## Not filed

- **The other critical-path edges.** A single cut saves at most 12s
  (`Mana` to `Event.Core`), and every edge but Modal's is thick: the crossing
  names' closure is 65-100% of the imported module (Event.Core, Target,
  Replacement, Projection), so the cut is a rewrite, not a move.
  `Children` to `Binding` (one constant, `manaSource`) is thin but worth 2s.
- **The tower's big modules.** Cost (16.1s), Projection (13.8s),
  Resolve.Common (12.9s), Mana (12.6s), Game (11.9s), Event.Core (11.5s) and
  Children (11.4s) each bound the path by their own time, so no split of one
  saves more than that, and none has a thin seam.
- **Fan-out splits.** Most importers use a handful of names, but different
  ones: a core of the 25 most-used names would serve 100 of Game's 270
  importers and 86 of Projection's 206, sparing 69-72s of serial work (mostly
  `-O0` test modules) per edit outside it. A core of 10 Engine entry points
  (`runGame`, `priorityLoop`, ...) serves 88 of its 135 importers, sparing
  76s. Each saves about 20s at 4 cores, and the merge's 30-60s comes first.
- **More cores.** Modelled at 8% for eight cores over four (400s to 369s).
- **#11010** (Event.hs) has landed; Event.Core is now 6340 lines, 11.5s, 93
  importers, and Event.Match, Event.Trigger and Event.Binding recompile 5, 24
  and 13 modules.
