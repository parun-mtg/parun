{-# LANGUAGE Safe #-}

module Parun.Codec.TriggerCondition where

import qualified Parun.Codec.AbilityAddsMana as AbilityAddsMana
import qualified Parun.Codec.AbilityWatch as AbilityWatch
import qualified Parun.Codec.ActingPermanent as ActingPermanent
import qualified Parun.Codec.AttachmentTrigger as AttachmentTrigger
import qualified Parun.Codec.AttackTrigger as AttackTrigger
import qualified Parun.Codec.BecomesTapState as BecomesTapState
import qualified Parun.Codec.BecomesTargetedTrigger as BecomesTargetedTrigger
import qualified Parun.Codec.BlockTrigger as BlockTrigger
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.CausedBy as CausedBy
import qualified Parun.Codec.ClassLevel as ClassLevel
import qualified Parun.Codec.CoinFlipTrigger as CoinFlipTrigger
import qualified Parun.Codec.ControlTrigger as ControlTrigger
import qualified Parun.Codec.CostAnsweredTrigger as CostAnsweredTrigger
import qualified Parun.Codec.CounterTrigger as CounterTrigger
import qualified Parun.Codec.CounteringTrigger as CounteringTrigger
import qualified Parun.Codec.CrewRole as CrewRole
import qualified Parun.Codec.Crown as Crown
import qualified Parun.Codec.DamageTrigger as DamageTrigger
import qualified Parun.Codec.Daytime as Daytime
import qualified Parun.Codec.DiscardTrigger as DiscardTrigger
import qualified Parun.Codec.EntersTrigger as EntersTrigger
import qualified Parun.Codec.ExploitTrigger as ExploitTrigger
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.LeavesTrigger as LeavesTrigger
import qualified Parun.Codec.LeavesZoneTrigger as LeavesZoneTrigger
import qualified Parun.Codec.LifeTrigger as LifeTrigger
import qualified Parun.Codec.MillTrigger as MillTrigger
import qualified Parun.Codec.PermanentActsTrigger as PermanentActsTrigger
import qualified Parun.Codec.PermanentBecomesDesignated as PermanentBecomesDesignated
import qualified Parun.Codec.PermanentIsDealtDamage as PermanentIsDealtDamage
import qualified Parun.Codec.PermanentsDealDamageToPlayer as PermanentsDealDamageToPlayer
import qualified Parun.Codec.PlacesSticker as PlacesSticker
import qualified Parun.Codec.PlanarDieTrigger as PlanarDieTrigger
import qualified Parun.Codec.PlayerActsTrigger as PlayerActsTrigger
import qualified Parun.Codec.PlayerDrawsNthCard as PlayerDrawsNthCard
import qualified Parun.Codec.PlayerExpends as PlayerExpends
import qualified Parun.Codec.PlayerIsDealtDamage as PlayerIsDealtDamage
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.PlaysLand as PlaysLand
import qualified Parun.Codec.PutIntoZoneTrigger as PutIntoZoneTrigger
import qualified Parun.Codec.RevealedThisWay as RevealedThisWay
import qualified Parun.Codec.RollTrigger as RollTrigger
import qualified Parun.Codec.RoomIndex as RoomIndex
import qualified Parun.Codec.SacrificeTrigger as SacrificeTrigger
import qualified Parun.Codec.SpellCast as SpellCast
import qualified Parun.Codec.StateTrigger as StateTrigger
import qualified Parun.Codec.StepBegins as StepBegins
import qualified Parun.Codec.TappedForManaTrigger as TappedForManaTrigger
import qualified Parun.Codec.TrackerTrigger as TrackerTrigger
import qualified Parun.Codec.TransformTrigger as TransformTrigger
import qualified Parun.Codec.TurnedFaceUpTrigger as TurnedFaceUpTrigger
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.TriggerCondition as TriggerCondition

-- | RECURSIVE, through the arms that hold conditions. That terminates because
-- 'Arm.tagged' reaches WHNF as a 'Codec.MkCodec' without forcing its arm list,
-- and the SCHEMA terminates because 'Define.define' registers this type's name
-- before running the body, so the re-entry emits a @$ref@.
codec :: Codec.Codec TriggerCondition.TriggerCondition
codec =
  let filterCodec = Filter.codec Keyword.codec
   in Arm.tagged
        tagOf
        [ Arm.payload "Enters" EntersTrigger.codec TriggerCondition.Enters (\x -> case x of TriggerCondition.Enters y -> Just y; _ -> Nothing),
          Arm.payload "StepBegins" StepBegins.codec TriggerCondition.StepBegins (\x -> case x of TriggerCondition.StepBegins y -> Just y; _ -> Nothing),
          Arm.payload "StateIs" StateTrigger.codec TriggerCondition.StateIs (\x -> case x of TriggerCondition.StateIs y -> Just y; _ -> Nothing),
          Arm.payload "DealsDamage" DamageTrigger.codec TriggerCondition.DealsDamage (\x -> case x of TriggerCondition.DealsDamage y -> Just y; _ -> Nothing),
          Arm.payload "IsDealtDamage" PermanentIsDealtDamage.codec TriggerCondition.IsDealtDamage (\x -> case x of TriggerCondition.IsDealtDamage y -> Just y; _ -> Nothing),
          Arm.payload "PlayerIsDealtDamage" PlayerIsDealtDamage.codec TriggerCondition.PlayerIsDealtDamage (\x -> case x of TriggerCondition.PlayerIsDealtDamage y -> Just y; _ -> Nothing),
          Arm.payload "PermanentsDealDamageToPlayer" PermanentsDealDamageToPlayer.codec TriggerCondition.PermanentsDealDamageToPlayer (\x -> case x of TriggerCondition.PermanentsDealDamageToPlayer y -> Just y; _ -> Nothing),
          Arm.payload "CreatureDealtCombatDamageToMonarch" Crown.codec TriggerCondition.CreatureDealtCombatDamageToMonarch (\x -> case x of TriggerCondition.CreatureDealtCombatDamageToMonarch y -> Just y; _ -> Nothing),
          Arm.nullary "CreaturesDealtCombatDamageToInitiative" TriggerCondition.CreaturesDealtCombatDamageToInitiative,
          Arm.nullary "PlayerTookInitiative" TriggerCondition.PlayerTookInitiative,
          Arm.payload "Attacks" AttackTrigger.codec TriggerCondition.Attacks (\x -> case x of TriggerCondition.Attacks y -> Just y; _ -> Nothing),
          Arm.payload "Blocks" BlockTrigger.codec TriggerCondition.Blocks (\x -> case x of TriggerCondition.Blocks y -> Just y; _ -> Nothing),
          Arm.nullary "SelfRevealedForMiracle" TriggerCondition.SelfRevealedForMiracle,
          Arm.payload "RevealedThisWay" RevealedThisWay.codec TriggerCondition.RevealedThisWay (\x -> case x of TriggerCondition.RevealedThisWay y -> Just y; _ -> Nothing),
          Arm.payload "Discards" DiscardTrigger.codec TriggerCondition.Discards (\x -> case x of TriggerCondition.Discards y -> Just y; _ -> Nothing),
          Arm.payload "Mills" MillTrigger.codec TriggerCondition.Mills (\x -> case x of TriggerCondition.Mills y -> Just y; _ -> Nothing),
          Arm.payload "PlayerDrawsNthCard" PlayerDrawsNthCard.codec TriggerCondition.PlayerDrawsNthCard (\x -> case x of TriggerCondition.PlayerDrawsNthCard y -> Just y; _ -> Nothing),
          Arm.payload "Leaves" LeavesTrigger.codec TriggerCondition.Leaves (\x -> case x of TriggerCondition.Leaves y -> Just y; _ -> Nothing),
          Arm.payload "LeavesZone" LeavesZoneTrigger.codec TriggerCondition.LeavesZone (\x -> case x of TriggerCondition.LeavesZone y -> Just y; _ -> Nothing),
          Arm.payload "PutIntoZone" PutIntoZoneTrigger.codec TriggerCondition.PutIntoZone (\x -> case x of TriggerCondition.PutIntoZone y -> Just y; _ -> Nothing),
          Arm.payload "BecomesTapState" BecomesTapState.codec TriggerCondition.BecomesTapState (\x -> case x of TriggerCondition.BecomesTapState y -> Just y; _ -> Nothing),
          Arm.payload "TappedForMana" TappedForManaTrigger.codec TriggerCondition.TappedForMana (\x -> case x of TriggerCondition.TappedForMana y -> Just y; _ -> Nothing),
          Arm.payload "AbilityAddsMana" AbilityAddsMana.codec TriggerCondition.AbilityAddsMana (\x -> case x of TriggerCondition.AbilityAddsMana y -> Just y; _ -> Nothing),
          Arm.nullary "SelfManaAbilityResolves" TriggerCondition.SelfManaAbilityResolves,
          Arm.payload "Countered" CounteringTrigger.codec TriggerCondition.Countered (\x -> case x of TriggerCondition.Countered y -> Just y; _ -> Nothing),
          Arm.payload "DamageToPlayerPrevented" PlayerRelation.codec TriggerCondition.DamageToPlayerPrevented (\x -> case x of TriggerCondition.DamageToPlayerPrevented y -> Just y; _ -> Nothing),
          Arm.payload "SelfPreventsDamage" filterCodec TriggerCondition.SelfPreventsDamage (\x -> case x of TriggerCondition.SelfPreventsDamage y -> Just y; _ -> Nothing),
          Arm.nullary "SelfRegenerates" TriggerCondition.SelfRegenerates,
          Arm.payload "LifeChanges" LifeTrigger.codec TriggerCondition.LifeChanges (\x -> case x of TriggerCondition.LifeChanges y -> Just y; _ -> Nothing),
          Arm.payload "CountersChange" CounterTrigger.codec TriggerCondition.CountersChange (\x -> case x of TriggerCondition.CountersChange y -> Just y; _ -> Nothing),
          Arm.payload "SelfBecomesClassLevel" ClassLevel.codec TriggerCondition.SelfBecomesClassLevel (\x -> case x of TriggerCondition.SelfBecomesClassLevel y -> Just y; _ -> Nothing),
          Arm.payload "TrackerChanges" TrackerTrigger.codec TriggerCondition.TrackerChanges (\x -> case x of TriggerCondition.TrackerChanges y -> Just y; _ -> Nothing),
          Arm.payload "SpellCast" SpellCast.codec TriggerCondition.SpellCast (\x -> case x of TriggerCondition.SpellCast y -> Just y; _ -> Nothing),
          Arm.payload "AbilityActivated" filterCodec TriggerCondition.AbilityActivated (\x -> case x of TriggerCondition.AbilityActivated y -> Just y; _ -> Nothing),
          Arm.payload "PutOntoStack" filterCodec TriggerCondition.PutOntoStack (\x -> case x of TriggerCondition.PutOntoStack y -> Just y; _ -> Nothing),
          Arm.payload "BecomesTargeted" BecomesTargetedTrigger.codec TriggerCondition.BecomesTargeted (\x -> case x of TriggerCondition.BecomesTargeted y -> Just y; _ -> Nothing),
          Arm.payload "SelfHalfUnlocked" CardName.codec TriggerCondition.SelfHalfUnlocked (\x -> case x of TriggerCondition.SelfHalfUnlocked y -> Just y; _ -> Nothing),
          Arm.payload "RoomFullyUnlocked" PlayerRelation.codec TriggerCondition.RoomFullyUnlocked (\x -> case x of TriggerCondition.RoomFullyUnlocked y -> Just y; _ -> Nothing),
          Arm.payload "AnyOf" (Common.list codec) TriggerCondition.AnyOf (\x -> case x of TriggerCondition.AnyOf y -> Just y; _ -> Nothing),
          Arm.payload "CausedBy" (CausedBy.codec codec) TriggerCondition.CausedBy (\x -> case x of TriggerCondition.CausedBy y -> Just y; _ -> Nothing),
          Arm.payload "TurnedFaceUp" TurnedFaceUpTrigger.codec TriggerCondition.TurnedFaceUp (\x -> case x of TriggerCondition.TurnedFaceUp y -> Just y; _ -> Nothing),
          Arm.payload "Transforms" TransformTrigger.codec TriggerCondition.Transforms (\x -> case x of TriggerCondition.Transforms y -> Just y; _ -> Nothing),
          Arm.payload "PermanentActs" PermanentActsTrigger.codec TriggerCondition.PermanentActs (\x -> case x of TriggerCondition.PermanentActs y -> Just y; _ -> Nothing),
          Arm.nullary "FaceDownPermanentLeavesRevealed" TriggerCondition.FaceDownPermanentLeavesRevealed,
          Arm.payload "PermanentBecomesDesignated" PermanentBecomesDesignated.codec TriggerCondition.PermanentBecomesDesignated (\x -> case x of TriggerCondition.PermanentBecomesDesignated y -> Just y; _ -> Nothing),
          Arm.nullary "AttachedCreatureMentors" TriggerCondition.AttachedCreatureMentors,
          Arm.payload "Exploits" ExploitTrigger.codec TriggerCondition.Exploits (\x -> case x of TriggerCondition.Exploits y -> Just y; _ -> Nothing),
          Arm.payload "Crews" CrewRole.codec TriggerCondition.Crews (\x -> case x of TriggerCondition.Crews y -> Just y; _ -> Nothing),
          Arm.payload "PermanentSacrificed" SacrificeTrigger.codec TriggerCondition.PermanentSacrificed (\x -> case x of TriggerCondition.PermanentSacrificed y -> Just y; _ -> Nothing),
          Arm.payload "AbilityWatch" AbilityWatch.codec TriggerCondition.AbilityWatch (\x -> case x of TriggerCondition.AbilityWatch y -> Just y; _ -> Nothing),
          Arm.payload "PlayerBecomesMonarch" PlayerRelation.codec TriggerCondition.PlayerBecomesMonarch (\x -> case x of TriggerCondition.PlayerBecomesMonarch y -> Just y; _ -> Nothing),
          Arm.payload "ControlChanges" ControlTrigger.codec TriggerCondition.ControlChanges (\x -> case x of TriggerCondition.ControlChanges y -> Just y; _ -> Nothing),
          Arm.payload "RoomEntered" RoomIndex.codec TriggerCondition.RoomEntered (\x -> case x of TriggerCondition.RoomEntered y -> Just y; _ -> Nothing),
          Arm.payload "PlayerActs" PlayerActsTrigger.codec TriggerCondition.PlayerActs (\x -> case x of TriggerCondition.PlayerActs y -> Just y; _ -> Nothing),
          Arm.payload "PlayerLosesGame" PlayerRef.codec TriggerCondition.PlayerLosesGame (\x -> case x of TriggerCondition.PlayerLosesGame y -> Just y; _ -> Nothing),
          Arm.payload "PlayerPlaysLand" PlaysLand.codec TriggerCondition.PlayerPlaysLand (\x -> case x of TriggerCondition.PlayerPlaysLand y -> Just y; _ -> Nothing),
          Arm.payload "PlayerManifestsDread" PlayerRelation.codec TriggerCondition.PlayerManifestsDread (\x -> case x of TriggerCondition.PlayerManifestsDread y -> Just y; _ -> Nothing),
          Arm.payload "PlayerFacesDilemma" PlayerRelation.codec TriggerCondition.PlayerFacesDilemma (\x -> case x of TriggerCondition.PlayerFacesDilemma y -> Just y; _ -> Nothing),
          Arm.payload "PlayerCommitsCrime" PlayerRelation.codec TriggerCondition.PlayerCommitsCrime (\x -> case x of TriggerCondition.PlayerCommitsCrime y -> Just y; _ -> Nothing),
          Arm.payload "PlayerExpends" PlayerExpends.codec TriggerCondition.PlayerExpends (\x -> case x of TriggerCondition.PlayerExpends y -> Just y; _ -> Nothing),
          Arm.payload "CostAnswered" CostAnsweredTrigger.codec TriggerCondition.CostAnswered (\x -> case x of TriggerCondition.CostAnswered y -> Just y; _ -> Nothing),
          Arm.payload "PlayerRollsResult" RollTrigger.codec TriggerCondition.PlayerRollsResult (\x -> case x of TriggerCondition.PlayerRollsResult y -> Just y; _ -> Nothing),
          Arm.nullary "Visit" TriggerCondition.Visit,
          Arm.nullary "ChaosEnsues" TriggerCondition.ChaosEnsues,
          Arm.optionalPayload "DaytimeChanges" Daytime.codec TriggerCondition.DaytimeChanges (\x -> case x of TriggerCondition.DaytimeChanges y -> Just y; _ -> Nothing),
          Arm.nullary "PlayersFinishVoting" TriggerCondition.PlayersFinishVoting,
          Arm.nullary "GameBegins" TriggerCondition.GameBegins,
          Arm.payload "PlayerRollsPlanarDie" PlanarDieTrigger.codec TriggerCondition.PlayerRollsPlanarDie (\x -> case x of TriggerCondition.PlayerRollsPlanarDie y -> Just y; _ -> Nothing),
          Arm.payload "TurnedUpOffDeck" ActingPermanent.codec TriggerCondition.TurnedUpOffDeck (\x -> case x of TriggerCondition.TurnedUpOffDeck y -> Just y; _ -> Nothing),
          Arm.nullary "SelfPlaneswalkedAwayFrom" TriggerCondition.SelfPlaneswalkedAwayFrom,
          Arm.payload "FlipsCoin" CoinFlipTrigger.codec TriggerCondition.FlipsCoin (\x -> case x of TriggerCondition.FlipsCoin y -> Just y; _ -> Nothing),
          Arm.nullary "SelfBecomesPlotted" TriggerCondition.SelfBecomesPlotted,
          Arm.nullary "Reflexive" TriggerCondition.Reflexive,
          Arm.payload "AttachmentChanges" AttachmentTrigger.codec TriggerCondition.AttachmentChanges (\x -> case x of TriggerCondition.AttachmentChanges y -> Just y; _ -> Nothing),
          -- CR 701.3a read from the attachment, and CR 701.3d's mirror of it. Same
          -- shape as the arm above with the Filter over the HOST instead.
          Arm.payload "PlacesSticker" PlacesSticker.codec TriggerCondition.PlacesSticker (\x -> case x of TriggerCondition.PlacesSticker y -> Just y; _ -> Nothing)
        ]

tagOf :: TriggerCondition.TriggerCondition -> String
tagOf x = case x of
  TriggerCondition.Enters {} -> "Enters"
  TriggerCondition.StepBegins {} -> "StepBegins"
  TriggerCondition.StateIs {} -> "StateIs"
  TriggerCondition.DealsDamage {} -> "DealsDamage"
  TriggerCondition.IsDealtDamage {} -> "IsDealtDamage"
  TriggerCondition.PlayerIsDealtDamage {} -> "PlayerIsDealtDamage"
  TriggerCondition.PermanentsDealDamageToPlayer {} -> "PermanentsDealDamageToPlayer"
  TriggerCondition.CreatureDealtCombatDamageToMonarch {} -> "CreatureDealtCombatDamageToMonarch"
  TriggerCondition.CreaturesDealtCombatDamageToInitiative {} -> "CreaturesDealtCombatDamageToInitiative"
  TriggerCondition.PlayerTookInitiative {} -> "PlayerTookInitiative"
  TriggerCondition.Attacks {} -> "Attacks"
  TriggerCondition.Blocks {} -> "Blocks"
  TriggerCondition.SelfRevealedForMiracle {} -> "SelfRevealedForMiracle"
  TriggerCondition.RevealedThisWay {} -> "RevealedThisWay"
  TriggerCondition.Discards {} -> "Discards"
  TriggerCondition.Mills {} -> "Mills"
  TriggerCondition.PlayerDrawsNthCard {} -> "PlayerDrawsNthCard"
  TriggerCondition.Leaves {} -> "Leaves"
  TriggerCondition.LeavesZone {} -> "LeavesZone"
  TriggerCondition.PutIntoZone {} -> "PutIntoZone"
  TriggerCondition.BecomesTapState {} -> "BecomesTapState"
  TriggerCondition.TappedForMana {} -> "TappedForMana"
  TriggerCondition.AbilityAddsMana {} -> "AbilityAddsMana"
  TriggerCondition.SelfManaAbilityResolves {} -> "SelfManaAbilityResolves"
  TriggerCondition.Countered {} -> "Countered"
  TriggerCondition.DamageToPlayerPrevented {} -> "DamageToPlayerPrevented"
  TriggerCondition.SelfPreventsDamage {} -> "SelfPreventsDamage"
  TriggerCondition.SelfRegenerates -> "SelfRegenerates"
  TriggerCondition.LifeChanges {} -> "LifeChanges"
  TriggerCondition.CountersChange {} -> "CountersChange"
  TriggerCondition.SelfBecomesClassLevel {} -> "SelfBecomesClassLevel"
  TriggerCondition.TrackerChanges {} -> "TrackerChanges"
  TriggerCondition.SpellCast {} -> "SpellCast"
  TriggerCondition.AbilityActivated {} -> "AbilityActivated"
  TriggerCondition.PutOntoStack {} -> "PutOntoStack"
  TriggerCondition.BecomesTargeted {} -> "BecomesTargeted"
  TriggerCondition.SelfHalfUnlocked {} -> "SelfHalfUnlocked"
  TriggerCondition.RoomFullyUnlocked {} -> "RoomFullyUnlocked"
  TriggerCondition.AnyOf {} -> "AnyOf"
  TriggerCondition.CausedBy {} -> "CausedBy"
  TriggerCondition.TurnedFaceUp {} -> "TurnedFaceUp"
  TriggerCondition.Transforms {} -> "Transforms"
  TriggerCondition.PermanentActs {} -> "PermanentActs"
  TriggerCondition.FaceDownPermanentLeavesRevealed {} -> "FaceDownPermanentLeavesRevealed"
  TriggerCondition.PermanentBecomesDesignated {} -> "PermanentBecomesDesignated"
  TriggerCondition.AttachedCreatureMentors {} -> "AttachedCreatureMentors"
  TriggerCondition.Exploits {} -> "Exploits"
  TriggerCondition.Crews {} -> "Crews"
  TriggerCondition.PermanentSacrificed {} -> "PermanentSacrificed"
  TriggerCondition.AbilityWatch {} -> "AbilityWatch"
  TriggerCondition.PlayerBecomesMonarch {} -> "PlayerBecomesMonarch"
  TriggerCondition.ControlChanges {} -> "ControlChanges"
  TriggerCondition.RoomEntered {} -> "RoomEntered"
  TriggerCondition.PlayerActs {} -> "PlayerActs"
  TriggerCondition.PlayerLosesGame {} -> "PlayerLosesGame"
  TriggerCondition.PlayerPlaysLand {} -> "PlayerPlaysLand"
  TriggerCondition.PlayerManifestsDread {} -> "PlayerManifestsDread"
  TriggerCondition.PlayerFacesDilemma {} -> "PlayerFacesDilemma"
  TriggerCondition.PlayerCommitsCrime {} -> "PlayerCommitsCrime"
  TriggerCondition.PlayerExpends {} -> "PlayerExpends"
  TriggerCondition.CostAnswered {} -> "CostAnswered"
  TriggerCondition.PlayerRollsResult {} -> "PlayerRollsResult"
  TriggerCondition.Visit {} -> "Visit"
  TriggerCondition.ChaosEnsues {} -> "ChaosEnsues"
  TriggerCondition.DaytimeChanges {} -> "DaytimeChanges"
  TriggerCondition.PlayersFinishVoting {} -> "PlayersFinishVoting"
  TriggerCondition.GameBegins {} -> "GameBegins"
  TriggerCondition.PlayerRollsPlanarDie {} -> "PlayerRollsPlanarDie"
  TriggerCondition.TurnedUpOffDeck {} -> "TurnedUpOffDeck"
  TriggerCondition.SelfPlaneswalkedAwayFrom {} -> "SelfPlaneswalkedAwayFrom"
  TriggerCondition.FlipsCoin {} -> "FlipsCoin"
  TriggerCondition.SelfBecomesPlotted {} -> "SelfBecomesPlotted"
  TriggerCondition.Reflexive {} -> "Reflexive"
  TriggerCondition.AttachmentChanges {} -> "AttachmentChanges"
  TriggerCondition.PlacesSticker {} -> "PlacesSticker"
