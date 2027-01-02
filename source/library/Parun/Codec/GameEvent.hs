{-# LANGUAGE Safe #-}

-- | The last codec under @Parun.Codec@ to become a bundle, and the reason it was
-- last: every arm here wrote a positional array, so each owed a record before
-- 'Arm.tagged' -- which admits only single-payload arms -- could take it.
--
-- Runtime-only. This serialises a transcript, never card data, which is why the
-- move to named objects changed no file under @data/cards@.
module Parun.Codec.GameEvent where

import qualified Parun.Codec.AbilityName as AbilityName
import qualified Parun.Codec.AbilityPutOntoStack as AbilityPutOntoStack
import qualified Parun.Codec.AbilityTriggered as AbilityTriggered
import qualified Parun.Codec.AbilityWasActivated as AbilityWasActivated
import qualified Parun.Codec.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Codec.Announced as Announced
import qualified Parun.Codec.AttackerBlocked as AttackerBlocked
import qualified Parun.Codec.AttackerDeclared as AttackerDeclared
import qualified Parun.Codec.AttackerUnblocked as AttackerUnblocked
import qualified Parun.Codec.BecameAttached as BecameAttached
import qualified Parun.Codec.BecameAttacked as BecameAttacked
import qualified Parun.Codec.BecameBlocking as BecameBlocking
import qualified Parun.Codec.BecameDesignated as BecameDesignated
import qualified Parun.Codec.BecameTapped as BecameTapped
import qualified Parun.Codec.BecameTarget as BecameTarget
import qualified Parun.Codec.BecameUnattached as BecameUnattached
import qualified Parun.Codec.BecameUntapped as BecameUntapped
import qualified Parun.Codec.BlocksDeclared as BlocksDeclared
import qualified Parun.Codec.ChaosCause as ChaosCause
import qualified Parun.Codec.ChoseSecretly as ChoseSecretly
import qualified Parun.Codec.ClassLevelChange as ClassLevelChange
import qualified Parun.Codec.CoinFlipped as CoinFlipped
import qualified Parun.Codec.CommittedCrime as CommittedCrime
import qualified Parun.Codec.ControlChanged as ControlChanged
import qualified Parun.Codec.Convoking as Convoking
import qualified Parun.Codec.CostAnswered as CostAnswered
import qualified Parun.Codec.CountedAct as CountedAct
import qualified Parun.Codec.CounterChange as CounterChange
import qualified Parun.Codec.Countering as Countering
import qualified Parun.Codec.CountersPlaced as CountersPlaced
import qualified Parun.Codec.Crewing as Crewing
import qualified Parun.Codec.Crown as Crown
import qualified Parun.Codec.Crowned as Crowned
import qualified Parun.Codec.DamageEvent as DamageEvent
import qualified Parun.Codec.DamagePrevented as DamagePrevented
import qualified Parun.Codec.Daytime as Daytime
import qualified Parun.Codec.DieResult as DieResult
import qualified Parun.Codec.Discarded as Discarded
import qualified Parun.Codec.Drew as Drew
import qualified Parun.Codec.Enlisted as Enlisted
import qualified Parun.Codec.Expended as Expended
import qualified Parun.Codec.Exploited as Exploited
import qualified Parun.Codec.HalfUnlocked as HalfUnlocked
import qualified Parun.Codec.Instructed as Instructed
import qualified Parun.Codec.KeptDrawUnrevealed as KeptDrawUnrevealed
import qualified Parun.Codec.LandPlayed as LandPlayed
import qualified Parun.Codec.LeftTheGame as LeftTheGame
import qualified Parun.Codec.LifeChange as LifeChange
import qualified Parun.Codec.Looked as Looked
import qualified Parun.Codec.Mana as Mana
import qualified Parun.Codec.ManaAbilityResolved as ManaAbilityResolved
import qualified Parun.Codec.ManaAdded as ManaAdded
import qualified Parun.Codec.ManifestedDread as ManifestedDread
import qualified Parun.Codec.Mentored as Mentored
import qualified Parun.Codec.Milled as Milled
import qualified Parun.Codec.Moved as Moved
import qualified Parun.Codec.MulliganDeclared as MulliganDeclared
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PermanentActed as PermanentActed
import qualified Parun.Codec.PermanentWasSacrificed as PermanentWasSacrificed
import qualified Parun.Codec.PlanarDieRolled as PlanarDieRolled
import qualified Parun.Codec.PlayerActed as PlayerActed
import qualified Parun.Codec.PlayerCountersPlaced as PlayerCountersPlaced
import qualified Parun.Codec.PlayerCountersRemoved as PlayerCountersRemoved
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.Regenerated as Regenerated
import qualified Parun.Codec.Resolving as Resolving
import qualified Parun.Codec.Revealed as Revealed
import qualified Parun.Codec.SecretChoice as SecretChoice
import qualified Parun.Codec.SpellWasCast as SpellWasCast
import qualified Parun.Codec.SpellWasCopied as SpellWasCopied
import qualified Parun.Codec.StepBegan as StepBegan
import qualified Parun.Codec.StickerPut as StickerPut
import qualified Parun.Codec.TappedForKeyword as TappedForKeyword
import qualified Parun.Codec.TappedForMana as TappedForMana
import qualified Parun.Codec.TappedToPay as TappedToPay
import qualified Parun.Codec.TrackerChange as TrackerChange
import qualified Parun.Codec.Transformed as Transformed
import qualified Parun.Codec.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Codec.TurnedFaceUp as TurnedFaceUp
import qualified Parun.Codec.TurnedUpOffDeck as TurnedUpOffDeck
import qualified Parun.Codec.VentureMarkerEntered as VentureMarkerEntered
import qualified Parun.Codec.VisitRoll as VisitRoll
import qualified Parun.Codec.VoteFinished as VoteFinished
import qualified Parun.Codec.Voted as Voted
import qualified Parun.Codec.ZoneChange as ZoneChange
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Crown as Crown.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.PermanentActed as PermanentActed.Type

codec :: Codec.Codec GameEvent.GameEvent
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Moved" Moved.codec GameEvent.Moved (\x -> case x of GameEvent.Moved y -> Just y; _ -> Nothing),
      -- CR 713.8's second card. A bare ZoneChange and no snapshot: the
      -- characteristics CR 608.2h wants are the departing permanent's, which the
      -- Moved event beside this one already carries.
      Arm.payload "CardArrived" ZoneChange.codec GameEvent.CardArrived (\x -> case x of GameEvent.CardArrived y -> Just y; _ -> Nothing),
      Arm.payload "DamageDealt" DamageEvent.codec GameEvent.DamageDealt (\x -> case x of GameEvent.DamageDealt y -> Just y; _ -> Nothing),
      Arm.payload "DamagePrevented" DamagePrevented.codec GameEvent.DamagePrevented (\x -> case x of GameEvent.DamagePrevented y -> Just y; _ -> Nothing),
      Arm.payload "Regenerated" Regenerated.codec GameEvent.Regenerated (\x -> case x of GameEvent.Regenerated y -> Just y; _ -> Nothing),
      Arm.payload "StepBegan" StepBegan.codec GameEvent.StepBegan (\x -> case x of GameEvent.StepBegan y -> Just y; _ -> Nothing),
      Arm.payload "SpellCast" SpellWasCast.codec GameEvent.SpellCast (\x -> case x of GameEvent.SpellCast y -> Just y; _ -> Nothing),
      Arm.payload "SpellCopied" SpellWasCopied.codec GameEvent.SpellCopied (\x -> case x of GameEvent.SpellCopied y -> Just y; _ -> Nothing),
      Arm.payload "AbilityPutOntoStack" AbilityPutOntoStack.codec GameEvent.AbilityPutOntoStack (\x -> case x of GameEvent.AbilityPutOntoStack y -> Just y; _ -> Nothing),
      Arm.payload "BecameMonarch" (Crowned.codec Crown.Type.Monarch Crown.codec PlayerId.codec) GameEvent.BecameMonarch (\x -> case x of GameEvent.BecameMonarch y -> Just y; _ -> Nothing),
      Arm.payload "TookInitiative" PlayerId.codec GameEvent.TookInitiative (\x -> case x of GameEvent.TookInitiative y -> Just y; _ -> Nothing),
      Arm.payload "Discarded" Discarded.codec GameEvent.Discarded (\x -> case x of GameEvent.Discarded y -> Just y; _ -> Nothing),
      Arm.payload "Milled" Milled.codec GameEvent.Milled (\x -> case x of GameEvent.Milled y -> Just y; _ -> Nothing),
      Arm.payload "Drew" Drew.codec GameEvent.Drew (\x -> case x of GameEvent.Drew y -> Just y; _ -> Nothing),
      Arm.payload "AttackerDeclared" AttackerDeclared.codec GameEvent.AttackerDeclared (\x -> case x of GameEvent.AttackerDeclared y -> Just y; _ -> Nothing),
      Arm.payload "BecameAttacked" BecameAttacked.codec GameEvent.BecameAttacked (\x -> case x of GameEvent.BecameAttacked y -> Just y; _ -> Nothing),
      Arm.payload "BandDeclared" (Common.set ObjectId.codec) GameEvent.BandDeclared (\x -> case x of GameEvent.BandDeclared y -> Just y; _ -> Nothing),
      Arm.payload "AttackersDeclared" PlayerId.codec GameEvent.AttackersDeclared (\x -> case x of GameEvent.AttackersDeclared y -> Just y; _ -> Nothing),
      Arm.payload "BecameBlocking" BecameBlocking.codec GameEvent.BecameBlocking (\x -> case x of GameEvent.BecameBlocking y -> Just y; _ -> Nothing),
      Arm.payload "AttackerBlocked" AttackerBlocked.codec GameEvent.AttackerBlocked (\x -> case x of GameEvent.AttackerBlocked y -> Just y; _ -> Nothing),
      Arm.payload "AttackerUnblocked" AttackerUnblocked.codec GameEvent.AttackerUnblocked (\x -> case x of GameEvent.AttackerUnblocked y -> Just y; _ -> Nothing),
      Arm.payload "BlocksDeclared" BlocksDeclared.codec GameEvent.BlocksDeclared (\x -> case x of GameEvent.BlocksDeclared y -> Just y; _ -> Nothing),
      Arm.payload "Revealed" Revealed.codec GameEvent.Revealed (\x -> case x of GameEvent.Revealed y -> Just y; _ -> Nothing),
      Arm.payload "KeptDrawUnrevealed" KeptDrawUnrevealed.codec GameEvent.KeptDrawUnrevealed (\x -> case x of GameEvent.KeptDrawUnrevealed y -> Just y; _ -> Nothing),
      Arm.payload "Looked" Looked.codec GameEvent.Looked (\x -> case x of GameEvent.Looked y -> Just y; _ -> Nothing),
      Arm.payload "Voted" Voted.codec GameEvent.Voted (\x -> case x of GameEvent.Voted y -> Just y; _ -> Nothing),
      Arm.payload "VoteFinished" VoteFinished.codec GameEvent.VoteFinished (\x -> case x of GameEvent.VoteFinished y -> Just y; _ -> Nothing),
      Arm.payload "ChoseSecretly" ChoseSecretly.codec GameEvent.ChoseSecretly (\x -> case x of GameEvent.ChoseSecretly y -> Just y; _ -> Nothing),
      Arm.payload "ChoiceRevealed" SecretChoice.codec GameEvent.ChoiceRevealed (\x -> case x of GameEvent.ChoiceRevealed y -> Just y; _ -> Nothing),
      Arm.payload "Announced" Announced.codec GameEvent.Announced (\x -> case x of GameEvent.Announced y -> Just y; _ -> Nothing),
      Arm.payload "SpellCountered" Countering.codec GameEvent.SpellCountered (\x -> case x of GameEvent.SpellCountered y -> Just y; _ -> Nothing),
      Arm.payload "AbilityCountered" Countering.codec GameEvent.AbilityCountered (\x -> case x of GameEvent.AbilityCountered y -> Just y; _ -> Nothing),
      Arm.payload "LifeLost" LifeChange.codec GameEvent.LifeLost (\x -> case x of GameEvent.LifeLost y -> Just y; _ -> Nothing),
      Arm.payload "LifeGained" LifeChange.codec GameEvent.LifeGained (\x -> case x of GameEvent.LifeGained y -> Just y; _ -> Nothing),
      Arm.payload "AbilityActivated" AbilityWasActivated.codec GameEvent.AbilityActivated (\x -> case x of GameEvent.AbilityActivated y -> Just y; _ -> Nothing),
      Arm.payload "CountersPut" CountersPlaced.codec GameEvent.CountersPut (\x -> case x of GameEvent.CountersPut y -> Just y; _ -> Nothing),
      Arm.payload "PlayerCountersPut" PlayerCountersPlaced.codec GameEvent.PlayerCountersPut (\x -> case x of GameEvent.PlayerCountersPut y -> Just y; _ -> Nothing),
      Arm.payload "PlayerCountersRemoved" PlayerCountersRemoved.codec GameEvent.PlayerCountersRemoved (\x -> case x of GameEvent.PlayerCountersRemoved y -> Just y; _ -> Nothing),
      Arm.payload "CountersRemoved" CounterChange.codec GameEvent.CountersRemoved (\x -> case x of GameEvent.CountersRemoved y -> Just y; _ -> Nothing),
      Arm.payload "HalfUnlocked" HalfUnlocked.codec GameEvent.HalfUnlocked (\x -> case x of GameEvent.HalfUnlocked y -> Just y; _ -> Nothing),
      Arm.payload "TurnedFaceUp" TurnedFaceUp.codec GameEvent.TurnedFaceUp (\x -> case x of GameEvent.TurnedFaceUp y -> Just y; _ -> Nothing),
      Arm.payload "PermanentActed" (PermanentActed.codec (Fields.defaulted "revealed" Nothing (Common.maybe Revealed.codec) PermanentActed.Type.revealed) (Fields.defaulted "spent" Nothing (Common.maybe Mana.codec) PermanentActed.Type.spent) (Fields.defaulted "payers" [] (Common.list PlayerId.codec) PermanentActed.Type.payer) (Fields.defaulted "linked" Nothing (Common.maybe AbilityName.codec) PermanentActed.Type.linked) ObjectId.codec) GameEvent.PermanentActed (\x -> case x of GameEvent.PermanentActed y -> Just y; _ -> Nothing),
      Arm.payload "Transformed" Transformed.codec GameEvent.Transformed (\x -> case x of GameEvent.Transformed y -> Just y; _ -> Nothing),
      Arm.payload "BecameDesignated" BecameDesignated.codec GameEvent.BecameDesignated (\x -> case x of GameEvent.BecameDesignated y -> Just y; _ -> Nothing),
      Arm.payload "Mentored" Mentored.codec GameEvent.Mentored (\x -> case x of GameEvent.Mentored y -> Just y; _ -> Nothing),
      Arm.payload "Exploited" Exploited.codec GameEvent.Exploited (\x -> case x of GameEvent.Exploited y -> Just y; _ -> Nothing),
      Arm.payload "Convoked" Convoking.codec GameEvent.Convoked (\x -> case x of GameEvent.Convoked y -> Just y; _ -> Nothing),
      Arm.payload "BecameCrewed" Crewing.codec GameEvent.BecameCrewed (\x -> case x of GameEvent.BecameCrewed y -> Just y; _ -> Nothing),
      Arm.payload "TappedForKeyword" TappedForKeyword.codec GameEvent.TappedForKeyword (\x -> case x of GameEvent.TappedForKeyword y -> Just y; _ -> Nothing),
      Arm.payload "Enlisted" Enlisted.codec GameEvent.Enlisted (\x -> case x of GameEvent.Enlisted y -> Just y; _ -> Nothing),
      Arm.payload "PermanentSacrificed" PermanentWasSacrificed.codec GameEvent.PermanentSacrificed (\x -> case x of GameEvent.PermanentSacrificed y -> Just y; _ -> Nothing),
      Arm.payload "AbilityTriggered" AbilityTriggered.codec GameEvent.AbilityTriggered (\x -> case x of GameEvent.AbilityTriggered y -> Just y; _ -> Nothing),
      Arm.payload "ControlChanged" ControlChanged.codec GameEvent.ControlChanged (\x -> case x of GameEvent.ControlChanged y -> Just y; _ -> Nothing),
      Arm.payload "VentureMarkerEntered" VentureMarkerEntered.codec GameEvent.VentureMarkerEntered (\x -> case x of GameEvent.VentureMarkerEntered y -> Just y; _ -> Nothing),
      Arm.payload "BecameTarget" BecameTarget.codec GameEvent.BecameTarget (\x -> case x of GameEvent.BecameTarget y -> Just y; _ -> Nothing),
      Arm.payload "BecameAttached" BecameAttached.codec GameEvent.BecameAttached (\x -> case x of GameEvent.BecameAttached y -> Just y; _ -> Nothing),
      Arm.payload "BecameUnattached" BecameUnattached.codec GameEvent.BecameUnattached (\x -> case x of GameEvent.BecameUnattached y -> Just y; _ -> Nothing),
      Arm.payload "LeftTheGame" LeftTheGame.codec GameEvent.LeftTheGame (\x -> case x of GameEvent.LeftTheGame y -> Just y; _ -> Nothing),
      Arm.payload "ArrivedUnseen" ObjectId.codec GameEvent.ArrivedUnseen (\x -> case x of GameEvent.ArrivedUnseen y -> Just y; _ -> Nothing),
      Arm.payload "LostTheGame" PlayerId.codec GameEvent.LostTheGame (\x -> case x of GameEvent.LostTheGame y -> Just y; _ -> Nothing),
      Arm.payload "PlayerActed" (PlayerActed.codec PlayerId.codec) GameEvent.PlayerActed (\x -> case x of GameEvent.PlayerActed y -> Just y; _ -> Nothing),
      Arm.payload "CountedAct" CountedAct.codec GameEvent.CountedAct (\x -> case x of GameEvent.CountedAct y -> Just y; _ -> Nothing),
      Arm.payload "MulliganDeclared" MulliganDeclared.codec GameEvent.MulliganDeclared (\x -> case x of GameEvent.MulliganDeclared y -> Just y; _ -> Nothing),
      Arm.payload "PickedToChooseStarter" PlayerId.codec GameEvent.PickedToChooseStarter (\x -> case x of GameEvent.PickedToChooseStarter y -> Just y; _ -> Nothing),
      Arm.payload "StartingPlayerDetermined" PlayerId.codec GameEvent.StartingPlayerDetermined (\x -> case x of GameEvent.StartingPlayerDetermined y -> Just y; _ -> Nothing),
      Arm.payload "LandPlayed" LandPlayed.codec GameEvent.LandPlayed (\x -> case x of GameEvent.LandPlayed y -> Just y; _ -> Nothing),
      Arm.payload "ManifestedDread" ManifestedDread.codec GameEvent.ManifestedDread (\x -> case x of GameEvent.ManifestedDread y -> Just y; _ -> Nothing),
      Arm.payload "Instructed" Instructed.codec GameEvent.Instructed (\x -> case x of GameEvent.Instructed y -> Just y; _ -> Nothing),
      Arm.payload "CommittedCrime" CommittedCrime.codec GameEvent.CommittedCrime (\x -> case x of GameEvent.CommittedCrime y -> Just y; _ -> Nothing),
      Arm.payload "Expended" Expended.codec GameEvent.Expended (\x -> case x of GameEvent.Expended y -> Just y; _ -> Nothing),
      Arm.payload "CostAnswered" CostAnswered.codec GameEvent.CostAnswered (\x -> case x of GameEvent.CostAnswered y -> Just y; _ -> Nothing),
      Arm.payload "DieResultSettled" (DieResult.codec PlayerId.codec) GameEvent.DieResultSettled (\x -> case x of GameEvent.DieResultSettled y -> Just y; _ -> Nothing),
      Arm.payload "RolledToVisit" VisitRoll.codec GameEvent.RolledToVisit (\x -> case x of GameEvent.RolledToVisit y -> Just y; _ -> Nothing),
      Arm.payload "PlanarDieRolled" PlanarDieRolled.codec GameEvent.PlanarDieRolled (\x -> case x of GameEvent.PlanarDieRolled y -> Just y; _ -> Nothing),
      Arm.payload "ChaosEnsued" ChaosCause.codec GameEvent.ChaosEnsued (\x -> case x of GameEvent.ChaosEnsued y -> Just y; _ -> Nothing),
      Arm.payload "DaytimeChanged" Daytime.codec GameEvent.DaytimeChanged (\x -> case x of GameEvent.DaytimeChanged y -> Just y; _ -> Nothing),
      Arm.nullary "GameBegan" GameEvent.GameBegan,
      Arm.payload "TurnedUpOffDeck" TurnedUpOffDeck.codec GameEvent.TurnedUpOffDeck (\x -> case x of GameEvent.TurnedUpOffDeck y -> Just y; _ -> Nothing),
      Arm.payload "ClassLevelSet" ClassLevelChange.codec GameEvent.ClassLevelSet (\x -> case x of GameEvent.ClassLevelSet y -> Just y; _ -> Nothing),
      Arm.payload "TrackerChanged" TrackerChange.codec GameEvent.TrackerChanged (\x -> case x of GameEvent.TrackerChanged y -> Just y; _ -> Nothing),
      Arm.payload "Plotted" ObjectId.codec GameEvent.Plotted (\x -> case x of GameEvent.Plotted y -> Just y; _ -> Nothing),
      Arm.payload "BecameTapped" BecameTapped.codec GameEvent.BecameTapped (\x -> case x of GameEvent.BecameTapped y -> Just y; _ -> Nothing),
      Arm.payload "TappedToPay" TappedToPay.codec GameEvent.TappedToPay (\x -> case x of GameEvent.TappedToPay y -> Just y; _ -> Nothing),
      Arm.payload "BecameUntapped" BecameUntapped.codec GameEvent.BecameUntapped (\x -> case x of GameEvent.BecameUntapped y -> Just y; _ -> Nothing),
      Arm.payload "TappedForMana" TappedForMana.codec GameEvent.TappedForMana (\x -> case x of GameEvent.TappedForMana y -> Just y; _ -> Nothing),
      Arm.payload "ManaAdded" ManaAdded.codec GameEvent.ManaAdded (\x -> case x of GameEvent.ManaAdded y -> Just y; _ -> Nothing),
      Arm.payload "ManaAbilityResolved" ManaAbilityResolved.codec GameEvent.ManaAbilityResolved (\x -> case x of GameEvent.ManaAbilityResolved y -> Just y; _ -> Nothing),
      Arm.payload "CoinFlipped" CoinFlipped.codec GameEvent.CoinFlipped (\x -> case x of GameEvent.CoinFlipped y -> Just y; _ -> Nothing),
      Arm.payload "StickerPut" StickerPut.codec GameEvent.StickerPut (\x -> case x of GameEvent.StickerPut y -> Just y; _ -> Nothing),
      -- CR 608.2n. The source object and the ability, which is the pair CR
      -- 707.10b counts by, so the payload is the same record Parun.Types.Source's
      -- own OfAbility arm carries.
      Arm.payload "ActivatedAbilityResolved" ActivatedAbilitySource.codec GameEvent.ActivatedAbilityResolved (\x -> case x of GameEvent.ActivatedAbilityResolved y -> Just y; _ -> Nothing),
      Arm.payload "TriggeredAbilityResolved" TriggeredAbilitySource.codec GameEvent.TriggeredAbilityResolved (\x -> case x of GameEvent.TriggeredAbilityResolved y -> Just y; _ -> Nothing),
      Arm.payload "TriggeredAbilityFinished" AbilityTriggered.codec GameEvent.TriggeredAbilityFinished (\x -> case x of GameEvent.TriggeredAbilityFinished y -> Just y; _ -> Nothing),
      Arm.payload "Resolving" Resolving.codec GameEvent.Resolving (\x -> case x of GameEvent.Resolving y -> Just y; _ -> Nothing)
    ]

