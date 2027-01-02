# Style guide

Preferences for writing Haskell here --- style and practice more than layout,
which Ormolu owns. Recommendations, not laws: deviate when you can defend it
in review. Above all, prefer clarity over cleverness.

`hooky fix` runs Ormolu, HLint and ast-grep. `.hlint.yaml` enforces these
guidelines wherever HLint can state one, and is configured not to suggest
against the rest; `rules/` holds those ast-grep enforces, one file per rule. A
deliberate deviation from one is suppressed with ast-grep's
`-- ast-grep-ignore: RULE` comment and defended in review. What follows is what
neither tool can state, or cannot state in full. Code compiles under
`-Weverything -Werror` (`pedantic`), less the `-Wno-*` list in `parun.cabal`'s
`common warnings` stanza.

## Modules and imports

- Import qualified, aliased to the last component: `import qualified
  Data.Text as Text`. Type names too: write `Map.Map`, not an unqualified
  `import Data.Map (Map)`. Where the alias is taken, add `.Type` to the module
  holding the type (`Parun.Types.Card as Card.Type`). Only operators are
  imported unqualified (`import Data.Aeson ((.=))`), and only where no named
  function does the job (`Foldable.asum`, not `<|>`). A constructor operator
  comes in through its type: `import Data.List.NonEmpty (NonEmpty ((:|)))`.
- A wrapper module re-exports qualified names: `module X (Y.z) where`, with
  `import qualified Y`.
- Group all imports together; no blank-line groups.
- Avoid importing parents: `A.B.C` imports nothing from `A.B` or `A`.
- Avoid explicit export lists.
- A module that re-exports others does only that; new declarations go in a
  module the re-exporter pulls in.
- Prefer short identifiers and let the module qualify them: `User.name`, not
  `userName`. Design for qualified imports.

## Language

- Avoid language extensions beyond the allowlist in `.hlint.yaml`; adding one
  means adding it there with the reason. No `LambdaCase` or `TupleSections`.
  An extension HLint rejects is a sign to write the code without it, not a
  prompt to extend the list.
- No `GHC.Generics`, nor `DeriveGeneric`: write the instance or the list of
  values out by hand, with a test that catches one left out.
- Prefer ASCII in source, comments included.

## Names

- Camel case; no underscores between words (`quietSnake`, `LoudSnake`).
- Avoid primes (`users'`). Find a better name; failing that a single `_` or a
  number suffix. Never stack underscores (`users__`) --- number instead.
- Conversions: `unwrap` for a newtype's field; otherwise `Foo.toText` /
  `Text.fromFoo`, not `fooToText`.

## Types

- Use `newtype` liberally; a `type` alias adds no safety.
- Use smart constructors: `newtype Email = UnsafeEmail Text` with `fromText ::
  Text -> Maybe Email`, rather than a record that is correct by construction.
- Expose record constructors and fields; hiding them is boilerplate.
- Avoid mixing ADTs and records: `data T = C1 T1 | C2 T2` with a record per
  arm, never `data T = C1 { f1 :: Int } | C2 { f2 :: Double }`.
- Derive at least `Eq` and `Show` (except for secrets, which get a redacting
  `Show`).
- Avoid boolean blindness: `data State = Active | Inactive`, not `Bool`.
- Avoid big tuples --- past three or four elements, a record.
- Avoid `String`; use `Text`.
- Avoid `Int`; prefer arbitrary precision (`Integer`, `Natural`) unless a wire
  or storage format forces a width. Convert with the named total functions in
  `Parun.Extra.*`, never `fromIntegral`.
- Avoid `List` for anything but a stack or a once-iterated stream: `Seq` when
  order matters, `Set` when it doesn't.

## Expressions

- Prefer `case` to `maybe`/`either`/`bool`-style combinators.
- Avoid using partial functions (`head`, `fromJust`) and writing them
  (non-exhaustive matches, `undefined`, `error`); return `Maybe`/`Either`.
  Tests may use them, where blowing up is the same as failing.
- Prefer `do` notation to `>>=` chains, and monadic `do` (bind each field,
  then `pure Record { title = title, ... }`) to `<$>`/`<*>` for building
  records --- the applicative form silently swaps same-typed fields. Never
  `do` in pure code: use `let ... in`.
- The exception is a codec's `Parun.JsonCodec.Fields`, which has no `Monad`:
  write `Mk <$> required ... <*> ...`, one field per line in declaration
  order, each line naming its key and getter; a value built from several
  fields (`cost :| orCosts`) takes a lambda over them. Give same-typed fields
  different values in its spec, so a swap fails the round trip.
- Bind in reading order, and one `let` block per group rather than a `let`
  per line.
- Avoid unnecessary eta reduction; write the lambda unless the point-free form
  shows the shape better (`Foldable.foldr (+) 0` is fine, `((. f) .
  compare .)` is not).
- Prefer functions to operators, a `Fields` record's `<$>`/`<*>` aside.
- Avoid multi-layered nesting of `case`: pull one value out at a time.
- A `case` names the constructors it answers for and ends in a wildcard for
  the rest (`Parun.Engine.Game.castOf`). An arm answering what the wildcard
  answers stays only to carry a comment. Where a new constructor would owe an
  arm, a comment at the site says so: the build does not. A `case` on a
  `Prompt r` whose answer's type follows `r` cannot take one.
- Avoid duplicate guards: `y | p y -> a | q y -> b`, not two `y | ...` arms.
- `g $ f x` over `g (f x)`.
