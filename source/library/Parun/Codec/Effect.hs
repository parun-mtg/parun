{-# LANGUAGE Safe #-}

-- | Where the effect knot is tied. The card codec is a PARAMETER, so this
-- module names no concrete card type; Parun.Codec.Card passes its own codec
-- in.
--
-- RECURSIVE wherever a payload holds effects, naming 'codec' inside its own
-- definition. Terminates because 'Arm.tagged' reaches WHNF without forcing its
-- arm list, and 'Define.define' registers the type's name before running the
-- schema body.
--
-- Casing on an effect's identity here is open-half machinery, not the rules
-- core.
module Parun.Codec.Effect where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.ActivateManaAbilities as ActivateManaAbilities
import qualified Parun.Codec.ActivateWithoutPaying as ActivateWithoutPaying
import qualified Parun.Codec.AddPhases as AddPhases
import qualified Parun.Codec.AffectPlayers as AffectPlayers
import qualified Parun.Codec.Amass as Amass
import qualified Parun.Codec.AnotherCounter as AnotherCounter
import qualified Parun.Codec.Ante as Ante
import qualified Parun.Codec.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Codec.Arrange as Arrange
import qualified Parun.Codec.AttachAll as AttachAll
import qualified Parun.Codec.AttachBound as AttachBound
import qualified Parun.Codec.AttachTarget as AttachTarget
import qualified Parun.Codec.BecomeCopy as BecomeCopy
import qualified Parun.Codec.BecomesBlocked as BecomesBlocked
import qualified Parun.Codec.Bid as Bid
import qualified Parun.Codec.BindAmount as BindAmount
import qualified Parun.Codec.BindLeaders as BindLeaders
import qualified Parun.Codec.BindObjects as BindObjects
import qualified Parun.Codec.BindPlayers as BindPlayers
import qualified Parun.Codec.Blight as Blight
import qualified Parun.Codec.Bolster as Bolster
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.CastOffer as CastOffer
import qualified Parun.Codec.ChangeCommander as ChangeCommander
import qualified Parun.Codec.ChangeTargets as ChangeTargets
import qualified Parun.Codec.ChangeText as ChangeText
import qualified Parun.Codec.ChooseCardName as ChooseCardName
import qualified Parun.Codec.ChooseCastSpell as ChooseCastSpell
import qualified Parun.Codec.ChooseCounterKind as ChooseCounterKind
import qualified Parun.Codec.ChooseDamageSource as ChooseDamageSource
import qualified Parun.Codec.ChooseGroup as ChooseGroup
import qualified Parun.Codec.ChooseNewTargets as ChooseNewTargets
import qualified Parun.Codec.ChooseNumber as ChooseNumber
import qualified Parun.Codec.ChoosePermanents as ChoosePermanents
import qualified Parun.Codec.ChoosePlayer as ChoosePlayer
import qualified Parun.Codec.ChoosePlayerAtRandom as ChoosePlayerAtRandom
import qualified Parun.Codec.ChooseQuality as ChooseQuality
import qualified Parun.Codec.Clash as Clash
import qualified Parun.Codec.Cloak as Cloak
import qualified Parun.Codec.Combine as Combine
import qualified Parun.Codec.Conjure as Conjure
import qualified Parun.Codec.Connive as Connive
import qualified Parun.Codec.ControlPlayer as ControlPlayer
import qualified Parun.Codec.ControlPlayerNext as ControlPlayerNext
import qualified Parun.Codec.ControlSides as ControlSides
import qualified Parun.Codec.CopyStackObject as CopyStackObject
import qualified Parun.Codec.Counter as Counter
import qualified Parun.Codec.Create as Create
import qualified Parun.Codec.CreateCopy as CreateCopy
import qualified Parun.Codec.CreateEmblem as CreateEmblem
import qualified Parun.Codec.Crown as Crown
import qualified Parun.Codec.Crowned as Crowned
import qualified Parun.Codec.Daytime as Daytime
import qualified Parun.Codec.DealDamage as DealDamage
import qualified Parun.Codec.Designate as Designate
import qualified Parun.Codec.Destroy as Destroy
import qualified Parun.Codec.Discard as Discard
import qualified Parun.Codec.Discover as Discover
import qualified Parun.Codec.Divide as Divide
import qualified Parun.Codec.DoesNotUntapNext as DoesNotUntapNext
import qualified Parun.Codec.Draw as Draw
import qualified Parun.Codec.Earthbend as Earthbend
import qualified Parun.Codec.ExchangeBlocks as ExchangeBlocks
import qualified Parun.Codec.ExchangeCardZones as ExchangeCardZones
import qualified Parun.Codec.ExchangeOwnership as ExchangeOwnership
import qualified Parun.Codec.ExchangeValues as ExchangeValues
import qualified Parun.Codec.ExchangeZones as ExchangeZones
import qualified Parun.Codec.ExileHaunting as ExileHaunting
import qualified Parun.Codec.Fight as Fight
import qualified Parun.Codec.FlipCoin as FlipCoin
import qualified Parun.Codec.ForEach as ForEach
import qualified Parun.Codec.ForEachNumber as ForEachNumber
import qualified Parun.Codec.ForbidAttack as ForbidAttack
import qualified Parun.Codec.ForbidBeingBlocked as ForbidBeingBlocked
import qualified Parun.Codec.FromOutsideTheGame as FromOutsideTheGame
import qualified Parun.Codec.GainControl as GainControl
import qualified Parun.Codec.GiveFromOutsideTheGame as GiveFromOutsideTheGame
import qualified Parun.Codec.GrantCopyCast as GrantCopyCast
import qualified Parun.Codec.GrantLookAtExiled as GrantLookAtExiled
import qualified Parun.Codec.GrantPlayFromExile as GrantPlayFromExile
import qualified Parun.Codec.Guess as Guess
import qualified Parun.Codec.InitiativeTarget as InitiativeTarget
import qualified Parun.Codec.JoinAttack as JoinAttack
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.LaterPayment as LaterPayment
import qualified Parun.Codec.LifeExchange as LifeExchange
import qualified Parun.Codec.LifeLoss as LifeLoss
import qualified Parun.Codec.LookAt as LookAt
import qualified Parun.Codec.MakeForetold as MakeForetold
import qualified Parun.Codec.ManaAddition as ManaAddition
import qualified Parun.Codec.ManifestDread as ManifestDread
import qualified Parun.Codec.MarkTracker as MarkTracker
import qualified Parun.Codec.Meld as Meld
import qualified Parun.Codec.Mill as Mill
import qualified Parun.Codec.ModifyTarget as ModifyTarget
import qualified Parun.Codec.MonarchTarget as MonarchTarget
import qualified Parun.Codec.MoveCounters as MoveCounters
import qualified Parun.Codec.MoveMana as MoveMana
import qualified Parun.Codec.MoveToZone as MoveToZone
import qualified Parun.Codec.NextDamageInstance as NextDamageInstance
import qualified Parun.Codec.NoteKind as NoteKind
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.OfferCast as OfferCast
import qualified Parun.Codec.OfferNamedCopy as OfferNamedCopy
import qualified Parun.Codec.Pair as Pair
import qualified Parun.Codec.PayAny as PayAny
import qualified Parun.Codec.PermanentActed as PermanentActed
import qualified Parun.Codec.Phase as Phase
import qualified Parun.Codec.PhaseOut as PhaseOut
import qualified Parun.Codec.Planeswalk as Planeswalk
import qualified Parun.Codec.PlaySubgame as PlaySubgame
import qualified Parun.Codec.PlayerCounters as PlayerCounters
import qualified Parun.Codec.PlayerQuantity as PlayerQuantity
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.PlayerSacrifices as PlayerSacrifices
import qualified Parun.Codec.PreventAllDamage as PreventAllDamage
import qualified Parun.Codec.PreventNextDamage as PreventNextDamage
import qualified Parun.Codec.Prohibit as Prohibit
import qualified Parun.Codec.PutCounterOfEachKind as PutCounterOfEachKind
import qualified Parun.Codec.PutCounters as PutCounters
import qualified Parun.Codec.PutCountersFrom as PutCountersFrom
import qualified Parun.Codec.PutSticker as PutSticker
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.RedirectDamage as RedirectDamage
import qualified Parun.Codec.RemoveCommanderDamage as RemoveCommanderDamage
import qualified Parun.Codec.RemoveCounters as RemoveCounters
import qualified Parun.Codec.RemoveCountersAmong as RemoveCountersAmong
import qualified Parun.Codec.RemoveFromCombat as RemoveFromCombat
import qualified Parun.Codec.RemoveFromGame as RemoveFromGame
import qualified Parun.Codec.RemovePlayerCounters as RemovePlayerCounters
import qualified Parun.Codec.Repeat as Repeat
import qualified Parun.Codec.RepeatIf as RepeatIf
import qualified Parun.Codec.Replace as Replace
import qualified Parun.Codec.RequireAttack as RequireAttack
import qualified Parun.Codec.RequireBlock as RequireBlock
import qualified Parun.Codec.ReselectAttack as ReselectAttack
import qualified Parun.Codec.Reveal as Reveal
import qualified Parun.Codec.RollDie as RollDie
import qualified Parun.Codec.SacrificeEffect as SacrificeEffect
import qualified Parun.Codec.Search as Search
import qualified Parun.Codec.SetClassLevel as SetClassLevel
import qualified Parun.Codec.SetHalfLocked as SetHalfLocked
import qualified Parun.Codec.SetOwner as SetOwner
import qualified Parun.Codec.SetX as SetX
import qualified Parun.Codec.ShuffleIntoLibrary as ShuffleIntoLibrary
import qualified Parun.Codec.SkipPhase as SkipPhase
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.Codec.SpecializeInto as SpecializeInto
import qualified Parun.Codec.SpeedDecrease as SpeedDecrease
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.Codec.Surveil as Surveil
import qualified Parun.Codec.TakeExtraTurn as TakeExtraTurn
import qualified Parun.Codec.Tap as Tap
import qualified Parun.Codec.Transform as Transform
import qualified Parun.Codec.TriggerAbilityOf as TriggerAbilityOf
import qualified Parun.Codec.TurnFaceDown as TurnFaceDown
import qualified Parun.Codec.Undesignate as Undesignate
import qualified Parun.Codec.Untap as Untap
import qualified Parun.Codec.Vote as Vote
import qualified Parun.Codec.WaiveRule as WaiveRule
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Crown as Crown.Type
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Transform as Transform.Type
import qualified Parun.Types.Untap as Untap.Type

-- Exhaustive, not over Parun.Engine.Children: the codec is an interpreter, every constructor an arm of its own.
codec :: (Typeable.Typeable card, Eq card, Typeable.Typeable ability, Eq ability) => Codec.Codec card -> Codec.Codec ability -> Codec.Codec (Effect.Effect card ability)
codec cardCodec abilityCodec =
  let createCodec = Create.codec cardCodec abilityCodec
      conjureCodec = Conjure.codec cardCodec
      meldCodec = Meld.codec cardCodec abilityCodec
      replaceCodec = Replace.codec cardCodec abilityCodec (codec cardCodec abilityCodec)
      preventCodec = PreventNextDamage.codec (codec cardCodec abilityCodec)
      laterPaymentCodec = LaterPayment.codec (codec cardCodec abilityCodec)
      preventAllCodec = PreventAllDamage.codec (codec cardCodec abilityCodec)
      preventInstanceCodec = NextDamageInstance.codec (codec cardCodec abilityCodec)
      forEachCodec = ForEach.codec (codec cardCodec abilityCodec)
      forEachNumberCodec = ForEachNumber.codec (codec cardCodec abilityCodec)
      repeatCodec = Repeat.codec (codec cardCodec abilityCodec)
      repeatIfCodec = RepeatIf.codec (codec cardCodec abilityCodec)
      goad =
        Fields.object $
          (,)
            <$> Fields.required "ref" ObjectRef.codec fst
            <*> Fields.defaulted "goaded" Nothing (Common.maybe SlotName.codec) snd
   in Arm.tagged
        tagOf
        [ Arm.payload "DealDamage" DealDamage.codec Effect.DealDamage (\x -> case x of Effect.DealDamage y -> Just y; _ -> Nothing),
          Arm.payload "ModifyTarget" (ModifyTarget.codec abilityCodec) Effect.ModifyTarget (\x -> case x of Effect.ModifyTarget y -> Just y; _ -> Nothing),
          Arm.payload "ChangeText" ChangeText.codec Effect.ChangeText (\x -> case x of Effect.ChangeText y -> Just y; _ -> Nothing),
          Arm.payload "AddMana" ManaAddition.codec Effect.AddMana (\x -> case x of Effect.AddMana y -> Just y; _ -> Nothing),
          Arm.payload "ActivateManaAbilities" ActivateManaAbilities.codec Effect.ActivateManaAbilities (\x -> case x of Effect.ActivateManaAbilities y -> Just y; _ -> Nothing),
          Arm.payload "ActivateWithoutPaying" ActivateWithoutPaying.codec Effect.ActivateWithoutPaying (\x -> case x of Effect.ActivateWithoutPaying y -> Just y; _ -> Nothing),
          Arm.payload "MoveMana" MoveMana.codec Effect.MoveMana (\x -> case x of Effect.MoveMana y -> Just y; _ -> Nothing),
          Arm.payload "Search" Search.codec Effect.Search (\x -> case x of Effect.Search y -> Just y; _ -> Nothing),
          Arm.nullary "ExileAllGraveyards" Effect.ExileAllGraveyards,
          Arm.optionalPayload "Proliferate" AnotherCounter.codec Effect.Proliferate (\x -> case x of Effect.Proliferate y -> Just y; _ -> Nothing),
          Arm.nullary "Rethrow" Effect.Rethrow,
          Arm.payload "RerollStoredResults" SlotName.codec Effect.RerollStoredResults (\x -> case x of Effect.RerollStoredResults y -> Just y; _ -> Nothing),
          Arm.payload "ChooseCardName" ChooseCardName.codec Effect.ChooseCardName (\x -> case x of Effect.ChooseCardName y -> Just y; _ -> Nothing),
          Arm.payload "ChooseQuality" ChooseQuality.codec Effect.ChooseQuality (\x -> case x of Effect.ChooseQuality y -> Just y; _ -> Nothing),
          Arm.payload "FromOutsideTheGame" (FromOutsideTheGame.codec Keyword.codec) Effect.FromOutsideTheGame (\x -> case x of Effect.FromOutsideTheGame y -> Just y; _ -> Nothing),
          Arm.nullary "ExileThisSpell" Effect.ExileThisSpell,
          Arm.payload "Bolster" Bolster.codec Effect.Bolster (\x -> case x of Effect.Bolster y -> Just y; _ -> Nothing),
          Arm.payload "Adapt" Quantity.codec Effect.Adapt (\x -> case x of Effect.Adapt y -> Just y; _ -> Nothing),
          Arm.payload "Amass" Amass.codec Effect.Amass (\x -> case x of Effect.Amass y -> Just y; _ -> Nothing),
          Arm.payload "Blight" Blight.codec Effect.Blight (\x -> case x of Effect.Blight y -> Just y; _ -> Nothing),
          Arm.nullary "TemptWithTheRing" Effect.TemptWithTheRing,
          Arm.nullary "OpenAttraction" Effect.OpenAttraction,
          Arm.nullary "RollToVisit" Effect.RollToVisit,
          Arm.payload "Assemble" (Common.maybe ObjectRef.codec) Effect.Assemble (\x -> case x of Effect.Assemble y -> Just y; _ -> Nothing),
          Arm.payload "Reassemble" ObjectRef.codec Effect.Reassemble (\x -> case x of Effect.Reassemble y -> Just y; _ -> Nothing),
          Arm.nullary "Crank" Effect.Crank,
          Arm.payload "Planeswalk" Planeswalk.codec Effect.Planeswalk (\x -> case x of Effect.Planeswalk y -> Just y; _ -> Nothing),
          Arm.nullary "RollPlanarDie" Effect.RollPlanarDie,
          Arm.optionalPayload "ChaosEnsues" ObjectRef.codec Effect.ChaosEnsues (\x -> case x of Effect.ChaosEnsues y -> Just y; _ -> Nothing),
          Arm.nullary "Abandon" Effect.Abandon,
          Arm.nullary "ResetModes" Effect.ResetModes,
          Arm.payload "SetInMotion" ObjectRef.codec Effect.SetInMotion (\x -> case x of Effect.SetInMotion y -> Just y; _ -> Nothing),
          Arm.nullary "ClaimPrize" Effect.ClaimPrize,
          Arm.nullary "Forage" Effect.Forage,
          Arm.optionalPayload "Populate" SlotName.codec Effect.Populate (\x -> case x of Effect.Populate y -> Just y; _ -> Nothing),
          Arm.nullary "TimeTravel" Effect.TimeTravel,
          Arm.nullary "HoldTurnEffect" Effect.HoldTurnEffect,
          Arm.nullary "Recruit" Effect.Recruit,
          Arm.payload "Discover" Discover.codec Effect.Discover (\x -> case x of Effect.Discover y -> Just y; _ -> Nothing),
          Arm.nullary "Learn" Effect.Learn,
          Arm.payload "Cloak" Cloak.codec Effect.Cloak (\x -> case x of Effect.Cloak y -> Just y; _ -> Nothing),
          Arm.payload "ManifestDread" ManifestDread.codec Effect.ManifestDread (\x -> case x of Effect.ManifestDread y -> Just y; _ -> Nothing),
          Arm.optionalPayload "Venture" Subtype.codec Effect.Venture (\x -> case x of Effect.Venture y -> Just y; _ -> Nothing),
          Arm.nullary "ExileHandThenDraw" Effect.ExileHandThenDraw,
          Arm.payload "Note" NoteKind.codec Effect.Note (\x -> case x of Effect.Note y -> Just y; _ -> Nothing),
          Arm.payload "MarkTracker" MarkTracker.codec Effect.MarkTracker (\x -> case x of Effect.MarkTracker y -> Just y; _ -> Nothing),
          Arm.payload "PlayerSacrifices" PlayerSacrifices.codec Effect.PlayerSacrifices (\x -> case x of Effect.PlayerSacrifices y -> Just y; _ -> Nothing),
          Arm.payload "Vote" Vote.codec Effect.Vote (\x -> case x of Effect.Vote y -> Just y; _ -> Nothing),
          Arm.payload "Bid" Bid.codec Effect.Bid (\x -> case x of Effect.Bid y -> Just y; _ -> Nothing),
          Arm.optionalPayload "RestartGame" ObjectRef.codec Effect.RestartGame (\x -> case x of Effect.RestartGame y -> Just y; _ -> Nothing),
          Arm.payload "ControlPlayerNext" ControlPlayerNext.codec Effect.ControlPlayerNext (\x -> case x of Effect.ControlPlayerNext y -> Just y; _ -> Nothing),
          Arm.payload "ControlPlayerThisResolution" ControlPlayer.codec Effect.ControlPlayerThisResolution (\x -> case x of Effect.ControlPlayerThisResolution y -> Just y; _ -> Nothing),
          Arm.payload "Destroy" Destroy.codec Effect.Destroy (\x -> case x of Effect.Destroy y -> Just y; _ -> Nothing),
          Arm.payload "Fight" Fight.codec Effect.Fight (\x -> case x of Effect.Fight y -> Just y; _ -> Nothing),
          Arm.payload "Sacrifice" SacrificeEffect.codec Effect.Sacrifice (\x -> case x of Effect.Sacrifice y -> Just y; _ -> Nothing),
          Arm.payload "TurnFaceDown" (TurnFaceDown.codec abilityCodec) Effect.TurnFaceDown (\x -> case x of Effect.TurnFaceDown y -> Just y; _ -> Nothing),
          Arm.payload "TurnFaceUp" ObjectRef.codec Effect.TurnFaceUp (\x -> case x of Effect.TurnFaceUp y -> Just y; _ -> Nothing),
          Arm.payload "RemoveFromCombat" RemoveFromCombat.codec Effect.RemoveFromCombat (\x -> case x of Effect.RemoveFromCombat y -> Just y; _ -> Nothing),
          Arm.payload "BecomesBlocked" BecomesBlocked.codec Effect.BecomesBlocked (\x -> case x of Effect.BecomesBlocked y -> Just y; _ -> Nothing),
          Arm.payload "BlockAttacker" ObjectRef.codec Effect.BlockAttacker (\x -> case x of Effect.BlockAttacker y -> Just y; _ -> Nothing),
          Arm.payload "ReselectAttack" ReselectAttack.codec Effect.ReselectAttack (\x -> case x of Effect.ReselectAttack y -> Just y; _ -> Nothing),
          Arm.payload "JoinAttack" JoinAttack.codec Effect.JoinAttack (\x -> case x of Effect.JoinAttack y -> Just y; _ -> Nothing),
          Arm.payload "SwitchBlockers" SlotName.codec Effect.SwitchBlockers (\x -> case x of Effect.SwitchBlockers y -> Just y; _ -> Nothing),
          Arm.payload "ExchangeBlocks" ExchangeBlocks.codec Effect.ExchangeBlocks (\x -> case x of Effect.ExchangeBlocks y -> Just y; _ -> Nothing),
          Arm.payload "Counter" Counter.codec Effect.Counter (\x -> case x of Effect.Counter y -> Just y; _ -> Nothing),
          Arm.payload "MoveToZone" (MoveToZone.codec abilityCodec) Effect.MoveToZone (\x -> case x of Effect.MoveToZone y -> Just y; _ -> Nothing),
          Arm.payload "Draw" Draw.codec Effect.Draw (\x -> case x of Effect.Draw y -> Just y; _ -> Nothing),
          Arm.payload "Reveal" Reveal.codec Effect.Reveal (\x -> case x of Effect.Reveal y -> Just y; _ -> Nothing),
          Arm.payload "LookAt" LookAt.codec Effect.LookAt (\x -> case x of Effect.LookAt y -> Just y; _ -> Nothing),
          Arm.payload "Scry" PlayerQuantity.codec Effect.Scry (\x -> case x of Effect.Scry y -> Just y; _ -> Nothing),
          Arm.payload "Surveil" Surveil.codec Effect.Surveil (\x -> case x of Effect.Surveil y -> Just y; _ -> Nothing),
          Arm.payload "Fateseal" PlayerQuantity.codec Effect.Fateseal (\x -> case x of Effect.Fateseal y -> Just y; _ -> Nothing),
          Arm.payload "Clash" Clash.codec Effect.Clash (\x -> case x of Effect.Clash y -> Just y; _ -> Nothing),
          Arm.payload "AsYouCascade" SlotName.codec Effect.AsYouCascade (\x -> case x of Effect.AsYouCascade y -> Just y; _ -> Nothing),
          Arm.payload "Explore" ObjectRef.codec Effect.Explore (\x -> case x of Effect.Explore y -> Just y; _ -> Nothing),
          Arm.payload "Arrange" Arrange.codec Effect.Arrange (\x -> case x of Effect.Arrange y -> Just y; _ -> Nothing),
          Arm.payload "Connive" Connive.codec Effect.Connive (\x -> case x of Effect.Connive y -> Just y; _ -> Nothing),
          Arm.payload "SetX" SetX.codec Effect.SetX (\x -> case x of Effect.SetX y -> Just y; _ -> Nothing),
          Arm.payload "Mill" Mill.codec Effect.Mill (\x -> case x of Effect.Mill y -> Just y; _ -> Nothing),
          Arm.payload "Discard" Discard.codec Effect.Discard (\x -> case x of Effect.Discard y -> Just y; _ -> Nothing),
          Arm.payload "LoseLife" LifeLoss.codec Effect.LoseLife (\x -> case x of Effect.LoseLife y -> Just y; _ -> Nothing),
          Arm.payload "GainLife" PlayerQuantity.codec Effect.GainLife (\x -> case x of Effect.GainLife y -> Just y; _ -> Nothing),
          Arm.payload "ExchangeLifeTotals" LifeExchange.codec Effect.ExchangeLifeTotals (\x -> case x of Effect.ExchangeLifeTotals y -> Just y; _ -> Nothing),
          Arm.payload "ExchangeValues" ExchangeValues.codec Effect.ExchangeValues (\x -> case x of Effect.ExchangeValues y -> Just y; _ -> Nothing),
          Arm.payload "ExchangeZones" ExchangeZones.codec Effect.ExchangeZones (\x -> case x of Effect.ExchangeZones y -> Just y; _ -> Nothing),
          Arm.payload "ExchangeCardZones" ExchangeCardZones.codec Effect.ExchangeCardZones (\x -> case x of Effect.ExchangeCardZones y -> Just y; _ -> Nothing),
          Arm.payload "SetLifeTotal" PlayerQuantity.codec Effect.SetLifeTotal (\x -> case x of Effect.SetLifeTotal y -> Just y; _ -> Nothing),
          Arm.payload "LoseGame" PlayerRef.codec Effect.LoseGame (\x -> case x of Effect.LoseGame y -> Just y; _ -> Nothing),
          Arm.payload "WinGame" PlayerRef.codec Effect.WinGame (\x -> case x of Effect.WinGame y -> Just y; _ -> Nothing),
          Arm.payload "ResetCommanderTax" PlayerRef.codec Effect.ResetCommanderTax (\x -> case x of Effect.ResetCommanderTax y -> Just y; _ -> Nothing),
          Arm.payload "BecomeStartingPlayer" PlayerRef.codec Effect.BecomeStartingPlayer (\x -> case x of Effect.BecomeStartingPlayer y -> Just y; _ -> Nothing),
          Arm.payload "RemoveCommanderDamage" RemoveCommanderDamage.codec Effect.RemoveCommanderDamage (\x -> case x of Effect.RemoveCommanderDamage y -> Just y; _ -> Nothing),
          Arm.payload "RemoveFromGame" RemoveFromGame.codec Effect.RemoveFromGame (\x -> case x of Effect.RemoveFromGame y -> Just y; _ -> Nothing),
          Arm.nullary "DrawGame" Effect.DrawGame,
          Arm.nullary "WinnerWinsMatch" Effect.WinnerWinsMatch,
          Arm.nullary "ReverseTurnOrder" Effect.ReverseTurnOrder,
          Arm.nullary "RedistributeLifeTotals" Effect.RedistributeLifeTotals,
          Arm.payload "IncreaseSpeed" PlayerQuantity.codec Effect.IncreaseSpeed (\x -> case x of Effect.IncreaseSpeed y -> Just y; _ -> Nothing),
          Arm.payload "SetCoolness" PlayerQuantity.codec Effect.SetCoolness (\x -> case x of Effect.SetCoolness y -> Just y; _ -> Nothing),
          Arm.payload "DecreaseSpeed" SpeedDecrease.codec Effect.DecreaseSpeed (\x -> case x of Effect.DecreaseSpeed y -> Just y; _ -> Nothing),
          Arm.payload "Create" createCodec Effect.Create (\x -> case x of Effect.Create y -> Just y; _ -> Nothing),
          Arm.payload "Conjure" conjureCodec Effect.Conjure (\x -> case x of Effect.Conjure y -> Just y; _ -> Nothing),
          Arm.payload "CreateCopy" (CreateCopy.codec cardCodec abilityCodec) Effect.CreateCopy (\x -> case x of Effect.CreateCopy y -> Just y; _ -> Nothing),
          Arm.payload "CopyStackObject" (CopyStackObject.codec abilityCodec) Effect.CopyStackObject (\x -> case x of Effect.CopyStackObject y -> Just y; _ -> Nothing),
          Arm.payload "BecomeCopy" (BecomeCopy.codec cardCodec abilityCodec) Effect.BecomeCopy (\x -> case x of Effect.BecomeCopy y -> Just y; _ -> Nothing),
          Arm.payload "Replace" replaceCodec Effect.Replace (\x -> case x of Effect.Replace y -> Just y; _ -> Nothing),
          Arm.payload "SkipPhase" SkipPhase.codec Effect.SkipPhase (\x -> case x of Effect.SkipPhase y -> Just y; _ -> Nothing),
          Arm.payload "PreventNextDamage" preventCodec Effect.PreventNextDamage (\x -> case x of Effect.PreventNextDamage y -> Just y; _ -> Nothing),
          Arm.payload "LaterPayment" laterPaymentCodec Effect.LaterPayment (\x -> case x of Effect.LaterPayment y -> Just y; _ -> Nothing),
          Arm.payload "PreventAllDamage" preventAllCodec Effect.PreventAllDamage (\x -> case x of Effect.PreventAllDamage y -> Just y; _ -> Nothing),
          Arm.payload "NextDamageInstance" preventInstanceCodec Effect.NextDamageInstance (\x -> case x of Effect.NextDamageInstance y -> Just y; _ -> Nothing),
          Arm.payload "RedirectDamage" RedirectDamage.codec Effect.RedirectDamage (\x -> case x of Effect.RedirectDamage y -> Just y; _ -> Nothing),
          Arm.payload "PutCounters" PutCounters.codec Effect.PutCounters (\x -> case x of Effect.PutCounters y -> Just y; _ -> Nothing),
          Arm.payload "Divide" Divide.codec Effect.Divide (\x -> case x of Effect.Divide y -> Just y; _ -> Nothing),
          Arm.payload "MoveCounters" MoveCounters.codec Effect.MoveCounters (\x -> case x of Effect.MoveCounters y -> Just y; _ -> Nothing),
          Arm.payload "PutCountersFrom" PutCountersFrom.codec Effect.PutCountersFrom (\x -> case x of Effect.PutCountersFrom y -> Just y; _ -> Nothing),
          Arm.payload "PutCounterOfEachKind" PutCounterOfEachKind.codec Effect.PutCounterOfEachKind (\x -> case x of Effect.PutCounterOfEachKind y -> Just y; _ -> Nothing),
          Arm.payload "RemoveCounters" RemoveCounters.codec Effect.RemoveCounters (\x -> case x of Effect.RemoveCounters y -> Just y; _ -> Nothing),
          Arm.payload "RemoveCountersAmong" RemoveCountersAmong.codec Effect.RemoveCountersAmong (\x -> case x of Effect.RemoveCountersAmong y -> Just y; _ -> Nothing),
          Arm.payload "GainPlayerCounters" PlayerCounters.codec Effect.GainPlayerCounters (\x -> case x of Effect.GainPlayerCounters y -> Just y; _ -> Nothing),
          Arm.payload "RemovePlayerCounters" RemovePlayerCounters.codec Effect.RemovePlayerCounters (\x -> case x of Effect.RemovePlayerCounters y -> Just y; _ -> Nothing),
          Arm.payload "PayAny" PayAny.codec Effect.PayAny (\x -> case x of Effect.PayAny y -> Just y; _ -> Nothing),
          Arm.payload "ChooseNumber" ChooseNumber.codec Effect.ChooseNumber (\x -> case x of Effect.ChooseNumber y -> Just y; _ -> Nothing),
          Arm.payload "ChooseCounterKind" ChooseCounterKind.codec Effect.ChooseCounterKind (\x -> case x of Effect.ChooseCounterKind y -> Just y; _ -> Nothing),
          Arm.payload "BindAmount" BindAmount.codec Effect.BindAmount (\x -> case x of Effect.BindAmount y -> Just y; _ -> Nothing),
          Arm.payload "BindPlayers" BindPlayers.codec Effect.BindPlayers (\x -> case x of Effect.BindPlayers y -> Just y; _ -> Nothing),
          Arm.payload "BindObjects" BindObjects.codec Effect.BindObjects (\x -> case x of Effect.BindObjects y -> Just y; _ -> Nothing),
          Arm.payload "BindLeaders" BindLeaders.codec Effect.BindLeaders (\x -> case x of Effect.BindLeaders y -> Just y; _ -> Nothing),
          Arm.payload "Tap" Tap.codec Effect.Tap (\x -> case x of Effect.Tap y -> Just y; _ -> Nothing),
          Arm.payload "Untap" ObjectRef.codec (Effect.Untap . Untap.Type.plain) (\x -> case x of Effect.Untap (Untap.Type.MkUntap y Nothing) -> Just y; _ -> Nothing),
          Arm.payload "UntapBy" Untap.codec Effect.Untap (\x -> case x of Effect.Untap y -> Just y; _ -> Nothing),
          Arm.payload "Host" ObjectRef.codec Effect.Host (\x -> case x of Effect.Host y -> Just y; _ -> Nothing),
          Arm.payload "Unattach" ObjectRef.codec Effect.Unattach (\x -> case x of Effect.Unattach y -> Just y; _ -> Nothing),
          Arm.payload "Detain" ObjectRef.codec Effect.Detain (\x -> case x of Effect.Detain y -> Just y; _ -> Nothing),
          Arm.payload "Earthbend" Earthbend.codec Effect.Earthbend (\x -> case x of Effect.Earthbend y -> Just y; _ -> Nothing),
          Arm.payload "Airbend" ObjectRef.codec Effect.Airbend (\x -> case x of Effect.Airbend y -> Just y; _ -> Nothing),
          Arm.payload "Assimilate" ObjectRef.codec Effect.Assimilate (\x -> case x of Effect.Assimilate y -> Just y; _ -> Nothing),
          Arm.payload "ResolveSpell" ObjectRef.codec Effect.ResolveSpell (\x -> case x of Effect.ResolveSpell y -> Just y; _ -> Nothing),
          Arm.payload "Goad" goad (uncurry Effect.Goad) (\x -> case x of Effect.Goad y z -> Just (y, z); _ -> Nothing),
          Arm.payload "TriggerAbilityOf" TriggerAbilityOf.codec Effect.TriggerAbilityOf (\x -> case x of Effect.TriggerAbilityOf y -> Just y; _ -> Nothing),
          Arm.payload "ChooseSides" ObjectRef.codec Effect.ChooseSides (\x -> case x of Effect.ChooseSides y -> Just y; _ -> Nothing),
          Arm.payload "Pair" Pair.codec Effect.Pair (\x -> case x of Effect.Pair y -> Just y; _ -> Nothing),
          Arm.payload "DoesNotUntapNext" DoesNotUntapNext.codec Effect.DoesNotUntapNext (\x -> case x of Effect.DoesNotUntapNext y -> Just y; _ -> Nothing),
          Arm.payload "ReturnDuringNextUntap" ObjectRef.codec Effect.ReturnDuringNextUntap (\x -> case x of Effect.ReturnDuringNextUntap y -> Just y; _ -> Nothing),
          Arm.payload "Transform" ObjectRef.codec (Effect.Transform . Transform.Type.plain) (\x -> case x of Effect.Transform (Transform.Type.MkTransform y Nothing) -> Just y; _ -> Nothing),
          Arm.payload "TransformInto" (Transform.codec cardCodec) Effect.Transform (\x -> case x of Effect.Transform y -> Just y; _ -> Nothing),
          Arm.payload "Convert" ObjectRef.codec Effect.Convert (\x -> case x of Effect.Convert y -> Just y; _ -> Nothing),
          Arm.payload "Flip" ObjectRef.codec Effect.Flip (\x -> case x of Effect.Flip y -> Just y; _ -> Nothing),
          Arm.payload "Meld" meldCodec Effect.Meld (\x -> case x of Effect.Meld y -> Just y; _ -> Nothing),
          Arm.payload "PhaseOut" PhaseOut.codec Effect.PhaseOut (\x -> case x of Effect.PhaseOut y -> Just y; _ -> Nothing),
          Arm.payload "AddPhases" AddPhases.codec Effect.AddPhases (\x -> case x of Effect.AddPhases y -> Just y; _ -> Nothing),
          Arm.payload "AddStep" Phase.codec Effect.AddStep (\x -> case x of Effect.AddStep y -> Just y; _ -> Nothing),
          Arm.nullary "EndTurn" Effect.EndTurn,
          Arm.nullary "EndCombatPhase" Effect.EndCombatPhase,
          Arm.payload "GainControl" GainControl.codec Effect.GainControl (\x -> case x of Effect.GainControl y -> Just y; _ -> Nothing),
          Arm.payload "ExchangeControl" ControlSides.codec Effect.ExchangeControl (\x -> case x of Effect.ExchangeControl y -> Just y; _ -> Nothing),
          Arm.payload "ArmDelayedTrigger" (ArmDelayedTrigger.codec abilityCodec) Effect.ArmDelayedTrigger (\x -> case x of Effect.ArmDelayedTrigger y -> Just y; _ -> Nothing),
          Arm.payload "AffectPlayers" AffectPlayers.codec Effect.AffectPlayers (\x -> case x of Effect.AffectPlayers y -> Just y; _ -> Nothing),
          Arm.payload "RequireBlock" RequireBlock.codec Effect.RequireBlock (\x -> case x of Effect.RequireBlock y -> Just y; _ -> Nothing),
          Arm.payload "RequireAttack" RequireAttack.codec Effect.RequireAttack (\x -> case x of Effect.RequireAttack y -> Just y; _ -> Nothing),
          Arm.payload "Prohibit" Prohibit.codec Effect.Prohibit (\x -> case x of Effect.Prohibit y -> Just y; _ -> Nothing),
          Arm.payload "ForbidAttack" ForbidAttack.codec Effect.ForbidAttack (\x -> case x of Effect.ForbidAttack y -> Just y; _ -> Nothing),
          Arm.payload "ForbidBeingBlocked" ForbidBeingBlocked.codec Effect.ForbidBeingBlocked (\x -> case x of Effect.ForbidBeingBlocked y -> Just y; _ -> Nothing),
          Arm.payload "WaiveRule" WaiveRule.codec Effect.WaiveRule (\x -> case x of Effect.WaiveRule y -> Just y; _ -> Nothing),
          Arm.payload "CreateEmblem" (CreateEmblem.codec cardCodec) Effect.CreateEmblem (\x -> case x of Effect.CreateEmblem y -> Just y; _ -> Nothing),
          Arm.payload "LoseEmblem" ObjectRef.codec Effect.LoseEmblem (\x -> case x of Effect.LoseEmblem y -> Just y; _ -> Nothing),
          Arm.payload "BecomeMonarch" (Crowned.codec Crown.Type.Monarch Crown.codec MonarchTarget.codec) Effect.BecomeMonarch (\x -> case x of Effect.BecomeMonarch y -> Just y; _ -> Nothing),
          Arm.payload "TakeTheInitiative" InitiativeTarget.codec Effect.TakeTheInitiative (\x -> case x of Effect.TakeTheInitiative y -> Just y; _ -> Nothing),
          Arm.payload "Designate" Designate.codec Effect.Designate (\x -> case x of Effect.Designate y -> Just y; _ -> Nothing),
          Arm.payload "SetClassLevel" SetClassLevel.codec Effect.SetClassLevel (\x -> case x of Effect.SetClassLevel y -> Just y; _ -> Nothing),
          Arm.payload "Undesignate" Undesignate.codec Effect.Undesignate (\x -> case x of Effect.Undesignate y -> Just y; _ -> Nothing),
          Arm.payload "SetHalfLocked" SetHalfLocked.codec Effect.SetHalfLocked (\x -> case x of Effect.SetHalfLocked y -> Just y; _ -> Nothing),
          Arm.payload "CounterAndMark" (PermanentActed.codec (pure ()) (pure ()) (pure ()) (pure ()) SlotName.codec) Effect.CounterAndMark (\x -> case x of Effect.CounterAndMark y -> Just y; _ -> Nothing),
          Arm.payload "Specialize" SpecializeInto.codec Effect.Specialize (\x -> case x of Effect.Specialize y -> Just y; _ -> Nothing),
          Arm.payload "Combine" Combine.codec Effect.Combine (\x -> case x of Effect.Combine y -> Just y; _ -> Nothing),
          Arm.payload "BecomeProtector" SlotName.codec Effect.BecomeProtector (\x -> case x of Effect.BecomeProtector y -> Just y; _ -> Nothing),
          Arm.payload "Mentor" SlotName.codec Effect.Mentor (\x -> case x of Effect.Mentor y -> Just y; _ -> Nothing),
          Arm.nullary "Exploit" Effect.Exploit,
          Arm.nullary "GiveGift" Effect.GiveGift,
          Arm.payload "Firebend" ManaAddition.codec Effect.Firebend (\x -> case x of Effect.Firebend y -> Just y; _ -> Nothing),
          Arm.payload "ItBecomes" (Common.maybe Daytime.codec) Effect.ItBecomes (\x -> case x of Effect.ItBecomes y -> Just y; _ -> Nothing),
          Arm.payload "ExileHaunting" ExileHaunting.codec Effect.ExileHaunting (\x -> case x of Effect.ExileHaunting y -> Just y; _ -> Nothing),
          Arm.payload "Attach" SlotName.codec Effect.Attach (\x -> case x of Effect.Attach y -> Just y; _ -> Nothing),
          Arm.payload "AttachAsThoughCreature" SlotName.codec Effect.AttachAsThoughCreature (\x -> case x of Effect.AttachAsThoughCreature y -> Just y; _ -> Nothing),
          Arm.payload "AttachTarget" AttachTarget.codec Effect.AttachTarget (\x -> case x of Effect.AttachTarget y -> Just y; _ -> Nothing),
          Arm.payload "AttachTargetToEach" AttachTarget.codec Effect.AttachTargetToEach (\x -> case x of Effect.AttachTargetToEach y -> Just y; _ -> Nothing),
          Arm.payload "AttachBound" AttachBound.codec Effect.AttachBound (\x -> case x of Effect.AttachBound y -> Just y; _ -> Nothing),
          Arm.payload "AttachAll" AttachAll.codec Effect.AttachAll (\x -> case x of Effect.AttachAll y -> Just y; _ -> Nothing),
          Arm.payload "PlaySubgame" PlaySubgame.codec Effect.PlaySubgame (\x -> case x of Effect.PlaySubgame y -> Just y; _ -> Nothing),
          Arm.payload "ChoosePlayer" ChoosePlayer.codec Effect.ChoosePlayer (\x -> case x of Effect.ChoosePlayer y -> Just y; _ -> Nothing),
          Arm.payload "ChoosePlayerAtRandom" ChoosePlayerAtRandom.codec Effect.ChoosePlayerAtRandom (\x -> case x of Effect.ChoosePlayerAtRandom y -> Just y; _ -> Nothing),
          Arm.payload "ChoosePermanents" ChoosePermanents.codec Effect.ChoosePermanents (\x -> case x of Effect.ChoosePermanents y -> Just y; _ -> Nothing),
          Arm.payload "ChooseDamageSource" ChooseDamageSource.codec Effect.ChooseDamageSource (\x -> case x of Effect.ChooseDamageSource y -> Just y; _ -> Nothing),
          Arm.payload "ChooseCastSpell" ChooseCastSpell.codec Effect.ChooseCastSpell (\x -> case x of Effect.ChooseCastSpell y -> Just y; _ -> Nothing),
          Arm.payload "ChooseGroup" ChooseGroup.codec Effect.ChooseGroup (\x -> case x of Effect.ChooseGroup y -> Just y; _ -> Nothing),
          Arm.payload "RollDie" RollDie.codec Effect.RollDie (\x -> case x of Effect.RollDie y -> Just y; _ -> Nothing),
          Arm.payload "FlipCoin" FlipCoin.codec Effect.FlipCoin (\x -> case x of Effect.FlipCoin y -> Just y; _ -> Nothing),
          Arm.payload "Guess" Guess.codec Effect.Guess (\x -> case x of Effect.Guess y -> Just y; _ -> Nothing),
          Arm.payload "TakeExtraTurn" TakeExtraTurn.codec Effect.TakeExtraTurn (\x -> case x of Effect.TakeExtraTurn y -> Just y; _ -> Nothing),
          Arm.payload "ShuffleIntoLibrary" ShuffleIntoLibrary.codec Effect.ShuffleIntoLibrary (\x -> case x of Effect.ShuffleIntoLibrary y -> Just y; _ -> Nothing),
          Arm.payload "Ante" Ante.codec Effect.Ante (\x -> case x of Effect.Ante y -> Just y; _ -> Nothing),
          Arm.payload "PutSticker" PutSticker.codec Effect.PutSticker (\x -> case x of Effect.PutSticker y -> Just y; _ -> Nothing),
          Arm.payload "GiveFromOutsideTheGame" GiveFromOutsideTheGame.codec Effect.GiveFromOutsideTheGame (\x -> case x of Effect.GiveFromOutsideTheGame y -> Just y; _ -> Nothing),
          Arm.payload "AddCompanions" (Common.nonEmpty CardName.codec) Effect.AddCompanions (\x -> case x of Effect.AddCompanions y -> Just y; _ -> Nothing),
          Arm.payload "SetOwner" SetOwner.codec Effect.SetOwner (\x -> case x of Effect.SetOwner y -> Just y; _ -> Nothing),
          Arm.payload "ExchangeOwnership" ExchangeOwnership.codec Effect.ExchangeOwnership (\x -> case x of Effect.ExchangeOwnership y -> Just y; _ -> Nothing),
          Arm.payload "Shuffle" PlayerRef.codec Effect.Shuffle (\x -> case x of Effect.Shuffle y -> Just y; _ -> Nothing),
          Arm.payload "OfferCast" OfferCast.codec Effect.OfferCast (\x -> case x of Effect.OfferCast y -> Just y; _ -> Nothing),
          Arm.payload "OfferNamedCopy" OfferNamedCopy.codec Effect.OfferNamedCopy (\x -> case x of Effect.OfferNamedCopy y -> Just y; _ -> Nothing),
          Arm.payload "OfferNotedCopy" CastOffer.codec Effect.OfferNotedCopy (\x -> case x of Effect.OfferNotedCopy y -> Just y; _ -> Nothing),
          Arm.payload "GrantPlayFromExile" GrantPlayFromExile.codec Effect.GrantPlayFromExile (\x -> case x of Effect.GrantPlayFromExile y -> Just y; _ -> Nothing),
          Arm.payload "GrantCopyCast" GrantCopyCast.codec Effect.GrantCopyCast (\x -> case x of Effect.GrantCopyCast y -> Just y; _ -> Nothing),
          Arm.payload "GrantLookAtExiled" GrantLookAtExiled.codec Effect.GrantLookAtExiled (\x -> case x of Effect.GrantLookAtExiled y -> Just y; _ -> Nothing),
          Arm.payload "MakePlotted" ObjectRef.codec Effect.MakePlotted (\x -> case x of Effect.MakePlotted y -> Just y; _ -> Nothing),
          Arm.payload "ChangeCommander" ChangeCommander.codec Effect.ChangeCommander (\x -> case x of Effect.ChangeCommander y -> Just y; _ -> Nothing),
          Arm.payload "MakeForetold" MakeForetold.codec Effect.MakeForetold (\x -> case x of Effect.MakeForetold y -> Just y; _ -> Nothing),
          Arm.payload "MakeWarped" ObjectRef.codec Effect.MakeWarped (\x -> case x of Effect.MakeWarped y -> Just y; _ -> Nothing),
          Arm.payload "ForEach" forEachCodec Effect.ForEach (\x -> case x of Effect.ForEach y -> Just y; _ -> Nothing),
          Arm.payload "ForEachNumber" forEachNumberCodec Effect.ForEachNumber (\x -> case x of Effect.ForEachNumber y -> Just y; _ -> Nothing),
          Arm.payload "Repeat" repeatCodec Effect.Repeat (\x -> case x of Effect.Repeat y -> Just y; _ -> Nothing),
          Arm.payload "RepeatIf" repeatIfCodec Effect.RepeatIf (\x -> case x of Effect.RepeatIf y -> Just y; _ -> Nothing),
          Arm.payload "Heal" ObjectRef.codec Effect.Heal (\x -> case x of Effect.Heal y -> Just y; _ -> Nothing),
          Arm.payload "ChooseNewTargets" ChooseNewTargets.codec Effect.ChooseNewTargets (\x -> case x of Effect.ChooseNewTargets y -> Just y; _ -> Nothing),
          Arm.payload "ChangeTargets" ChangeTargets.codec Effect.ChangeTargets (\x -> case x of Effect.ChangeTargets y -> Just y; _ -> Nothing)
        ]

-- Exhaustive, not over Parun.Engine.Children: the codec is an interpreter, every constructor a tag of its own.
tagOf :: Effect.Effect card ability -> String
tagOf x = case x of
  Effect.DealDamage {} -> "DealDamage"
  Effect.ModifyTarget {} -> "ModifyTarget"
  Effect.ChangeText {} -> "ChangeText"
  Effect.AddMana {} -> "AddMana"
  Effect.ActivateManaAbilities {} -> "ActivateManaAbilities"
  Effect.ActivateWithoutPaying {} -> "ActivateWithoutPaying"
  Effect.MoveMana {} -> "MoveMana"
  Effect.Search {} -> "Search"
  Effect.ExileAllGraveyards {} -> "ExileAllGraveyards"
  Effect.Proliferate {} -> "Proliferate"
  Effect.Rethrow {} -> "Rethrow"
  Effect.RerollStoredResults {} -> "RerollStoredResults"
  Effect.ChooseCardName {} -> "ChooseCardName"
  Effect.ChooseQuality {} -> "ChooseQuality"
  Effect.FromOutsideTheGame {} -> "FromOutsideTheGame"
  Effect.ExileThisSpell {} -> "ExileThisSpell"
  Effect.Bolster {} -> "Bolster"
  Effect.Adapt {} -> "Adapt"
  Effect.Amass {} -> "Amass"
  Effect.Blight {} -> "Blight"
  Effect.TemptWithTheRing {} -> "TemptWithTheRing"
  Effect.OpenAttraction {} -> "OpenAttraction"
  Effect.RollToVisit {} -> "RollToVisit"
  Effect.Assemble {} -> "Assemble"
  Effect.Reassemble {} -> "Reassemble"
  Effect.Crank -> "Crank"
  Effect.Planeswalk {} -> "Planeswalk"
  Effect.ChaosEnsues {} -> "ChaosEnsues"
  Effect.RollPlanarDie -> "RollPlanarDie"
  Effect.Abandon {} -> "Abandon"
  Effect.ResetModes {} -> "ResetModes"
  Effect.SetInMotion {} -> "SetInMotion"
  Effect.ClaimPrize {} -> "ClaimPrize"
  Effect.Forage {} -> "Forage"
  Effect.Populate {} -> "Populate"
  Effect.TimeTravel {} -> "TimeTravel"
  Effect.HoldTurnEffect {} -> "HoldTurnEffect"
  Effect.Recruit {} -> "Recruit"
  Effect.Discover {} -> "Discover"
  Effect.Learn {} -> "Learn"
  Effect.Cloak {} -> "Cloak"
  Effect.ManifestDread {} -> "ManifestDread"
  Effect.Venture {} -> "Venture"
  Effect.ExileHandThenDraw {} -> "ExileHandThenDraw"
  Effect.Note {} -> "Note"
  Effect.MarkTracker {} -> "MarkTracker"
  Effect.PlayerSacrifices {} -> "PlayerSacrifices"
  Effect.Vote {} -> "Vote"
  Effect.Bid {} -> "Bid"
  Effect.RestartGame {} -> "RestartGame"
  Effect.ControlPlayerNext {} -> "ControlPlayerNext"
  Effect.ControlPlayerThisResolution {} -> "ControlPlayerThisResolution"
  Effect.Destroy {} -> "Destroy"
  Effect.Fight {} -> "Fight"
  Effect.Sacrifice {} -> "Sacrifice"
  Effect.TurnFaceDown {} -> "TurnFaceDown"
  Effect.TurnFaceUp {} -> "TurnFaceUp"
  Effect.RemoveFromCombat {} -> "RemoveFromCombat"
  Effect.BecomesBlocked {} -> "BecomesBlocked"
  Effect.BlockAttacker {} -> "BlockAttacker"
  Effect.JoinAttack {} -> "JoinAttack"
  Effect.ReselectAttack {} -> "ReselectAttack"
  Effect.SwitchBlockers {} -> "SwitchBlockers"
  Effect.ExchangeBlocks {} -> "ExchangeBlocks"
  Effect.Counter {} -> "Counter"
  Effect.MoveToZone {} -> "MoveToZone"
  Effect.Draw {} -> "Draw"
  Effect.Reveal {} -> "Reveal"
  Effect.LookAt {} -> "LookAt"
  Effect.Scry {} -> "Scry"
  Effect.Surveil {} -> "Surveil"
  Effect.Fateseal {} -> "Fateseal"
  Effect.Clash {} -> "Clash"
  Effect.AsYouCascade {} -> "AsYouCascade"
  Effect.Explore {} -> "Explore"
  Effect.Arrange {} -> "Arrange"
  Effect.Connive {} -> "Connive"
  Effect.SetX {} -> "SetX"
  Effect.Mill {} -> "Mill"
  Effect.Discard {} -> "Discard"
  Effect.LoseLife {} -> "LoseLife"
  Effect.GainLife {} -> "GainLife"
  Effect.ExchangeLifeTotals {} -> "ExchangeLifeTotals"
  Effect.ExchangeValues {} -> "ExchangeValues"
  Effect.ExchangeZones {} -> "ExchangeZones"
  Effect.ExchangeCardZones {} -> "ExchangeCardZones"
  Effect.SetLifeTotal {} -> "SetLifeTotal"
  Effect.LoseGame {} -> "LoseGame"
  Effect.WinGame {} -> "WinGame"
  Effect.ResetCommanderTax {} -> "ResetCommanderTax"
  Effect.AddCompanions {} -> "AddCompanions"
  Effect.GiveFromOutsideTheGame {} -> "GiveFromOutsideTheGame"
  Effect.BecomeStartingPlayer {} -> "BecomeStartingPlayer"
  Effect.RemoveCommanderDamage {} -> "RemoveCommanderDamage"
  Effect.RemoveFromGame {} -> "RemoveFromGame"
  Effect.DrawGame {} -> "DrawGame"
  Effect.WinnerWinsMatch {} -> "WinnerWinsMatch"
  Effect.RedistributeLifeTotals {} -> "RedistributeLifeTotals"
  Effect.IncreaseSpeed {} -> "IncreaseSpeed"
  Effect.SetCoolness {} -> "SetCoolness"
  Effect.DecreaseSpeed {} -> "DecreaseSpeed"
  Effect.Create {} -> "Create"
  Effect.Conjure {} -> "Conjure"
  Effect.CreateCopy {} -> "CreateCopy"
  Effect.CopyStackObject {} -> "CopyStackObject"
  Effect.BecomeCopy {} -> "BecomeCopy"
  Effect.Replace {} -> "Replace"
  Effect.SkipPhase {} -> "SkipPhase"
  Effect.PreventNextDamage {} -> "PreventNextDamage"
  Effect.LaterPayment {} -> "LaterPayment"
  Effect.PreventAllDamage {} -> "PreventAllDamage"
  Effect.NextDamageInstance {} -> "NextDamageInstance"
  Effect.RedirectDamage {} -> "RedirectDamage"
  Effect.PutCounters {} -> "PutCounters"
  Effect.Divide {} -> "Divide"
  Effect.MoveCounters {} -> "MoveCounters"
  Effect.PutCountersFrom {} -> "PutCountersFrom"
  Effect.PutCounterOfEachKind {} -> "PutCounterOfEachKind"
  Effect.RemoveCounters {} -> "RemoveCounters"
  Effect.RemoveCountersAmong {} -> "RemoveCountersAmong"
  Effect.GainPlayerCounters {} -> "GainPlayerCounters"
  Effect.RemovePlayerCounters {} -> "RemovePlayerCounters"
  Effect.PayAny {} -> "PayAny"
  Effect.ChooseNumber {} -> "ChooseNumber"
  Effect.ChooseCounterKind {} -> "ChooseCounterKind"
  Effect.BindAmount {} -> "BindAmount"
  Effect.BindPlayers {} -> "BindPlayers"
  Effect.BindObjects {} -> "BindObjects"
  Effect.BindLeaders {} -> "BindLeaders"
  Effect.Tap {} -> "Tap"
  Effect.Untap (Untap.Type.MkUntap _ Nothing) -> "Untap"
  Effect.Untap {} -> "UntapBy"
  Effect.Unattach {} -> "Unattach"
  Effect.Host {} -> "Host"
  Effect.Detain {} -> "Detain"
  Effect.Earthbend {} -> "Earthbend"
  Effect.Airbend {} -> "Airbend"
  Effect.Assimilate {} -> "Assimilate"
  Effect.ResolveSpell {} -> "ResolveSpell"
  Effect.Goad {} -> "Goad"
  Effect.TriggerAbilityOf {} -> "TriggerAbilityOf"
  Effect.ChooseSides {} -> "ChooseSides"
  Effect.Pair {} -> "Pair"
  Effect.DoesNotUntapNext {} -> "DoesNotUntapNext"
  Effect.ReturnDuringNextUntap {} -> "ReturnDuringNextUntap"
  Effect.Transform (Transform.Type.MkTransform _ Nothing) -> "Transform"
  Effect.Transform {} -> "TransformInto"
  Effect.Convert {} -> "Convert"
  Effect.Flip {} -> "Flip"
  Effect.Meld {} -> "Meld"
  Effect.PhaseOut {} -> "PhaseOut"
  Effect.AddPhases {} -> "AddPhases"
  Effect.AddStep {} -> "AddStep"
  Effect.EndTurn {} -> "EndTurn"
  Effect.EndCombatPhase {} -> "EndCombatPhase"
  Effect.GainControl {} -> "GainControl"
  Effect.ExchangeControl {} -> "ExchangeControl"
  Effect.ArmDelayedTrigger {} -> "ArmDelayedTrigger"
  Effect.AffectPlayers {} -> "AffectPlayers"
  Effect.RequireBlock {} -> "RequireBlock"
  Effect.RequireAttack {} -> "RequireAttack"
  Effect.Prohibit {} -> "Prohibit"
  Effect.ForbidAttack {} -> "ForbidAttack"
  Effect.ForbidBeingBlocked {} -> "ForbidBeingBlocked"
  Effect.WaiveRule {} -> "WaiveRule"
  Effect.CreateEmblem {} -> "CreateEmblem"
  Effect.LoseEmblem {} -> "LoseEmblem"
  Effect.BecomeMonarch {} -> "BecomeMonarch"
  Effect.TakeTheInitiative {} -> "TakeTheInitiative"
  Effect.Designate {} -> "Designate"
  Effect.SetClassLevel {} -> "SetClassLevel"
  Effect.Undesignate {} -> "Undesignate"
  Effect.SetHalfLocked {} -> "SetHalfLocked"
  Effect.CounterAndMark {} -> "CounterAndMark"
  Effect.Specialize {} -> "Specialize"
  Effect.Combine {} -> "Combine"
  Effect.BecomeProtector {} -> "BecomeProtector"
  Effect.Mentor {} -> "Mentor"
  Effect.Exploit {} -> "Exploit"
  Effect.GiveGift {} -> "GiveGift"
  Effect.Firebend {} -> "Firebend"
  Effect.ItBecomes {} -> "ItBecomes"
  Effect.ExileHaunting {} -> "ExileHaunting"
  Effect.Attach {} -> "Attach"
  Effect.AttachAsThoughCreature {} -> "AttachAsThoughCreature"
  Effect.AttachTarget {} -> "AttachTarget"
  Effect.AttachTargetToEach {} -> "AttachTargetToEach"
  Effect.AttachBound {} -> "AttachBound"
  Effect.AttachAll {} -> "AttachAll"
  Effect.PlaySubgame {} -> "PlaySubgame"
  Effect.ChoosePlayer {} -> "ChoosePlayer"
  Effect.ChoosePlayerAtRandom {} -> "ChoosePlayerAtRandom"
  Effect.ChoosePermanents {} -> "ChoosePermanents"
  Effect.ChooseDamageSource {} -> "ChooseDamageSource"
  Effect.ChooseCastSpell {} -> "ChooseCastSpell"
  Effect.ChooseGroup {} -> "ChooseGroup"
  Effect.RollDie {} -> "RollDie"
  Effect.FlipCoin {} -> "FlipCoin"
  Effect.Guess {} -> "Guess"
  Effect.TakeExtraTurn {} -> "TakeExtraTurn"
  Effect.ReverseTurnOrder {} -> "ReverseTurnOrder"
  Effect.ShuffleIntoLibrary {} -> "ShuffleIntoLibrary"
  Effect.Ante {} -> "Ante"
  Effect.PutSticker {} -> "PutSticker"
  Effect.SetOwner {} -> "SetOwner"
  Effect.ExchangeOwnership {} -> "ExchangeOwnership"
  Effect.Shuffle {} -> "Shuffle"
  Effect.OfferCast {} -> "OfferCast"
  Effect.OfferNamedCopy {} -> "OfferNamedCopy"
  Effect.OfferNotedCopy {} -> "OfferNotedCopy"
  Effect.GrantPlayFromExile {} -> "GrantPlayFromExile"
  Effect.GrantCopyCast {} -> "GrantCopyCast"
  Effect.GrantLookAtExiled {} -> "GrantLookAtExiled"
  Effect.MakePlotted {} -> "MakePlotted"
  Effect.ChangeCommander {} -> "ChangeCommander"
  Effect.MakeForetold {} -> "MakeForetold"
  Effect.MakeWarped {} -> "MakeWarped"
  Effect.ForEach {} -> "ForEach"
  Effect.ForEachNumber {} -> "ForEachNumber"
  Effect.Repeat {} -> "Repeat"
  Effect.RepeatIf {} -> "RepeatIf"
  Effect.Heal {} -> "Heal"
  Effect.ChooseNewTargets {} -> "ChooseNewTargets"
  Effect.ChangeTargets {} -> "ChangeTargets"
