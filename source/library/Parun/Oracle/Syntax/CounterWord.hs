{-# LANGUAGE Safe #-}

-- | The kinds of counter by name (CR 122.1), and how many of them are asked for.
module Parun.Oracle.Syntax.CounterWord where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Text as Text
import qualified Parun.Oracle.Cost as Cost
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Keyword as Oracle.Keyword
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterName as CounterName
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Operand as Operand

-- | The counters read so far, with every keyword counter (CR 122.1b).
counterKinds :: [CounterKind.CounterKind Keyword.Keyword]
counterKinds =
  [ CounterKind.PlusOnePlusOne,
    CounterKind.MinusOneMinusOne,
    CounterKind.Time,
    CounterKind.Fade,
    CounterKind.Stun,
    CounterKind.Shield,
    CounterKind.Lore,
    CounterKind.Loyalty,
    CounterKind.Finality,
    CounterKind.Age,
    CounterKind.Level,
    CounterKind.Hone,
    CounterKind.Defense
  ]
    <> fmap (CounterKind.Named . CounterName.UnsafeMkCounterName) counterNames
    <> fmap CounterKind.Keyword [Keyword.Flying, Keyword.FirstStrike, Keyword.DoubleStrike, Keyword.Deathtouch, Keyword.Decayed, Keyword.Exalted, Keyword.Haste, Keyword.Hexproof Nothing, Keyword.Indestructible, Keyword.Lifelink, Keyword.Menace, Keyword.Reach, Keyword.Shadow, Keyword.Trample, Keyword.Vigilance]
    <> resizing

-- | The names cards print for counters no rule reads (CR 122.1).
counterNames :: [Text.Text]
counterNames =
  Text.pack "acquired taste"
    : Text.words
      ( Text.pack
          "acorn aegis aim arrow arrowhead art awakening bait bargle blaze blessing blight blood bloodline bloodstain \
          \book bore bounty brain brick bribery burden cage carrion cell charge chip chorus coin collection component \
          \conqueror contested contract corpse corruption credit croak crystal cube currency curse day death deceit delay \
          \depletion descent despair devotion discovery divinity doom dread dream duty echo egg elixir ember enlightened \
          \eon eruption everything exposure eyeball eyestalk fate feather feeding fellowship fetch filibuster film fire \
          \flame flood foreshadow fungus funk fury fuse gem ghostform glass globe glyph gold gravy growth hack harmony \
          \hatching hatchling healing hit hole hoofprint hope hour hourglass hunger husk ice impostor incarnation \
          \incubation infection influence ingenuity ingredient intel intervention invasion invitation isolation javelin \
          \judgment ki kick knickknack knowledge landmark loot luck magnet mana manabond manifestation mannequin matrix \
          \memory midway milk mine mining mire music muster necrodermis nest net night odor oil omen ore page pain \
          \palliation paralyzation pause peace petal petrification phylactery phyresis pin plague plan plot point polyp \
          \possession pressure prey primeval promotion pupa quest rally rebuilding recording refine rejection release \
          \reprieve resonance rev revival ribbon ritual rope rust saurian scream scroll shell shoe shred shy silver sin \
          \skewer sleep sleight slime slumber soot soul spite spooky spore stall stash storage story strife stroopwafel \
          \study style supply suspect takeover task theft third-degree-burn tide tower traffic training transformation \
          \trap treasure unity unlock valor velocity verse vitality void vortex vow voyage wage winch wind wish wreck"
      )

-- | The word a kind of counter goes by.
counterWord :: CounterKind.CounterKind Keyword.Keyword -> Text.Text
counterWord = Text.toLower . Text.concat . take 1 . Cost.counterWord (Oracle.Keyword.printed Text.empty)

counterKind :: Grammar.Grammar s (CounterKind.CounterKind Keyword.Keyword)
counterKind = Grammar.spelled (fmap (\k -> (counterWord k, k)) counterKinds)

-- | The +X/+Y counters (CR 122.1a) but the two with names of their own.
resizing :: [CounterKind.CounterKind Keyword.Keyword]
resizing = do
  sign <- [1, -1]
  p <- [0 .. 2]
  t <- [0 .. 2]
  Monad.guard (Foldable.notElem (p, t) [(0, 0), (1, 1)])
  pure (CounterKind.powerToughness (sign * p) (sign * t))

-- | "Seven or more", "two or fewer", "no".
quantifier :: Grammar.Grammar s (Comparison.Comparison, Integer)
quantifier =
  let bounded comparison words_ = Grammar.partial (\n -> Just (comparison, n)) (\(c, n) -> Monad.guard (c == comparison) *> Just n) (Grammar.after Number.several words_)
   in Grammar.choice
        [ bounded Comparison.AtLeast " or more",
          Grammar.partial (\n -> Just (Comparison.AtMost, n)) (\(c, n) -> Monad.guard (c == Comparison.AtMost) *> Just n) (Grammar.spelled (fmap (\n -> (Prose.cardinal n <> Text.pack " or fewer", n)) [1 .. 20])),
          Grammar.exactly "no" (Comparison.Exactly, 0),
          Grammar.partial (\n -> Just (Comparison.LessThan, n)) (\(c, n) -> Monad.guard (c == Comparison.LessThan) *> Just n) (Grammar.before "fewer than " Number.several),
          Grammar.partial (\n -> Just (Comparison.AtLeast, n)) (\(c, n) -> Monad.guard (c == Comparison.AtLeast) *> Just n) (Grammar.before "at least " Number.several),
          -- "Exactly one" is said of a noun in the singular.
          Grammar.partial (\n -> Just (Comparison.Exactly, n)) (\(c, n) -> Monad.guard (c == Comparison.Exactly && n > 1) *> Just n) (Grammar.before "exactly " Number.several)
        ]

-- | "A stun counter on it", "oil counters on them", "three or more level counters
-- on it", said of what a description is of.
borne :: Oracle.Filter.Number -> Grammar.Grammar Scope.Scope (Filter.Filter Keyword.Keyword)
borne number =
  let on = case number of
        Oracle.Filter.Singular -> " on it"
        Oracle.Filter.Plural -> " on them"
      least n = Filter.HasCounters Comparison.AtLeast (Operand.Literal n)
      single kind = Grammar.exactly (Text.unpack (Prose.article (counterWord kind) <> Text.pack " " <> counterWord kind) <> " counter") kind
      some_ = case number of
        -- "Each permanent you control with oil counters on it".
        Oracle.Filter.Singular -> Grammar.choice [Grammar.after (Grammar.choice (fmap single counterKinds)) on, Grammar.after counterKind (" counters" <> on)]
        Oracle.Filter.Plural -> Grammar.after counterKind (" counters" <> on)
   in Grammar.choice
        [ Grammar.embed (least 1) (\f -> case f of Filter.HasCounters Comparison.AtLeast (Operand.Literal 1) kind -> Just kind; _ -> Nothing) some_,
          Grammar.partial
            (\((comparison, n), kind) -> Monad.guard (n > 1) *> Just (Filter.HasCounters comparison (Operand.Literal n) kind))
            (\f -> case f of Filter.HasCounters comparison (Operand.Literal n) kind | n > 1 -> Just ((comparison, n), kind); _ -> Nothing)
            (Grammar.both (Grammar.after quantifier " ") (Grammar.after counterKind (" counters" <> on)))
        ]
