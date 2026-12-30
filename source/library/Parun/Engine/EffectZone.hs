{-# LANGUAGE Safe #-}

-- CR 113.6m's "or effect" half, asked of an EFFECT: does it move the object the
-- ability is on out of a particular zone, and which zones? The ABILITY-level
-- readings (Parun.Engine.AbilityZone.zonesFunctionedIn and
-- Parun.Engine.Event.Trigger.zonesFunctionedIn) fold this over an ability's
-- effects.
--
-- Casing on Effect here is a CLASSIFICATION, not a breach of design.md section
-- 1, as Parun.Engine.ManaAbility is: every arm below answers the one question
-- in the type, never WHICH effect it is.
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
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.Designate as Designate
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.ForEachNumber as ForEachNumber
import qualified Parun.Types.GainControl as GainControl
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Repeat as Repeat
import qualified Parun.Types.RepeatIf as RepeatIf
import qualified Parun.Types.SetClassLevel as SetClassLevel
import qualified Parun.Types.SetHalfLocked as SetHalfLocked
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.Zone as Zone

-- CR 113.6b's and CR 113.6m's clauses taken together, each the zones it says the
-- ability functions only in: every clause applies, so their intersection.
-- Nothing when there is no clause, leaving the caller's default; the empty set,
-- functioning nowhere, when two clauses share no zone.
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
-- moved has to be "THE OBJECT IT'S ON", the `itself` set: Raise Dead's target
-- says nothing about where its own ability functions. A SET because CR 400.7
-- gives one card two names, CR 113.7's source and CR 400.7e's `became`, and
-- only the caller knows which of those is the same card here.
--
-- The map holds the DELAYED ABILITIES the reading is against (CR 113.6m's final
-- sentence), since an Effect.ArmDelayedTrigger may only name one. Every caller
-- supplies it off the same characteristics the ability is read from
-- (PC.delayedAbilities). Rule 702's own roster
-- (Parun.Engine.Keyword.mintedDelayedAbilities) is unioned in BEHIND it, the
-- order Parun.Engine.Resolve.Arms.Objects's ArmDelayedTrigger arm resolves a
-- name in. That union is a regression fence rather than proven: every move on
-- the roster states no origin.
zonesFunctionedFrom :: Set.Set SlotName.SlotName -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Set.Set Zone.Zone
zonesFunctionedFrom itself delayed = zonesFunctionedAgainst itself (Just (Map.union delayed Keyword.mintedDelayedAbilities))

-- zonesFunctionedFrom's walk, against exactly the map it is given -- and with no map
-- inside a delayed ability's own effects, where no arm is read at all.
-- Exhaustive, not over Parun.Engine.Children: a classification, every arm judged by someone reading it.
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
          ObjectRef.EachMatching _ -> Set.empty
          ObjectRef.EachCardInGraveyard {} -> Set.empty
          ObjectRef.EachCardInYourHand -> Set.empty
          ObjectRef.EachCardInHiddenZone _ -> Set.empty
          ObjectRef.EachCard _ -> Set.empty
          ObjectRef.EachCardInExiledPile _ -> Set.empty
          ObjectRef.EachCardEncodedOnSource {} -> Set.empty
          ObjectRef.EachSpell _ -> Set.empty
          ObjectRef.EachAbility _ -> Set.empty
          ObjectRef.EachOnStack _ -> Set.empty
          ObjectRef.Players _ -> Set.empty
          ObjectRef.TopOfLibrary {} -> Set.empty
          ObjectRef.TopOfLibraryUntil {} -> Set.empty
          ObjectRef.TopOfGraveyard _ -> Set.empty
          ObjectRef.ChosenCardInGraveyard {} -> Set.empty
          ObjectRef.ChosenCardInHand {} -> Set.empty
          ObjectRef.ChosenCardFromAmong {} -> Set.empty
          ObjectRef.EachCardFromAmong {} -> Set.empty
          ObjectRef.RandomCard _ -> Set.empty
          ObjectRef.RandomCardInGraveyard _ -> Set.empty
          -- Randomness's pick among many, a chosen card's reason.
          ObjectRef.OneAmong _ _ -> Set.empty
          ObjectRef.ChosenPermanents _ -> Set.empty
          ObjectRef.AttachedToBound _ -> Set.empty
          -- The object may be in any zone by now.
          ObjectRef.AttackedBy _ -> Set.empty
          ObjectRef.HostOfBound _ -> Set.empty
          ObjectRef.LastDamagerController _ -> Set.empty
          ObjectRef.DamageSourcesThisTurn _ -> Set.empty
          ObjectRef.FromAnywhere _ -> Set.empty
          -- Objects the granting resolution named, never the holder itself.
          ObjectRef.AtGrant _ -> Set.empty
          ObjectRef.Specific _ -> Set.empty
          -- CR 608.2f's one action on several objects moves the object it's on when
          -- any member names it: Sandman, Shifting Scoundrel's "return this card and
          -- target land card from your graveyard".
          ObjectRef.AllOf refs -> if Foldable.any namesItself refs then foldMap Set.singleton origin else Set.empty
        Effect.DealDamage (DealDamage.MkDealDamage {}) -> Set.empty
        Effect.Fight {} -> Set.empty
        Effect.ModifyTarget {} -> Set.empty
        Effect.ChangeText {} -> Set.empty
        Effect.AddMana _ -> Set.empty
        Effect.Firebend _ -> Set.empty
        Effect.ActivateManaAbilities {} -> Set.empty
        Effect.MoveMana {} -> Set.empty
        Effect.Search {} -> Set.empty
        Effect.ExileAllGraveyards -> Set.empty
        Effect.Proliferate _ -> Set.empty
        Effect.Rethrow -> Set.empty
        Effect.RerollStoredResults _ -> Set.empty
        Effect.ChooseCardName _ -> Set.empty
        Effect.ChooseQuality _ -> Set.empty
        Effect.FromOutsideTheGame _ -> Set.empty
        -- CR 608.2n: the spell exiles ITSELF, so this says nothing about where an
        -- ability functions -- and no ability can print it at all.
        Effect.ExileThisSpell -> Set.empty
        Effect.Bolster _ -> Set.empty
        Effect.Adapt _ -> Set.empty
        Effect.Amass _ -> Set.empty
        Effect.Blight _ -> Set.empty
        Effect.Earthbend _ -> Set.empty
        Effect.Airbend _ -> Set.empty
        Effect.Assimilate _ -> Set.empty
        Effect.TemptWithTheRing -> Set.empty
        Effect.OpenAttraction -> Set.empty
        Effect.RollToVisit -> Set.empty
        Effect.Planeswalk {} -> Set.empty
        Effect.ChaosEnsues {} -> Set.empty
        Effect.RollPlanarDie -> Set.empty
        Effect.Abandon -> Set.empty
        Effect.SetInMotion _ -> Set.empty
        Effect.ClaimPrize -> Set.empty
        Effect.Forage -> Set.empty
        Effect.Populate _ -> Set.empty
        Effect.TimeTravel -> Set.empty
        Effect.Recruit -> Set.empty
        Effect.Discover _ -> Set.empty
        Effect.Learn -> Set.empty
        Effect.Cloak {} -> Set.empty
        Effect.ManifestDread {} -> Set.empty
        Effect.Venture {} -> Set.empty
        Effect.ExileHandThenDraw -> Set.empty
        Effect.Note {} -> Set.empty
        Effect.PlayerSacrifices {} -> Set.empty
        Effect.Vote {} -> Set.empty
        Effect.Bid {} -> Set.empty
        Effect.RestartGame _ -> Set.empty
        Effect.ControlPlayerNext _ -> Set.empty
        Effect.ControlPlayerThisResolution _ -> Set.empty
        Effect.Destroy {} -> Set.empty
        Effect.Sacrifice _ -> Set.empty
        Effect.TurnFaceDown _ -> Set.empty
        Effect.TurnFaceUp _ -> Set.empty
        Effect.RemoveFromCombat _ -> Set.empty
        Effect.BlockAttacker _ -> Set.empty
        Effect.ReselectAttack _ -> Set.empty
        Effect.JoinAttack _ -> Set.empty
        Effect.BecomesBlocked _ -> Set.empty
        Effect.SwitchBlockers _ -> Set.empty
        Effect.ExchangeBlocks _ -> Set.empty
        Effect.Draw {} -> Set.empty
        Effect.Mill {} -> Set.empty
        Effect.Reveal {} -> Set.empty
        Effect.LookAt {} -> Set.empty
        Effect.Arrange {} -> Set.empty
        Effect.Scry {} -> Set.empty
        Effect.Surveil {} -> Set.empty
        Effect.Fateseal {} -> Set.empty
        Effect.Clash {} -> Set.empty
        Effect.AsYouCascade {} -> Set.empty
        Effect.Explore {} -> Set.empty
        Effect.Assemble {} -> Set.empty
        Effect.Reassemble {} -> Set.empty
        Effect.Crank -> Set.empty
        Effect.Connive {} -> Set.empty
        Effect.Discard {} -> Set.empty
        Effect.LoseLife {} -> Set.empty
        Effect.GainLife {} -> Set.empty
        Effect.ExchangeLifeTotals _ -> Set.empty
        Effect.ExchangeValues _ -> Set.empty
        Effect.ExchangeZones _ -> Set.empty
        -- CR 113.6m's zone is the battlefield, which CR 113.6 already makes a
        -- permanent's abilities' zone.
        Effect.ExchangeCardZones _ -> Set.empty
        Effect.SetLifeTotal {} -> Set.empty
        Effect.LoseGame {} -> Set.empty
        Effect.WinGame {} -> Set.empty
        Effect.ResetCommanderTax {} -> Set.empty
        Effect.DrawGame {} -> Set.empty
        Effect.ReverseTurnOrder {} -> Set.empty
        Effect.RedistributeLifeTotals -> Set.empty
        Effect.IncreaseSpeed {} -> Set.empty
        Effect.DecreaseSpeed {} -> Set.empty
        Effect.Create {} -> Set.empty
        Effect.Conjure {} -> Set.empty
        Effect.CreateCopy {} -> Set.empty
        -- CR 707.4 changes a permanent's copiable values while it stays on the
        -- battlefield, so nothing leaves a zone and this functions from none.
        Effect.BecomeCopy {} -> Set.empty
        -- CR 707.10 mints a new object onto the stack; nothing the ability is on
        -- moves out of a zone. A carrier moves another card, Ertai's Meddling's
        -- exiled spell, and no card in data/cards/ names its own.
        Effect.CopyStackObject {} -> Set.empty
        Effect.SetX {} -> Set.empty
        Effect.Replace {} -> Set.empty
        Effect.SkipPhase {} -> Set.empty
        -- CR 615.5's rider is not descended into, and the answer stands: the rider
        -- does not run as an effect of this ability at all, but from
        -- Parun.Engine.Resolve.Effect.runPreventionRider against the effect's own source, so
        -- nothing it does can be this ability moving "the object it's on".
        Effect.PreventNextDamage {} -> Set.empty
        Effect.LaterPayment {} -> Set.empty
        Effect.PreventAllDamage {} -> Set.empty
        Effect.NextDamageInstance {} -> Set.empty
        Effect.RedirectDamage {} -> Set.empty
        Effect.Counter {} -> Set.empty
        Effect.PutCounters {} -> Set.empty
        Effect.Divide {} -> Set.empty
        Effect.PutCountersFrom {} -> Set.empty
        Effect.PutCounterOfEachKind {} -> Set.empty
        Effect.RemoveCounters {} -> Set.empty
        Effect.RemoveCountersAmong {} -> Set.empty
        Effect.MoveCounters {} -> Set.empty
        Effect.GainPlayerCounters {} -> Set.empty
        Effect.RemovePlayerCounters {} -> Set.empty
        Effect.PayAny _ -> Set.empty
        Effect.ChooseNumber _ -> Set.empty
        Effect.BindAmount _ -> Set.empty
        Effect.BindPlayers _ -> Set.empty
        Effect.BindObjects _ -> Set.empty
        Effect.BindLeaders _ -> Set.empty
        Effect.Tap _ -> Set.empty
        Effect.Untap _ -> Set.empty
        Effect.Unattach _ -> Set.empty
        Effect.Detain _ -> Set.empty
        Effect.Goad _ -> Set.empty
        Effect.Pair _ -> Set.empty
        Effect.GrantLookAtExiled _ -> Set.empty
        Effect.MakePlotted _ -> Set.empty
        Effect.PromoteToCommander _ -> Set.empty
        Effect.MakeForetold _ -> Set.empty
        Effect.MakeWarped _ -> Set.empty
        Effect.DoesNotUntapNext _ -> Set.empty
        Effect.ReturnDuringNextUntap _ -> Set.empty
        Effect.Transform _ -> Set.empty
        Effect.Convert _ -> Set.empty
        Effect.Flip _ -> Set.empty
        -- CR 113.6m asks which zone an ability functions FROM by where the object it is
        -- on moves. A meld moves the cards the ability NAMED, and the melding ability's
        -- own source is one of them only because an earlier instruction exiled it --
        -- that instruction is the move, and this one puts cards onto the battlefield
        -- from wherever they already are.
        Effect.Meld {} -> Set.empty
        Effect.PhaseOut _ -> Set.empty
        Effect.AddPhases _ -> Set.empty
        Effect.AddStep _ -> Set.empty
        Effect.EndTurn -> Set.empty
        Effect.EndCombatPhase -> Set.empty
        Effect.GainControl (GainControl.MkGainControl {}) -> Set.empty
        Effect.ExchangeControl _ -> Set.empty
        -- CR 113.6m's final sentence. Without this Prized Amalgam would
        -- function on the battlefield, where it can never do its work.
        --
        -- ONE LEVEL: the delayed ability's own effects are walked with NO map,
        -- so a delayed ability that arms a second one contributes nothing. The
        -- rule names the created ability's effect and not what that in turn
        -- creates, and the missing map also makes this walk terminate on a card
        -- that arms itself.
        --
        -- Empty for a name neither a face nor rule 702 declares, which
        -- Parun.CardSpec's D4 dataflow lint rejects.
        Effect.ArmDelayedTrigger arm ->
          case delayed of
            Nothing -> Set.empty
            Just named -> case Foldable.asum [Game.carriedDelayedAbility arm, Map.lookup (ArmDelayedTrigger.name arm) named] of
              Nothing -> Set.empty
              Just ability -> foldMap (zonesFunctionedAgainst itself Nothing) (Modal.allEffects (TriggeredAbility.modal ability))
        Effect.AffectPlayers {} -> Set.empty
        Effect.RequireBlock {} -> Set.empty
        Effect.Prohibit {} -> Set.empty
        Effect.ForbidAttack {} -> Set.empty
        Effect.ForbidBeingBlocked {} -> Set.empty
        Effect.WaiveRule {} -> Set.empty
        Effect.RequireAttack {} -> Set.empty
        Effect.CreateEmblem {} -> Set.empty
        Effect.BecomeMonarch {} -> Set.empty
        Effect.TakeTheInitiative {} -> Set.empty
        Effect.Designate (Designate.MkDesignate {}) -> Set.empty
        Effect.SetClassLevel (SetClassLevel.MkSetClassLevel _ _) -> Set.empty
        Effect.Undesignate _ -> Set.empty
        Effect.SetHalfLocked (SetHalfLocked.MkSetHalfLocked {}) -> Set.empty
        Effect.CounterAndMark _ -> Set.empty
        Effect.BecomeProtector _ -> Set.empty
        Effect.Mentor _ -> Set.empty
        Effect.Exploit -> Set.empty
        Effect.GiveGift -> Set.empty
        Effect.ItBecomes _ -> Set.empty
        Effect.ExileHaunting {} -> Set.empty
        Effect.Attach _ -> Set.empty
        Effect.AttachAsThoughCreature _ -> Set.empty
        Effect.AttachTarget {} -> Set.empty
        Effect.AttachTargetToEach {} -> Set.empty
        Effect.AttachBound {} -> Set.empty
        Effect.AttachAll {} -> Set.empty
        Effect.PlaySubgame _ -> Set.empty
        Effect.ChoosePlayer _ -> Set.empty
        Effect.ChoosePlayerAtRandom _ -> Set.empty
        Effect.ChooseDamageSource _ -> Set.empty
        Effect.ChooseCastSpell _ -> Set.empty
        Effect.ChoosePermanents _ -> Set.empty
        Effect.ChooseGroup _ -> Set.empty
        Effect.RollDie {} -> Set.empty
        Effect.FlipCoin {} -> Set.empty
        Effect.Guess {} -> Set.empty
        Effect.TakeExtraTurn {} -> Set.empty
        Effect.ShuffleIntoLibrary {} -> Set.empty
        Effect.Ante {} -> Set.empty
        Effect.PutSticker {} -> Set.empty
        Effect.SetOwner {} -> Set.empty
        Effect.ExchangeOwnership {} -> Set.empty
        Effect.Shuffle {} -> Set.empty
        Effect.OfferCast {} -> Set.empty
        Effect.OfferNamedCopy {} -> Set.empty
        Effect.OfferNotedCopy {} -> Set.empty
        -- CR 113.6m names a zone an ability FUNCTIONS in by moving its own object out
        -- of it. This opcode moves nothing -- it writes a permission onto objects an
        -- earlier effect already placed -- so it names no zone.
        Effect.GrantPlayFromExile {} -> Set.empty
        Effect.GrantCopyCast {} -> Set.empty
        -- Descended into, unlike CR 615.5's rider above: rule 608.2f's body runs as
        -- part of THIS effect, so a move it states is a move this ability's effect
        -- states, and CR 113.6m reads it. The loop's own reference names the members
        -- and is never "the object it's on", so only the body can answer at all. No
        -- card in the pool writes such a body.
        Effect.ForEach loop -> foldMap (zonesFunctionedAgainst itself delayed) (Children.loopBodies loop)
        Effect.ForEachNumber (ForEachNumber.MkForEachNumber _ _ body _ _) -> foldMap (zonesFunctionedAgainst itself delayed) body
        Effect.Repeat (Repeat.MkRepeat _ body ifDone _ _ ifAgain _ _) -> foldMap (zonesFunctionedAgainst itself delayed) (body <> ifDone <> ifAgain)
        Effect.RepeatIf (RepeatIf.MkRepeatIf process _ ifHolds _) -> foldMap (zonesFunctionedAgainst itself delayed) (process <> ifHolds)
        Effect.Heal _ -> Set.empty
        Effect.ChooseNewTargets _ -> Set.empty
        Effect.ChangeTargets _ -> Set.empty
