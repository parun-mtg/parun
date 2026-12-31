{-# LANGUAGE Safe #-}

-- What prevention and replacement effects say of damage (CR 120.1): its kind,
-- what deals it and what it is dealt to.
module Parun.Oracle.Syntax.Damage where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Maybe as Maybe
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Zone as Zone

type Grammar = Reference.Grammar

-- | "Damage", "combat damage".
kinded :: Grammar (Maybe DamageKind.DamageKind)
kinded = Grammar.choice [Grammar.exactly "damage" Nothing, Grammar.exactly "combat damage" (Just DamageKind.Combat), Grammar.exactly "noncombat damage" (Just DamageKind.Noncombat)]

-- | A value, or no words for none.
maybe_ :: Grammar a -> Grammar (Maybe a)
maybe_ g = Grammar.choice [Grammar.partial (const (Just Nothing)) (maybe (Just ()) (const Nothing)) (Grammar.word ""), some g]

some :: Grammar a -> Grammar (Maybe a)
some = Grammar.partial (Just . Just) id

-- | Objects of a kind, the plural without a determiner: "a creature you
-- control", "another creature you control", "other creatures you control".
objects :: Noun.Kind -> Oracle.Filter.Number -> Grammar Noun.Conjunct
objects kind number = case number of
  Oracle.Filter.Singular -> Cost.articled kind
  Oracle.Filter.Plural ->
    let phrase = Noun.phrase kind number
     in Noun.filtered (Grammar.choice [Grammar.before "other " (Reference.other phrase), phrase])

-- | Permanents, which only the battlefield holds (CR 109.2, CR 110.1).
standing :: Grammar Noun.Conjunct -> Grammar Noun.Conjunct
standing = within Zone.Battlefield

-- | What a description says of objects in the zone.
within :: Zone.Zone -> Grammar Noun.Conjunct -> Grammar Noun.Conjunct
within zone =
  let there = Filter.IsInZone zone
      -- Only a permanent does or is any of these.
      confining f = case f of
        Filter.IsAttacking _ -> True
        Filter.IsBlocking _ -> True
        Filter.HasAttached _ -> True
        _ -> f == there
      make f = let fs = Noun.conjuncts f in if Foldable.any confining fs then f else Noun.conjunction (fs <> [there])
      -- What data leaves out of a permanent's description is never left out of a
      -- spell's.
      match f = let fs = Noun.conjuncts f in Monad.guard (zone == Zone.Battlefield || Foldable.elem there fs) *> Just (Noun.conjunction (List.delete there fs))
   in Grammar.partial (Just . make) match

-- | What deals damage, by its description (CR 609.7b): "a source you control",
-- "creatures with flying", "instant and sorcery spells", "~".
dealers :: Oracle.Filter.Number -> Grammar Noun.Conjunct
dealers number =
  let you = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
      -- A spell is controlled too (CR 112.2).
      cast = Grammar.partial (\(f, whose) -> Just (Noun.conjunction (Noun.conjuncts f <> whose))) (\f -> let fs = Noun.conjuncts f in Just (Noun.conjunction (List.delete you fs), filter (== you) fs)) (Grammar.both (objects Noun.Spell number) (Grammar.choice [Grammar.exactly "" [], Grammar.exactly " you control" [you]]))
      -- A creature is called one.
      source = Grammar.admitting (const (Foldable.notElem (Filter.HasCardType CardType.Creature) . Noun.conjuncts)) (objects Noun.Source number)
      described = [source, within Zone.Stack cast, standing (objects Noun.Permanent number)]
      -- "Black sources and red sources".
      several g = Scope.rarely (Grammar.partial (\(a, b) -> Just (Filter.Or [a, b])) (\f -> case f of Filter.Or [a, b] -> Just (a, b); _ -> Nothing) (Grammar.both (Grammar.after g " and ") g))
   in Grammar.choice $ case number of
        Oracle.Filter.Singular -> described <> [Scope.rarely (Grammar.exactly "any source" (Filter.And [])), itself, host]
        Oracle.Filter.Plural -> described <> fmap several described

-- | "Enchanted creature", whose noun is the source's to give where a filter says
-- only that the source is attached to it.
host :: Grammar Noun.Conjunct
host =
  let attached f = case filter (\g -> case g of Filter.HasCardType _ -> False; _ -> True) (Noun.conjuncts f) of
        [g] -> Foldable.elem g [Filter.HasAttached Filter.IsSource, Filter.IsHostOfSource]
        _ -> False
   in Static.host {Grammar.render = \s f -> if attached f then Grammar.render Reference.host s (ObjectRef.EachMatching Filter.IsHostOfSource) else Grammar.render Static.host s f}

-- | The source, by name or as "it".
itself :: Grammar Noun.Conjunct
itself =
  Grammar.partial
    (\slot -> Monad.guard (slot == Target.selfSlot) *> Just Filter.IsSource)
    (\f -> Monad.guard (f == Filter.IsSource) *> Just Target.selfSlot)
    (Grammar.choice [Reference.source, Reference.pronoun "it"])

-- | The players and the permanents damage is dealt to, either of which will do.
type Covered = (Maybe PlayerRelation.PlayerRelation, Maybe Noun.Conjunct)

-- | "You", "a creature you control", "you and permanents you control", "a
-- permanent or player".
covered :: Oracle.Filter.Number -> Grammar Covered
covered number =
  let people = case number of
        Oracle.Filter.Singular -> [Grammar.exactly "you" PlayerRelation.You, Grammar.exactly "an opponent" PlayerRelation.Opponent, Grammar.exactly "a player" PlayerRelation.AnyPlayer]
        Oracle.Filter.Plural -> [Grammar.exactly "you" PlayerRelation.You, Grammar.exactly "your opponents" PlayerRelation.Opponent, Grammar.exactly "players" PlayerRelation.AnyPlayer]
      person = Grammar.choice people
      described = objects Noun.Permanent number
      permanent = Grammar.choice $ case number of
        Oracle.Filter.Singular -> [described, growing, itself, host]
        Oracle.Filter.Plural -> [described]
      -- CR 122.1: "~ while it has a +1/+1 counter on it".
      growing :: Grammar Noun.Conjunct
      growing = Reference.noting (\_ s -> s {Scope.antecedent = [Target.selfSlot], Scope.gathered = Nothing, Scope.plural = False}) $ Grammar.exactly (Reference.self <> " while it has a +1/+1 counter on it") (Filter.And [Filter.IsSource, Filter.HasCounters Comparison.AtLeast (Operand.Literal 1) CounterKind.PlusOnePlusOne])
      joints = case number of
        Oracle.Filter.Singular -> [" or "]
        Oracle.Filter.Plural -> [" and ", " and/or "]
   in Grammar.choice
        ( [ Grammar.partial (\p -> Just (Just p, Nothing)) (\(p, f) -> maybe p (const Nothing) f) person,
            Grammar.partial (\f -> Just (Nothing, Just f)) (\(p, f) -> maybe f (const Nothing) p) permanent
          ]
            <> fmap (\joint -> Grammar.partial (\(p, f) -> Just (Just p, Just f)) (\(p, f) -> (,) <$> p <*> f) (Grammar.both (Grammar.after person joint) described)) joints
            <> (Monad.guard (number == Oracle.Filter.Singular) *> fmap (\literal -> Grammar.exactly literal (Nothing, Nothing)) ["a permanent or player", "a player or permanent"])
            <> (Monad.guard (number == Oracle.Filter.Singular) *> [Grammar.exactly "a player or battle" (Just PlayerRelation.AnyPlayer, Just (Filter.HasCardType CardType.Battle))])
        )

-- | "A red source of your choice", "a source of your choice of the chosen color",
-- "a creature of your choice" (CR 609.7a).
chosen :: Grammar Noun.Conjunct
chosen =
  let source = Cost.articled Noun.Source
      narrowed = Grammar.partial (\(f, q) -> Just (Noun.conjunction (Noun.conjuncts f <> [q]))) (\f -> case List.unsnoc (Noun.conjuncts f) of Just (fs, q) | Noun.isChosen q -> Just (Noun.conjunction fs, q); _ -> Nothing) (Grammar.both (Grammar.after source " of your choice") (Grammar.before " of the " Noun.chosenQuality))
      -- The words name a source, whatever kind of permanent it is.
      creature = Grammar.admitting (const (Foldable.elem (Filter.HasCardType CardType.Creature) . Noun.conjuncts)) (Cost.articled Noun.Permanent)
   in Grammar.choice [narrowed, Grammar.after source " of your choice", Grammar.after creature " of your choice"]

-- | How a player effect's relation reads in a pattern.
related :: Maybe PlayerRelation.PlayerRelation -> Maybe ControllerRelation.ControllerRelation
related = fmap ControllerRelation.Related

unrelated :: Maybe ControllerRelation.ControllerRelation -> Maybe (Maybe PlayerRelation.PlayerRelation)
unrelated who = case who of
  Nothing -> Just Nothing
  Just (ControllerRelation.Related p) -> Just (Just p)
  _ -> Nothing

-- | The one effect of a list.
alone :: [a] -> Maybe a
alone as = Monad.guard (Foldable.length as == 1) *> Maybe.listToMaybe as
