{-# LANGUAGE Safe #-}

-- The cards an ability of the source has exiled, which another of its abilities
-- speaks of as "exiled with ~" (CR 607.2a).
module Parun.Oracle.Syntax.Exiled where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.CardSelection as CardSelection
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
kinds = kindsBy [Grammar.word (" exiled with " <> Reference.self), itself]

-- | The same, the exile in the words given.
kindsBy :: [Grammar ()] -> Oracle.Filter.Number -> Grammar Noun.Conjunct
kindsBy ways number =
  let phrase = Grammar.partial (\(fs, own) -> Just (fs <> own)) (Just . List.partition (/= owned)) (Grammar.both (Grammar.choice (Noun.phrase Noun.Card number : (Monad.guard (number == Oracle.Filter.Singular) *> [Scope.rarely (Noun.together Noun.Card)]))) whose)
      later = Grammar.partial (\(fs, qs) -> if Foldable.null qs then Nothing else Just (fs <> qs)) (Just . List.partition (not . Noun.isQualifier)) (Grammar.both (ended phrase) (Noun.qualifiers Noun.Card number))
      ended g = Grammar.partial (Just . fst) (\fs -> Just (fs, ())) (Grammar.both g with)
      with = Grammar.choice ways
   in Grammar.embed Noun.conjunction (Just . Noun.conjuncts) (Grammar.choice [ended phrase, Scope.rarely later])

-- | "It" where the source is what was named last, or has just left (CR 603.10a).
itself :: Grammar ()
itself = itselfAfter ""

itselfAfter :: String -> Grammar ()
itselfAfter words_ = itselfBetween words_ ""

itselfBetween :: String -> String -> Grammar ()
itselfBetween words_ rest =
  let sole s = Scope.departed s == Just Target.selfSlot || Foldable.all (== Target.selfSlot) (Scope.antecedent s)
   in Scope.rarely (Grammar.admitting (\s _ -> Scope.permanent s && sole s) (Grammar.word (words_ <> " exiled with it" <> rest)))

-- | "Exiled cards used to craft it" (CR 702.167c).
crafted :: Oracle.Filter.Number -> Grammar ()
crafted number =
  let cards = case number of
        Oracle.Filter.Singular -> "exiled card used to craft "
        Oracle.Filter.Plural -> "exiled cards used to craft "
      sole s = Foldable.all (== Target.selfSlot) (Scope.antecedent s)
   in Grammar.choice [Grammar.admitting (\s _ -> sole s) (Grammar.word (cards <> "it")), Grammar.word (cards <> Reference.self)]

materials :: Noun.Conjunct
materials = Filter.IsExiledWithSource ExiledPile.CraftMaterials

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
every number =
  let determiner = case number of
        Oracle.Filter.Singular -> "each "
        Oracle.Filter.Plural -> "all "
   in Grammar.choice [Grammar.before determiner (piled number), Grammar.before (determiner <> "other ") (piledBy (others (kinds number)))]

-- | Such cards but for the one this ability has just exiled, or put onto the
-- battlefield.
others :: Grammar Noun.Conjunct -> Grammar Noun.Conjunct
others g =
  let slot s = Monad.mplus (fmap fst (Scope.exiled s)) (Scope.arrived s)
      last_ s = fmap (Filter.Not . Filter.IsBound) (slot s)
      bare f = filter (/= Filter.And []) (Noun.conjuncts f)
      heard s = maybe id Reference.reading (slot s)
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> do
            other <- foldMap pure (last_ s)
            fmap (\(f, after, rest) -> (Noun.conjunction (bare f <> [other]), heard s after, rest)) (Grammar.parse g s t),
          Grammar.render = \s f -> do
            other <- foldMap pure (last_ s)
            Monad.guard (Foldable.elem other (bare f))
            fmap (fmap (heard s)) (Grammar.render g s (Noun.conjunction (List.delete other (bare f))))
        }

-- | "A card at random exiled with ~", "a card exiled with ~ at random" (CR
-- 607.2a).
blindly :: Grammar ObjectRef.ObjectRef
blindly =
  let ways =
        [ Grammar.word (" at random exiled with " <> Reference.self),
          Scope.rarely (Grammar.word (" at random that was exiled with " <> Reference.self)),
          Scope.rarely (Grammar.word (" exiled with " <> Reference.self <> " at random")),
          itselfBetween "" " at random",
          itselfBetween " at random" ""
        ]
   in drawn (Grammar.before "a " (piledBy (kindsBy ways Oracle.Filter.Singular)))

-- | One of a pile taken at random.
drawn :: Grammar ObjectRef.ObjectRef -> Grammar ObjectRef.ObjectRef
drawn = Grammar.embed (ObjectRef.OneAmong CardSelection.AtRandom) (\r -> case r of ObjectRef.OneAmong CardSelection.AtRandom p -> Just p; _ -> Nothing)

-- | Those cards as a pile, whatever determiner is before them.
piled :: Oracle.Filter.Number -> Grammar ObjectRef.ObjectRef
piled number = piledBy (kinds number)

piledBy :: Grammar Noun.Conjunct -> Grammar ObjectRef.ObjectRef
piledBy =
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
   in Grammar.embed make match