tagOf :: GameEvent.GameEvent -> String
tagOf x = case x of
  GameEvent.Moved {} -> "Moved"
  GameEvent.CardArrived {} -> "CardArrived"
  GameEvent.DamageDealt {} -> "DamageDealt"
  GameEvent.DamagePrevented {} -> "DamagePrevented"
  GameEvent.Regenerated {} -> "Regenerated"
  GameEvent.StepBegan {} -> "StepBegan"
  GameEvent.SpellCast {} -> "SpellCast"
  GameEvent.SpellCopied {} -> "SpellCopied"
  GameEvent.AbilityPutOntoStack {} -> "AbilityPutOntoStack"
  GameEvent.BecameMonarch {} -> "BecameMonarch"
  GameEvent.TookInitiative {} -> "TookInitiative"
  GameEvent.Discarded {} -> "Discarded"
  GameEvent.Milled {} -> "Milled"
  GameEvent.Drew {} -> "Drew"
  GameEvent.AttackerDeclared {} -> "AttackerDeclared"
  GameEvent.BecameAttacked {} -> "BecameAttacked"
  GameEvent.BandDeclared {} -> "BandDeclared"
  GameEvent.AttackersDeclared {} -> "AttackersDeclared"
  GameEvent.BecameBlocking {} -> "BecameBlocking"
  GameEvent.AttackerBlocked {} -> "AttackerBlocked"
  GameEvent.AttackerUnblocked {} -> "AttackerUnblocked"
  GameEvent.BlocksDeclared {} -> "BlocksDeclared"
  GameEvent.Revealed {} -> "Revealed"
  GameEvent.KeptDrawUnrevealed {} -> "KeptDrawUnrevealed"
  GameEvent.Looked {} -> "Looked"
  GameEvent.Voted {} -> "Voted"
  GameEvent.ChoseSecretly {} -> "ChoseSecretly"
  GameEvent.ChoiceRevealed {} -> "ChoiceRevealed"
  GameEvent.Announced {} -> "Announced"
  GameEvent.VoteFinished {} -> "VoteFinished"
  GameEvent.SpellCountered {} -> "SpellCountered"
  GameEvent.AbilityCountered {} -> "AbilityCountered"
  GameEvent.LifeLost {} -> "LifeLost"
  GameEvent.LifeGained {} -> "LifeGained"
  GameEvent.AbilityActivated {} -> "AbilityActivated"
  GameEvent.CountersPut {} -> "CountersPut"
  GameEvent.PlayerCountersPut {} -> "PlayerCountersPut"
  GameEvent.PlayerCountersRemoved {} -> "PlayerCountersRemoved"
  GameEvent.CountersRemoved {} -> "CountersRemoved"
  GameEvent.HalfUnlocked {} -> "HalfUnlocked"
  GameEvent.TurnedFaceUp {} -> "TurnedFaceUp"
  GameEvent.PermanentActed {} -> "PermanentActed"
  GameEvent.Transformed {} -> "Transformed"
  GameEvent.BecameDesignated {} -> "BecameDesignated"
  GameEvent.Mentored {} -> "Mentored"
  GameEvent.Exploited {} -> "Exploited"
  GameEvent.Convoked {} -> "Convoked"
  GameEvent.TappedForKeyword {} -> "TappedForKeyword"
  GameEvent.Enlisted {} -> "Enlisted"
  GameEvent.BecameCrewed {} -> "BecameCrewed"
  GameEvent.PermanentSacrificed {} -> "PermanentSacrificed"
  GameEvent.AbilityTriggered {} -> "AbilityTriggered"
  GameEvent.ControlChanged {} -> "ControlChanged"
  GameEvent.VentureMarkerEntered {} -> "VentureMarkerEntered"
  GameEvent.BecameTarget {} -> "BecameTarget"
  GameEvent.BecameAttached {} -> "BecameAttached"
  GameEvent.BecameUnattached {} -> "BecameUnattached"
  GameEvent.LeftTheGame {} -> "LeftTheGame"
  GameEvent.ArrivedUnseen {} -> "ArrivedUnseen"
  GameEvent.LostTheGame {} -> "LostTheGame"
  GameEvent.LandPlayed {} -> "LandPlayed"
  GameEvent.MulliganDeclared {} -> "MulliganDeclared"
  GameEvent.PickedToChooseStarter {} -> "PickedToChooseStarter"
  GameEvent.StartingPlayerDetermined {} -> "StartingPlayerDetermined"
  GameEvent.PlayerActed {} -> "PlayerActed"
  GameEvent.CountedAct {} -> "CountedAct"
  GameEvent.ManifestedDread {} -> "ManifestedDread"
  GameEvent.Instructed {} -> "Instructed"
  GameEvent.CommittedCrime {} -> "CommittedCrime"
  GameEvent.Expended {} -> "Expended"
  GameEvent.CostAnswered {} -> "CostAnswered"
  GameEvent.DieResultSettled {} -> "DieResultSettled"
  GameEvent.RolledToVisit {} -> "RolledToVisit"
  GameEvent.PlanarDieRolled {} -> "PlanarDieRolled"
  GameEvent.TurnedUpOffDeck {} -> "TurnedUpOffDeck"
  GameEvent.ChaosEnsued {} -> "ChaosEnsued"
  GameEvent.DaytimeChanged {} -> "DaytimeChanged"
  GameEvent.GameBegan {} -> "GameBegan"
  GameEvent.ClassLevelSet {} -> "ClassLevelSet"
  GameEvent.TrackerChanged {} -> "TrackerChanged"
  GameEvent.Plotted {} -> "Plotted"
  GameEvent.BecameTapped {} -> "BecameTapped"
  GameEvent.TappedToPay {} -> "TappedToPay"
  GameEvent.BecameUntapped {} -> "BecameUntapped"
  GameEvent.TappedForMana {} -> "TappedForMana"
  GameEvent.ManaAdded {} -> "ManaAdded"
  GameEvent.ManaAbilityResolved {} -> "ManaAbilityResolved"
  GameEvent.CoinFlipped {} -> "CoinFlipped"
  GameEvent.StickerPut {} -> "StickerPut"
  GameEvent.ActivatedAbilityResolved {} -> "ActivatedAbilityResolved"
  GameEvent.TriggeredAbilityResolved {} -> "TriggeredAbilityResolved"
  GameEvent.TriggeredAbilityFinished {} -> "TriggeredAbilityFinished"
  GameEvent.Resolving {} -> "Resolving"
