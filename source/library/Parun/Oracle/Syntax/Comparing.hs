{-# LANGUAGE Safe #-}

-- Counts set against numbers, as conditions say them: "two or more creatures",
-- "seven or fewer" (CR 107.1).
module Parun.Oracle.Syntax.Comparing where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.CounterWord as CounterWord
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Syntax.Scope
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Scope as Scope

type Grammar = Reference.Grammar

compares :: Quantity.Quantity -> Comparison.Comparison -> Integer -> Condition.Condition
compares q comparison k = Condition.Compares (Compares.MkCompares q comparison (Quantity.Literal k))

-- | So much or more of what a rule counts.
least :: Integer -> Quantity.Quantity -> Condition.Condition
least k q = compares q Comparison.AtLeast k

-- | How far apart the two numbers of a condition are, where it is that one is
-- less than the other: "if you have fewer than seven cards in hand".
difference :: Condition.Condition -> Maybe Quantity.Quantity
difference c =
  let minus a b = Just (Count.sum_ (a, Quantity.Arithmetic (Arithmetic.Negate b)))
   in case c of
        Condition.Compares (Compares.MkCompares q Comparison.AtMost (Quantity.Literal k)) -> minus (Quantity.Literal (k + 1)) q
        Condition.Compares (Compares.MkCompares q Comparison.LessThan k) -> minus k q
        Condition.Compares (Compares.MkCompares q Comparison.GreaterThan k) -> minus q k
        Condition.Compares (Compares.MkCompares q Comparison.AtLeast (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus k (Quantity.Literal 1))))) -> minus q k
        _ -> Nothing

-- | A condition after which "the difference" is that of its numbers.
parting :: Grammar Condition.Condition -> Grammar Condition.Condition
parting = Reference.noting (\c s -> s {Syntax.Scope.difference = difference c})

-- | The number a condition of the words around it asks for.
threshold :: (Integer -> Condition.Condition) -> Grammar Integer -> Grammar Condition.Condition
threshold make = Grammar.embed make (\c -> case c of Condition.Compares (Compares.MkCompares _ _ (Quantity.Literal k)) -> Just k; _ -> Nothing)

-- | So much or more of what a rule counts, from the number.
reached :: Quantity.Quantity -> Grammar Integer -> Grammar Condition.Condition
reached q = threshold (compares q Comparison.AtLeast)

-- | A comparison of what a rule counts with a number.
compared :: Quantity.Quantity -> Grammar (Comparison.Comparison, Integer) -> Grammar Condition.Condition
compared q = Grammar.embed (uncurry (compares q)) (\c -> case c of Condition.Compares (Compares.MkCompares _ comparison (Quantity.Literal k)) -> Just (comparison, k); _ -> Nothing)

-- | A comparison of a count with a number, from a description, of which the words
-- around it say the conjuncts given.
tallying :: (Noun.Conjunct -> Count.Count) -> [Noun.Conjunct] -> Grammar ((Comparison.Comparison, Integer), Noun.Conjunct) -> Grammar Condition.Condition
tallying count final =
  Grammar.embed
    (\((comparison, k), f) -> compares (Quantity.Count (count (Noun.conjunction (Noun.conjuncts f <> final)))) comparison k)
    ( \c -> case c of
        Condition.Compares (Compares.MkCompares (Quantity.Count n) comparison (Quantity.Literal k)) ->
          let fs = Noun.conjuncts (Count.Type.filter n)
              rest = filter (\f -> Foldable.notElem f final) fs
           in Monad.guard (Foldable.all (\f -> Foldable.elem f fs) final && (not (Foldable.null final) || not (Foldable.any Noun.isHeld fs))) *> Just ((comparison, k), Noun.conjunction rest)
        _ -> Nothing
    )

-- | "A creature", "another artifact", "two or more nonland permanents".
anySome :: Noun.Kind -> Grammar ((Comparison.Comparison, Integer), Noun.Conjunct)
anySome kind =
  let phrase = Noun.phrase kind Oracle.Filter.Plural
      one :: Grammar Noun.Conjunct -> Grammar ((Comparison.Comparison, Integer), Noun.Conjunct)
      one = Grammar.partial (\f -> Just ((Comparison.AtLeast, 1), f)) (\(n, f) -> Monad.guard (n == (Comparison.AtLeast, 1)) *> Just f)
   in Grammar.choice
        [ one (Cost.articled kind),
          Syntax.Scope.rarely (one (Grammar.before "at least one " (Noun.filtered (Noun.phrase kind Oracle.Filter.Singular)))),
          Syntax.Scope.rarely (one (Grammar.before "one or more " (Noun.filtered (Grammar.choice [Grammar.before "other " (Reference.other phrase), phrase])))),
          Grammar.both (Grammar.after CounterWord.quantifier " ") (Noun.filtered (Grammar.choice [Grammar.before "other " (Reference.other phrase), phrase]))
        ]

-- | The greatest such number among those players, each the candidate.
mostOf :: PlayerRelation.PlayerRelation -> Quantity.Quantity -> Quantity.Quantity
mostOf relation q = Quantity.Count (Count.Type.MkCount (Scope.OverPlayers (PlayerRef.Relative relation)) (Filter.And []) (Aggregation.Greatest q))
