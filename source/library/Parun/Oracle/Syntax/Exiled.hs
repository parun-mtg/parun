{-# LANGUAGE Safe #-}

-- The cards an ability of the source has exiled, which another of its abilities
-- speaks of as "exiled with ~" (CR 607.2a).
module Parun.Oracle.Syntax.Exiled where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.EachCardInExiledPile as EachCardInExiledPile
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRelation as PlayerRelation

type Grammar = Grammar.Grammar Scope.Scope

-- | "Creature cards exiled with ~", "cards you own exiled with it": the
-- description without the exile.
kinds :: Oracle.Filter.Number -> Grammar Noun.Conjunct
kinds number =
  let phrase = Grammar.partial (\(fs, own) -> Just (fs <> own)) (Just . List.partition (/= owned)) (Grammar.both (Noun.phrase Noun.Card number) whose)
      later = Grammar.partial (\(fs, qs) -> if Foldable.null qs then Nothing else Just (fs <> qs)) (Just . List.partition (not . Noun.isQualifier)) (Grammar.both (ended phrase) (Noun.qualifiers Noun.Card number))
      ended g = Grammar.partial (Just . fst) (\fs -> Just (fs, ())) (Grammar.both g with)
      with = Grammar.choice [Grammar.word (" exiled with " <> Reference.self), itself]
   in Grammar.embed Noun.conjunction (Just . Noun.conjuncts) (Grammar.choice [ended phrase, Scope.rarely later])

-- | "It" where the source is what was named last, or has just left (CR 603.10a).
itself :: Grammar ()
itself = itselfAfter ""

itselfAfter :: String -> Grammar ()
itselfAfter words_ =
  let sole s = Scope.departed s == Just Target.selfSlot || Foldable.all (== Target.selfSlot) (Scope.antecedent s)
   in Scope.rarely (Grammar.admitting (\s _ -> Scope.permanent s && sole s) (Grammar.word (words_ <> " exiled with it")))

-- | Whose the cards are.
whose :: Grammar [Noun.Conjunct]
whose = Grammar.choice [Grammar.exactly "" [], Grammar.exactly " you own" [owned]]

owned :: Noun.Conjunct
owned = Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)

-- | The same with the exile among what is asked.
described :: Oracle.Filter.Number -> Grammar Noun.Conjunct
described = Grammar.embed among apart . kinds

among :: Noun.Conjunct -> Noun.Conjunct
among f = Noun.conjunction (filter (/= Filter.And []) (Noun.conjuncts f) <> [linked])

apart :: Noun.Conjunct -> Maybe Noun.Conjunct
apart f =
  let fs = Noun.conjuncts f
   in if Foldable.elem linked fs then Just (Noun.conjunction (List.delete linked fs)) else Nothing

linked :: Noun.Conjunct
linked = Filter.IsExiledWithSource ExiledPile.OwnAbilities

-- | "All cards exiled with ~", "each creature card exiled with ~".
every :: Oracle.Filter.Number -> Grammar ObjectRef.ObjectRef
every number = case number of
  Oracle.Filter.Singular -> Grammar.before "each " (piled number)
  Oracle.Filter.Plural -> Grammar.before "all " (piled number)

-- | Those cards as a pile, whatever determiner is before them.
piled :: Oracle.Filter.Number -> Grammar ObjectRef.ObjectRef
piled number =
  let make f =
        ObjectRef.EachCardInExiledPile
          EachCardInExiledPile.MkEachCardInExiledPile
            { EachCardInExiledPile.pile = ExiledPile.OwnAbilities,
              EachCardInExiledPile.filter = if f == Filter.And [] then Nothing else Just f,
              EachCardInExiledPile.top = False,
              EachCardInExiledPile.departed = False
            }
      match r = case r of
        ObjectRef.EachCardInExiledPile e -> let f = foldMap Noun.conjuncts (EachCardInExiledPile.filter e) in if make (Noun.conjunction f) == r then Just (Noun.conjunction f) else Nothing
        _ -> Nothing
   in Grammar.embed make match (kinds number)
