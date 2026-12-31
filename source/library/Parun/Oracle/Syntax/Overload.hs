{-# LANGUAGE Safe #-}

-- What a spell with overload does. Its text is changed where its overload cost
-- was paid, "each" standing for every "target" (CR 702.96a), and card data holds
-- what both texts say.
module Parun.Oracle.Syntax.Overload where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified Parun.Oracle.Reflexive as Reflexive
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Quotation as Quotation
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Section as Section
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.Quantity as Quantity

type Payload = Modal.Modal Card.Card Reflexive.Ability

-- | The grammar of what a spell does, of both texts where the source has
-- overload. Only the one printed is worded.
overloading :: Reference.Grammar Payload -> Reference.Grammar Payload
overloading g =
  let whole s t = Monad.mfilter (\(_, _, rest) -> Text.null rest) (Grammar.parse g s t)
      change = Text.replace (Text.pack "target") (Text.pack "each")
      -- Where the printed text reads, only the changed one says where it stops.
      parsing s t = do
        (printed, after, rest) <- let reads_ = whole s t in Attempt.orElse (Attempt.each (Attempt.readings reads_)) reads_
        (changed, final, _) <- Attempt.measured (unchanged t) (whole s (change t))
        Monad.guard (Maybe.isNothing (Scope.demanded final))
        both <- foldMap pure (combined printed changed)
        pure (both, after, rest)
      -- How many characters of the printed text are left where so many of the
      -- changed one are.
      unchanged t n = maybe n Text.length (Foldable.find (\u -> Text.length (change u) <= n) (Text.tails t))
   in g
        { Grammar.parse = \s t -> if Scope.overloaded s then parsing s t else Grammar.parse g s t,
          Grammar.render = \s m ->
            if Scope.overloaded s
              then do
                (t, after) <- foldMap (Grammar.render g s) (unpaid m)
                -- What the changed text does is not written, so it must be read
                -- out of what is, a quotation in it as printed.
                Monad.guard (Foldable.any (\(read_, _, _) -> read_ == m) (Attempt.readings (parsing s (Reference.unnamed (Text.toLower (Quotation.punctuated t))))))
                pure (t, after)
              else Grammar.render g s m
        }

-- | What a printed text and the changed one say, each clause they do not share
-- asking whether the overload cost was paid. A changed text has no targets (CR
-- 702.96b).
combined :: Payload -> Payload -> Maybe Payload
combined printed changed = case (Foldable.toList (Modal.modes printed), Foldable.toList (Modal.modes changed)) of
  ([p], [c])
    | Map.null (Mode.targetSlots c),
      Seq.length (Mode.clauses p) == Seq.length (Mode.clauses c) ->
        let asking q x = x {Clause.condition = Just (Section.also q (Clause.condition x))}
            beside x y = if x == y then Seq.singleton x else Seq.fromList [asking (paid False) x, asking (paid True) y]
         in Just printed {Modal.modes = Seq.singleton p {Mode.clauses = Monad.join (Seq.zipWith beside (Mode.clauses p) (Mode.clauses c))}}
  _ -> Nothing

-- | What such a payload does where the overload cost was not paid.
unpaid :: Payload -> Maybe Payload
unpaid m = case Foldable.toList (Modal.modes m) of
  [mode] ->
    let asks q x = Foldable.elem q (foldMap parts (Clause.condition x))
        parts c = case c of
          Condition.All cs -> cs
          _ -> [c]
        freed x = case fmap (filter (/= paid False) . parts) (Clause.condition x) of
          Just [] -> x {Clause.condition = Nothing}
          Just [c] | asks (paid False) x -> x {Clause.condition = Just c}
          Just cs | asks (paid False) x -> x {Clause.condition = Just (Condition.All cs)}
          _ -> x
     in Just m {Modal.modes = Seq.singleton mode {Mode.clauses = fmap freed (Seq.filter (not . asks (paid True)) (Mode.clauses mode))}}
  _ -> Nothing

-- | Whether the spell's overload cost was paid.
paid :: Bool -> Condition.Condition
paid was =
  let cast = Quantity.CastUsing (KeywordDesignator.OfFamily KeywordFamily.Overload)
   in if was then Comparing.least 1 cast else Comparing.compares cast Comparison.Exactly 0
