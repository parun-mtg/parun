{-# LANGUAGE Safe #-}

-- CR 113.6m's "or effect" half, asked of an EFFECT: does it move the object the
-- ability is on out of a particular zone, and which zones?
--
-- Casing on Effect here is a CLASSIFICATION, not a breach of design.md section
-- 1: every arm below answers the one question in the type, never WHICH effect
-- it is.
module Parun.Engine.EffectZone where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.Combine as Combine
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.ForEachNumber as ForEachNumber
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Repeat as Repeat
import qualified Parun.Types.RepeatIf as RepeatIf
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.Zone as Zone

-- CR 113.6b's and CR 113.6m's clauses taken together: every clause applies, so
-- their intersection. Nothing when there is no clause, leaving the caller's
-- default; the empty set, functioning nowhere, when two clauses share no zone.
conjoin :: [Set.Set Zone.Zone] -> Maybe (Set.Set Zone.Zone)
conjoin clauses = case clauses of
  [] -> Nothing
  first : rest -> Just (Foldable.foldl' Set.intersection first rest)

-- CR 113.6m's clauses, one per zone named: each says "only in that zone".
onlyIn :: Set.Set Zone.Zone -> [Set.Set Zone.Zone]
onlyIn = fmap Set.singleton . Set.toList

-- CR 113.6m. Every zone the effect names, and empty for an effect that
-- specifies no such move, which leaves CR 113.6's default, the battlefield, in
-- place. The callers conjoin the zones.
--
-- The effect has to name the zone it moves the object out of, and the object
-- moved has to be "THE OBJECT IT'S ON", the `itself` set. A SET because CR 400.7
-- gives one card two names, CR 113.7's source and CR 400.7e's `became`, and
-- only the caller knows which of those is the same card here.
--
-- The map holds the DELAYED ABILITIES the reading is against (CR 113.6m's final
-- sentence), since an Effect.ArmDelayedTrigger may only name one: the caller
-- supplies it off the same characteristics the ability is read from
-- (PC.delayedAbilities). Rule 702's own roster is unioned in BEHIND it, the
-- order Parun.Engine.Resolve.Arms.Objects's ArmDelayedTrigger arm resolves a
-- name in. That union is a regression fence rather than proven: every move on
-- the roster states no origin.
zonesFunctionedFrom :: Set.Set SlotName.SlotName -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Set.Set Zone.Zone
zonesFunctionedFrom itself delayed = zonesFunctionedAgainst itself (Just (Map.union delayed Keyword.mintedDelayedAbilities))

-- Against exactly the map it is given -- and with no map inside a delayed
-- ability's own effects, where no arm is read at all. Not over
-- Parun.Engine.Children: a classification, each named arm judged by someone
-- reading it.
zonesFunctionedAgainst :: Set.Set SlotName.SlotName -> Maybe (Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Set.Set Zone.Zone
zonesFunctionedAgainst itself delayed effect =
  let -- InSlot naming an `itself` slot, alone or inside an AllOf.
      namesItself ref = case ref of
        ObjectRef.InSlot slot -> Set.member slot itself
        ObjectRef.AllOf refs -> Foldable.any namesItself refs
        _ -> False
   in case effect of
        -- Only an InSlot naming one of the `itself` slots can be "the object
        -- it's on". A swept set is never one object, and a card named by
        -- POSITION (a library's top) or by a CHOICE among many is not that
        -- object either, however the card file states the origin.
        Effect.MoveToZone (MoveToZone.MkMoveToZone ref _ _ _ origin _ _ _) -> case ref of
          ObjectRef.InSlot slot -> if Set.member slot itself then foldMap Set.singleton origin else Set.empty
          -- Randomness's pick among many, a chosen card's reason.
          ObjectRef.OneAmong _ _ -> Set.empty
          ObjectRef.ChosenPermanents _ -> Set.empty
          ObjectRef.AttachedToBound _ -> Set.empty
          -- The object may be in any zone by now.
          ObjectRef.AttackedBy _ -> Set.empty
          ObjectRef.HostOfBound _ -> Set.empty
          ObjectRef.LastDamagerController _ -> Set.empty
          ObjectRef.DamageSources _ -> Set.empty
          ObjectRef.FromAnywhere _ -> Set.empty
          -- Objects the granting resolution named, never the holder itself.
          ObjectRef.AtGrant _ -> Set.empty
          ObjectRef.Specific _ -> Set.empty
          -- CR 608.2f's one action on several objects moves the object it's on when
          -- any member names it.
          ObjectRef.AllOf refs -> if Foldable.any namesItself refs then foldMap Set.singleton origin else Set.empty
          _ -> Set.empty
        -- CR 608.2n: the spell exiles ITSELF, so this says nothing about where an
        -- ability functions -- and no ability can print it at all.
        Effect.ExileThisSpell -> Set.empty
        -- CR 113.6m's zone is the battlefield, which CR 113.6 already makes a
        -- permanent's abilities' zone.
        Effect.ExchangeCardZones _ -> Set.empty
        -- CR 707.10 mints a new object onto the stack; nothing the ability is on
        -- moves out of a zone. A carrier moves another card, Ertai's Meddling's
        -- exiled spell, and no card in data/cards/ names its own.
        Effect.CopyStackObject {} -> Set.empty
        -- CR 615.5's rider is not descended into, and the answer stands: the rider
        -- does not run as an effect of this ability at all, but from
        -- Parun.Engine.Resolve.Effect.runPreventionRider against the effect's own source, so
        -- nothing it does can be this ability moving "the object it's on".
        Effect.PreventNextDamage {} -> Set.empty
        -- A meld moves the cards the ability NAMED, and the melding ability's own
        -- source is one of them only because an earlier instruction exiled it --
        -- that instruction is the move.
        Effect.Meld {} -> Set.empty
        -- CR 113.6m's final sentence. ONE LEVEL: the delayed ability's own effects
        -- are walked with NO map, so a delayed ability that arms a second one
        -- contributes nothing. The rule names the created ability's effect and not
        -- what that in turn creates, and the missing map also makes this walk
        -- terminate on a card that arms itself.
        --
        -- Empty for a name neither a face nor rule 702 declares, which
        -- Parun.CardSpec's D4 dataflow lint rejects.
        Effect.ArmDelayedTrigger arm ->
          case delayed of
            Nothing -> Set.empty
            Just named -> case Foldable.asum [Game.carriedDelayedAbility arm, Map.lookup (ArmDelayedTrigger.name arm) named] of
              Nothing -> Set.empty
              Just ability -> foldMap (zonesFunctionedAgainst itself Nothing) (Modal.allEffects (TriggeredAbility.modal ability))
        Effect.Combine (Combine.MkCombine card _ origin _) -> if namesItself card then foldMap Set.singleton origin else Set.empty
        -- Moves nothing: it writes a permission onto objects an earlier effect
        -- already placed.
        Effect.GrantPlayFromExile {} -> Set.empty
        -- Descended into, unlike CR 615.5's rider above: rule 608.2f's body runs as
        -- part of THIS effect. The loop's own reference names the members and is
        -- never "the object it's on", so only the body can answer at all.
        Effect.ForEach loop -> foldMap (zonesFunctionedAgainst itself delayed) (Children.loopBodies loop)
        Effect.ForEachNumber (ForEachNumber.MkForEachNumber _ _ body _ _) -> foldMap (zonesFunctionedAgainst itself delayed) body
        Effect.Repeat (Repeat.MkRepeat _ body ifDone _ _ ifAgain _ _) -> foldMap (zonesFunctionedAgainst itself delayed) (body <> ifDone <> ifAgain)
        Effect.RepeatIf (RepeatIf.MkRepeatIf process _ ifHolds _) -> foldMap (zonesFunctionedAgainst itself delayed) (process <> ifHolds)
        _ -> Set.empty
