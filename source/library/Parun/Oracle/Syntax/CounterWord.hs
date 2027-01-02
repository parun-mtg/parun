{-# LANGUAGE Safe #-}

-- | The kinds of counter by name (CR 122.1), and how many of them are asked for.
module Parun.Oracle.Syntax.CounterWord where

import qualified Control.Monad as Monad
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
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Operand as Operand

-- | The counters read so far, with every keyword counter (CR 122.1b).
counterKinds :: [CounterKind.CounterKind Keyword.Keyword]
counterKinds = CounterKind.printed Keyword.counters

-- | The word a kind of counter goes by.
counterWord :: CounterKind.CounterKind Keyword.Keyword -> Text.Text
counterWord = Text.toLower . Text.concat . take 1 . Cost.counterWord (Oracle.Keyword.printed Text.empty)

counterKind :: Grammar.Grammar s (CounterKind.CounterKind Keyword.Keyword)
counterKind = Grammar.spelled (fmap (\k -> (counterWord k, k)) counterKinds)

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
