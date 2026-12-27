{-# LANGUAGE Safe #-}

-- What melds a meld pair (CR 701.42): that you both own and control the two
-- (CR 713.1a), their exile, and the melded permanent.
module Parun.Oracle.Syntax.Melding where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Normalise as Normalise
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Condition as Condition
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Move as Move
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryAttack as EntryAttack
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.Meld as Meld
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.Zone as Zone

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Reference.Grammar

-- | What is said of both of a pair.
yours :: [Noun.Conjunct]
yours = fmap (\holder -> Filter.HeldBy holder (ControllerRelation.Related PlayerRelation.You)) [Holder.Owner, Holder.Controller]

-- | That something of a description is on the battlefield.
there :: [Noun.Conjunct] -> Condition.Type.Condition
there fs = Condition.compares (Quantity.Count (Count.members Zone.Battlefield Count.anyone (Filter.And fs))) Comparison.AtLeast 1

-- | What the last of these conditions describes, if they are a pair's, whatever
-- else the description says of both.
other :: [Noun.Conjunct] -> [Condition.Type.Condition] -> Maybe Noun.Conjunct
other status cs = case cs of
  [_, Condition.Type.Compares (Compares.MkCompares (Quantity.Count n) _ _)] -> do
    f <- Just (Noun.conjunction (Noun.conjuncts (Count.Type.filter n) List.\\ (status <> yours)))
    Monad.guard (cs == pair status f)
    Just f
  _ -> Nothing

-- | The conditions of the source and another, each with a status.
pair :: [Noun.Conjunct] -> Noun.Conjunct -> [Condition.Type.Condition]
pair status f = [there (Filter.IsSource : status <> yours), there (Noun.conjuncts f <> status <> yours)]

-- | "You both own and control ~ and a creature named N" (CR 713.1a), alone or
-- after another condition, or of two that are attacking. The other is with the
-- source "them" after it.
paired :: Grammar Condition.Type.Condition
paired =
  let attacking = [Filter.IsAttacking Nothing]
      one status = Grammar.partial (Just . pair status) (other status)
      named =
        Grammar.partial
          (\(f, name) -> Just (Noun.conjunction (Noun.conjuncts f <> [Filter.HasName name])))
          (\f -> case List.unsnoc (Noun.conjuncts f) of Just (fs, Filter.HasName name) -> Just (Noun.conjunction fs, name); _ -> Nothing)
          (Grammar.both (Cost.articled Noun.Permanent) (Grammar.before " named " Noun.title))
      owned = one [] (Grammar.before ("you both own and control " <> Reference.self <> " and ") named)
      raiding = one attacking (Grammar.before (Reference.self <> " and ") (Grammar.after named " are attacking, and you both own and control them"))
      further = Grammar.partial (Just . uncurry (:)) List.uncons (Grammar.both (Grammar.after Condition.resolving " and ") owned)
      last_ c = case c of
        Condition.Type.All cs | Condition.Type.Compares (Compares.MkCompares (Quantity.Count n) _ _) : _ <- reverse cs -> Just (Count.Type.filter n)
        _ -> Nothing
   in Reference.noting (\c s -> s {Scope.paired = last_ c}) . Grammar.mentioning " both own and control " $
        Grammar.embed Condition.Type.All (\c -> case c of Condition.Type.All cs -> Just cs; _ -> Nothing) (Grammar.choice [owned, raiding, further])

-- | Whether this asks for a pair.
pairs :: Condition.Type.Condition -> Bool
pairs c = case c of
  Condition.Type.All cs -> Foldable.any (\status -> Maybe.isJust (other status (drop (Foldable.length cs - 2) cs))) [[], [Filter.IsAttacking Nothing]]
  _ -> False

meldedSlot :: SlotName.SlotName
meldedSlot = SlotName.MkSlotName (Text.pack "melded")

-- | "Exile them", of the pair just asked for.
exiling :: Grammar Effect
exiling =
  let make f = case Move.moving Zone.Exile Nothing LibraryPlacement.defaultValue (ObjectRef.AllOf (ObjectRef.ChosenPermanents (chosen f) :| [ObjectRef.EachMatching Filter.IsSource])) of
        Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.slot = Just meldedSlot}
        e -> e
      chosen f = ChosenPermanents.MkChosenPermanents {ChosenPermanents.filter = f, ChosenPermanents.chooser = Reference.you, ChosenPermanents.count = HowMany.Exactly (Quantity.Literal 1), ChosenPermanents.total = Nothing, ChosenPermanents.zone = Zone.Battlefield, ChosenPermanents.ownZones = Set.empty, ChosenPermanents.selection = CardSelection.ByChoice, ChosenPermanents.differentIn = Set.empty}
      match e = case e of
        Effect.MoveToZone m | ObjectRef.AllOf (ObjectRef.ChosenPermanents c :| _) <- MoveToZone.ref m, make (ChosenPermanents.filter c) == e -> Just (ChosenPermanents.filter c)
        _ -> Nothing
      them =
        Grammar.MkGrammar
          { Grammar.opens = Grammar.starting ["exile them"],
            Grammar.parse = \s t -> do
              f <- foldMap pure (Scope.paired s)
              Grammar.parse (Grammar.exactly "exile them" f) s t,
            Grammar.render = \s f -> Monad.guard (Scope.paired s == Just f) *> [(Text.pack "exile them", s)]
          }
   in Grammar.embed make match them

-- | "Meld them into N. It enters tapped and attacking" (CR 701.42a), where what
-- N is is known, which this text alone does not say.
melding :: Grammar Effect
melding =
  let make (card, riders) = Effect.Meld Meld.MkMeld {Meld.objects = ObjectRef.InSlot meldedSlot, Meld.result = card, Meld.riders = riders}
      match e = case e of
        Effect.Meld m | Meld.objects m == ObjectRef.InSlot meldedSlot -> Just (Meld.result m, Meld.riders m)
        _ -> Nothing
      titled = CardName.unwrap . Face.name . NonEmpty.head . Card.faces
      -- Its name may open with the source's (Titania, Gaea Incarnate).
      shared s = Normalise.selfReferences (CardName.MkCardName (Scope.title s)) . Text.toLower . titled
      result =
        Grammar.MkGrammar
          { Grammar.opens = Grammar.anything,
            Grammar.parse = \s t -> do
              card <- foldMap pure (Scope.melded s)
              name <- Attempt.each (ListUtils.nubOrd [Text.toLower (titled card), shared s card])
              Grammar.parse (Grammar.exactly (Text.unpack name) card) s t,
            Grammar.render = \s card -> (titled card, s) : (Monad.guard (Maybe.isJust (Scope.wanted s) && shared s card /= Text.toLower (titled card)) *> [(shared s card, s)])
          }
      entering :: Grammar (EntryRiders.EntryRiders Quantity.Quantity Ability)
      entering = Grammar.choice [Grammar.exactly "" EntryRiders.defaultValue, Grammar.exactly ". it enters tapped and attacking" EntryRiders.defaultValue {EntryRiders.tapped = TapState.Tapped, EntryRiders.attacking = Just EntryAttack.Chosen}]
   in Grammar.embed make match (Grammar.before "meld them into " (Grammar.both result entering))

-- | What a face's abilities meld a pair into.
results :: Face.Face Card.Card -> [Card.Card]
results face = do
  m <- fmap ActivatedAbility.modal (Face.activatedAbilities face) <> fmap TriggeredAbility.modal (Face.triggeredAbilities face)
  Effect.Meld x <- foldMap (foldMap (Foldable.toList . Clause.effects) . Mode.clauses) (Modal.modes m)
  [Meld.result x]
