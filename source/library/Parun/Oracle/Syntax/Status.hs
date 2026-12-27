{-# LANGUAGE Safe #-}

-- What changes a permanent's status or face (CR 110.5) or shields it (CR 701.19).
module Parun.Oracle.Syntax.Status where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Sentence as Sentence
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.Designate as Designate
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.DestructionR as DestructionR
import qualified Parun.Types.DestructionRewrite as DestructionRewrite
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OrElse as OrElse
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Replace as Replace
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Tap as Tap
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.Zone as Zone

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | What changes a permanent's status or face (CR 110.5, CR 701.27).
status :: Grammar Effect
status =
  Grammar.choice
    [ Grammar.embed (Effect.Tap . Tap.plain) (\e -> case e of Effect.Tap t -> Just (Tap.ref t); _ -> Nothing) (Grammar.before "tap " Reference.objects),
      Grammar.embed Effect.Untap (\e -> case e of Effect.Untap r -> Just r; _ -> Nothing) (Grammar.before "untap " (Grammar.choice [Reference.objects, chosenPermanents])),
      -- CR 701.35a.
      Grammar.embed Effect.Detain (\e -> case e of Effect.Detain r -> Just r; _ -> Nothing) (Grammar.before "detain " Reference.objects),
      -- CR 701.15a.
      Grammar.embed Effect.Goad (\e -> case e of Effect.Goad r -> Just r; _ -> Nothing) (Grammar.before "goad " Reference.objects),
      Grammar.embed Effect.Transform (\e -> case e of Effect.Transform r -> Just r; _ -> Nothing) (Grammar.before "transform " (Reference.inSlot (Reference.again Reference.source (Reference.pronoun "it")))),
      -- CR 701.28a, CR 710.4.
      Grammar.embed Effect.Convert (\e -> case e of Effect.Convert r -> Just r; _ -> Nothing) (Grammar.before "convert " (Reference.inSlot (Reference.again Reference.source (Reference.pronoun "it")))),
      Grammar.embed Effect.Flip (\e -> case e of Effect.Flip r -> Just r; _ -> Nothing) (Grammar.before "flip " (Reference.inSlot (Reference.again Reference.source (Reference.pronoun "it")))),
      -- CR 723.3a.
      Grammar.embed
        (\slot -> Effect.Designate Designate.MkDesignate {Designate.designation = Designation.Prepared, Designate.slot = slot, Designate.value = Nothing})
        (\e -> case e of Effect.Designate d -> Just (Designate.slot d); _ -> Nothing)
        (Grammar.after (Reference.again Reference.source (Reference.pronoun "it")) " becomes prepared"),
      Grammar.embed (regenerate . matching) regenerated (Grammar.before "regenerate " (Grammar.choice [Reference.again Reference.source (Reference.pronoun "it"), Reference.targetPermanent Oracle.Filter.Singular])),
      Grammar.embed regenerateHost (\e -> case e of Effect.ForEach f -> Just (ForEach.ref f); _ -> Nothing) (Grammar.before "regenerate " Reference.host)
    ]

-- | "Up to two lands", which a player picks as this happens (CR 608.2d).
chosenPermanents :: Grammar ObjectRef.ObjectRef
chosenPermanents =
  let make (n, f) =
        ObjectRef.ChosenPermanents
          ChosenPermanents.MkChosenPermanents
            { ChosenPermanents.filter = f,
              ChosenPermanents.chooser = Reference.you,
              ChosenPermanents.count = HowMany.UpTo (Just (Quantity.Literal n)),
              ChosenPermanents.total = Nothing,
              ChosenPermanents.zone = Zone.Battlefield,
              ChosenPermanents.ownZones = Set.empty,
              ChosenPermanents.selection = CardSelection.ByChoice,
              ChosenPermanents.differentIn = Set.empty
            }
      match r = case r of
        ObjectRef.ChosenPermanents c | HowMany.UpTo (Just (Quantity.Literal n)) <- ChosenPermanents.count c -> Just (n, ChosenPermanents.filter c)
        _ -> Nothing
   in Grammar.embed make match (Grammar.both (Grammar.before "up to " (Grammar.after Number.several " ")) (Noun.workedOut (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural))))

-- | The host is named as this resolves, so that the shield stays on it.
regenerateHost :: ObjectRef.ObjectRef -> Effect
regenerateHost ref =
  let slot = SlotName.MkSlotName (Text.pack "regenerated")
   in Effect.ForEach
        ForEach.MkForEach
          { ForEach.ref = ref,
            ForEach.members = LoopMembers.Every,
            ForEach.slot = slot,
            ForEach.body = Seq.singleton (regenerate (Just (Filter.IsBound slot))),
            ForEach.individually = False,
            ForEach.payGate = Nothing,
            ForEach.outcomes = Map.empty,
            ForEach.order = LoopOrder.Apnap
          }

-- | A regeneration shield (CR 701.19), whose filter names any permanent but the
-- source.
regenerate :: Maybe Noun.Conjunct -> Effect
regenerate f =
  Effect.Replace
    Replace.MkReplace
      { Replace.duration = Duration.UntilEndOfTurn,
        Replace.uses = Uses.Once,
        Replace.origin = ReplacementOrigin.Other,
        Replace.condition = Nothing,
        Replace.effect = ReplacementEffect.DestructionR DestructionR.MkDestructionR {DestructionR.matching = f, DestructionR.rewrite = DestructionRewrite.Regenerate Seq.empty}
      }

matching :: SlotName.SlotName -> Maybe Noun.Conjunct
matching slot = if slot == Target.selfSlot then Nothing else Just (Filter.IsBound slot)

regenerated :: Effect -> Maybe SlotName.SlotName
regenerated e = case e of
  Effect.Replace r | ReplacementEffect.DestructionR d <- Replace.effect r -> case DestructionR.matching d of
    Nothing -> Just Target.selfSlot
    Just (Filter.IsBound slot) -> Just slot
    _ -> Nothing
  _ -> Nothing

-- | "You may tap or untap target creature" (CR 701.26): one or the other, each of
-- two clauses from the place given on being in place of the other.
turning :: Natural.Natural -> Grammar [Clause.Clause Card.Card Ability]
turning place =
  let index = ClauseIndex.MkClauseIndex
      instead n e = (Sentence.clause Sentence.may Nothing [e]) {Clause.orElse = Just OrElse.MkOrElse {OrElse.siblings = Set.singleton (index n), OrElse.chooser = Reference.you, OrElse.villainous = False, OrElse.selection = CardSelection.ByChoice, OrElse.count = 1, OrElse.forEach = Nothing}}
      make r = [instead (place + 1) (Effect.Tap (Tap.plain r)), instead place (Effect.Untap r)]
      match cs = case cs of
        [_, c] | [Effect.Untap r] <- Sentence.effects c -> Just r
        _ -> Nothing
   in Grammar.embed make match (Grammar.before "you may tap or untap " (Reference.inSlot (Grammar.choice [Reference.that, Reference.pronoun "it", Reference.targetPermanent Oracle.Filter.Singular])))
