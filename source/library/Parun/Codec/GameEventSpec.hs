{-# LANGUAGE Safe #-}

module Parun.Codec.GameEventSpec where

import qualified Data.Map as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ActivatedAbilitySourceSpec as ActivatedAbilitySourceSpec
import qualified Parun.Codec.GameEvent as GameEvent
import qualified Parun.Codec.ManaSpec as ManaSpec
import qualified Parun.Codec.ProjectedCharacteristicsSpec as ProjectedCharacteristicsSpec
import qualified Parun.Codec.TappedForManaSpec as TappedForManaSpec
import qualified Parun.Codec.TriggeredAbilitySourceSpec as TriggeredAbilitySourceSpec
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityFacts as AbilityFacts
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityPutOntoStack as AbilityPutOntoStack
import qualified Parun.Types.AbilityTriggered as AbilityTriggered
import qualified Parun.Types.AbilityWasActivated as AbilityWasActivated
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.Announced as Announced
import qualified Parun.Types.AnnouncedChoice as AnnouncedChoice
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AttackerBlocked as AttackerBlocked
import qualified Parun.Types.AttackerDeclared as AttackerDeclared
import qualified Parun.Types.AttackerUnblocked as AttackerUnblocked
import qualified Parun.Types.Ballot as Ballot
import qualified Parun.Types.BallotChoice as BallotChoice
import qualified Parun.Types.BecameAttached as BecameAttached
import qualified Parun.Types.BecameAttacked as BecameAttacked
import qualified Parun.Types.BecameBlocking as BecameBlocking
import qualified Parun.Types.BecameDesignated as BecameDesignated
import qualified Parun.Types.BecameTapped as BecameTapped
import qualified Parun.Types.BecameTarget as BecameTarget
import qualified Parun.Types.BecameUnattached as BecameUnattached
import qualified Parun.Types.BecameUntapped as BecameUntapped
import qualified Parun.Types.BlockProducer as BlockProducer
import qualified Parun.Types.BlocksDeclared as BlocksDeclared
import qualified Parun.Types.CandidateId as CandidateId
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastOrigin as CastOrigin
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.ChaosCause as ChaosCause
import qualified Parun.Types.ChoseSecretly as ChoseSecretly
import qualified Parun.Types.ClassLevel as ClassLevel
import qualified Parun.Types.ClassLevelChange as ClassLevelChange
import qualified Parun.Types.CoinFlipped as CoinFlipped
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CommittedCrime as CommittedCrime
import qualified Parun.Types.ControlChanged as ControlChanged
import qualified Parun.Types.Convoking as Convoking
import qualified Parun.Types.CostAnswer as CostAnswer
import qualified Parun.Types.CostAnswered as CostAnswered
import qualified Parun.Types.CountedAct as CountedAct
import qualified Parun.Types.CounterChange as CounterChange
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Countering as Countering
import qualified Parun.Types.CountersPlaced as CountersPlaced
import qualified Parun.Types.Crewing as Crewing
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.Crowned as Crowned
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagePrevented as DamagePrevented
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.DieResult as DieResult
import qualified Parun.Types.DiscardCause as DiscardCause
import qualified Parun.Types.Discarded as Discarded
import qualified Parun.Types.Drew as Drew
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.Enlisted as Enlisted
import qualified Parun.Types.Expended as Expended
import qualified Parun.Types.Exploited as Exploited
import qualified Parun.Types.FloatingCandidate as FloatingCandidate
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameExit as GameExit
import qualified Parun.Types.HalfUnlocked as HalfUnlocked
import qualified Parun.Types.Instructed as Instructed
import qualified Parun.Types.InstructedAct as InstructedAct
import qualified Parun.Types.KeptDrawUnrevealed as KeptDrawUnrevealed
import qualified Parun.Types.KeywordCost as KeywordCost
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.LandPlayed as LandPlayed
import qualified Parun.Types.LeftTheGame as LeftTheGame
import qualified Parun.Types.LifeChange as LifeChange
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Looked as Looked
import qualified Parun.Types.LoyaltyKind as LoyaltyKind
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaAbilityResolved as ManaAbilityResolved
import qualified Parun.Types.ManaAdded as ManaAdded
import qualified Parun.Types.ManaAddedCause as ManaAddedCause
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManifestedDread as ManifestedDread
import qualified Parun.Types.Mentored as Mentored
import qualified Parun.Types.Milled as Milled
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.MulliganDecision as MulliganDecision
import qualified Parun.Types.MulliganDeclared as MulliganDeclared
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PermanentWasSacrificed as PermanentWasSacrificed
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlanarDieFace as PlanarDieFace
import qualified Parun.Types.PlanarDieRolled as PlanarDieRolled
import qualified Parun.Types.PlanarRollCause as PlanarRollCause
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCountersPlaced as PlayerCountersPlaced
import qualified Parun.Types.PlayerCountersRemoved as PlayerCountersRemoved
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProhibitedCost as ProhibitedCost
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Regenerated as Regenerated
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.RollReading as RollReading
import qualified Parun.Types.RoomIndex as RoomIndex
import qualified Parun.Types.SacrificeCause as SacrificeCause
import qualified Parun.Types.SecretChoice as SecretChoice
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SpellWasCast as SpellWasCast
import qualified Parun.Types.SpellWasCopied as SpellWasCopied
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.StickerKind as StickerKind
import qualified Parun.Types.StickerPut as StickerPut
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapCause as TapCause
import qualified Parun.Types.TapKeyword as TapKeyword
import qualified Parun.Types.TappedForKeyword as TappedForKeyword
import qualified Parun.Types.TappedForMana as TappedForMana
import qualified Parun.Types.TappedToPay as TappedToPay
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TrackerChange as TrackerChange
import qualified Parun.Types.TrackerPlace as TrackerPlace
import qualified Parun.Types.Transformed as Transformed
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnedFaceUp as TurnedFaceUp
import qualified Parun.Types.TurnedUpOffDeck as TurnedUpOffDeck
import qualified Parun.Types.VentureMarkerEntered as VentureMarkerEntered
import qualified Parun.Types.VisitRoll as VisitRoll
import qualified Parun.Types.VoteFinished as VoteFinished
import qualified Parun.Types.Voted as Voted
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- | At least one case per GameEvent constructor. HalfUnlocked gets two, since CR
-- 709.5i's flag is a Bool whose two values are what that rule turns on and a
-- codec that dropped it would round-trip one of them unchanged. The
-- Moved/Revealed/SpellCast cases carry a
-- stand-in snapshot: this layer sits above Parun.Registry and Parun.Engine,
-- so it cannot build a real one. The registry-backed round-trip over a real
-- snapshot is in Parun.CodecIntegrationSpec.
spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.GameEvent" $ do
  Spec.it s "Moved" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.Moved (Moved.moved (ZoneChange.MkZoneChange (ObjectId.MkObjectId 1) (ObjectId.MkObjectId 2) Zone.Battlefield Zone.Graveyard) ProjectedCharacteristicsSpec.testCharacteristics))
      ( "{\"type\":\"Moved\",\"value\":{\"change\":{\"departed\":1,\"object\":2,\"from\":\"Battlefield\",\"to\":\"Graveyard\"},\"characteristics\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"otherArrivals\":[]}}"
      )
  -- CR 713.8's second card, whose destination differs from the departure's
  -- origin the same way a Moved event's does -- and which carries no snapshot.
  Spec.it s "CardArrived" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.CardArrived (ZoneChange.MkZoneChange (ObjectId.MkObjectId 1) (ObjectId.MkObjectId 3) Zone.Battlefield Zone.Graveyard))
      "{\"type\":\"CardArrived\",\"value\":{\"departed\":1,\"object\":3,\"from\":\"Battlefield\",\"to\":\"Graveyard\"}}"
  -- A NONZERO toxic value and a PRESENT lifelink payee, so the CR 702.164b and
  -- CR 702.15b riders round-trip rather than getting defaulted past.
  Spec.it s "DamageDealt" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.DamageDealt (DamageEvent.MkDamageEvent (ObjectId.MkObjectId 1) (Recipient.ToPlayer (PlayerId.MkPlayerId 1)) 2 0 True False False 3 (Just (PlayerId.MkPlayerId 2)) Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty mempty Nothing Nothing DamageKind.Combat False False False False False False False))
      ( "{\"type\":\"DamageDealt\",\"value\":{\"source\":1,\"target\":{\"type\":\"ToPlayer\",\"value\":1},\"amount\":2,"
          <> "\"dealtByDeathtouch\":true,\"dealtByToxic\":3,\"dealtByLifelink\":2,\"kind\":\"Combat\"}}"
      )
  -- CR 615.13's record, carrying the applying instance's CR 614.5 identity
  -- alongside the damage's source and what it prevented for each recipient.
  Spec.it s "DamagePrevented" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.DamagePrevented (DamagePrevented.MkDamagePrevented (CandidateId.OfFloating (FloatingCandidate.MkFloatingCandidate (ObjectId.MkObjectId 4) (Timestamp.MkTimestamp 6))) (Map.singleton (ObjectId.MkObjectId 9) (Map.singleton (Recipient.ToPlayer (PlayerId.MkPlayerId 1)) 3))))
      ( "{\"type\":\"DamagePrevented\",\"value\":{\"by\":{\"type\":\"OfFloating\",\"value\":{\"source\":4,\"timestamp\":6}},"
          <> "\"amounts\":[{\"key\":9,\"value\":[{\"key\":{\"type\":\"ToPlayer\",\"value\":1},\"value\":3}]}]}}"
      )
  Spec.it s "Regenerated" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.Regenerated (Regenerated.MkRegenerated (ObjectId.MkObjectId 9) (Just (ObjectId.MkObjectId 12))))
      "{\"type\":\"Regenerated\",\"value\":{\"permanent\":9,\"resolution\":12}}"
  Spec.it s "StepBegan" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.StepBegan (StepBegan.MkStepBegan (Phase.Ending EndingStep.EndStep) (PlayerId.MkPlayerId 0)))
      " {\"type\":\"StepBegan\",\"value\":{\"phase\":{\"type\":\"Ending\",\"value\":\"EndStep\"},\"player\":0}} "
  Spec.it s "SpellCast" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.SpellCast (SpellWasCast.MkSpellWasCast (PlayerId.MkPlayerId 0) (ObjectId.MkObjectId 7) ProjectedCharacteristicsSpec.testCharacteristics Set.empty (Just Zone.Hand) Nothing Nothing Map.empty Set.empty Nothing [] Nothing (Mana.MkMana []) False Set.empty False))
      ( "{\"type\":\"SpellCast\",\"value\":{\"player\":0,\"spell\":7,\"characteristics\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"zone\":\"Hand\"}}"
      )
  Spec.it s "SpellCopied" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.SpellCopied (SpellWasCopied.MkSpellWasCopied (PlayerId.MkPlayerId 1) (ObjectId.MkObjectId 7)))
      " {\"type\":\"SpellCopied\",\"value\":{\"player\":1,\"copy\":7}} "
  Spec.it s "AbilityPutOntoStack" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.AbilityPutOntoStack (AbilityPutOntoStack.MkAbilityPutOntoStack (PlayerId.MkPlayerId 1) (ObjectId.MkObjectId 7) False))
      " {\"type\":\"AbilityPutOntoStack\",\"value\":{\"controller\":1,\"ability\":7}} "
  Spec.it s "AbilityPutOntoStack, concealed" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.AbilityPutOntoStack (AbilityPutOntoStack.MkAbilityPutOntoStack (PlayerId.MkPlayerId 1) (ObjectId.MkObjectId 7) True))
      " {\"type\":\"AbilityPutOntoStack\",\"value\":{\"controller\":1,\"ability\":7,\"concealed\":true}} "
  Spec.it s "BecameMonarch" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.BecameMonarch (Crowned.MkCrowned Crown.HeadChef (PlayerId.MkPlayerId 0)))
      " {\"type\":\"BecameMonarch\",\"value\":{\"crown\":\"HeadChef\",\"player\":0}} "
  Spec.it s "TookInitiative" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.TookInitiative (PlayerId.MkPlayerId 0))
      " {\"type\":\"TookInitiative\",\"value\":0} "
  -- CR 702.29c/d's two-descriptions-one-event shape: ToPayCyclingCost is the
  -- payload that ALSO satisfies a "cycles or discards" trigger once, not twice.
  Spec.it s "Discarded" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.Discarded (Discarded.MkDiscarded (PlayerId.MkPlayerId 0) (ObjectId.MkObjectId 7) DiscardCause.ToPayCyclingCost Nothing Nothing Nothing))
      " {\"type\":\"Discarded\",\"value\":{\"player\":0,\"card\":7,\"cause\":\"ToPayCyclingCost\",\"madness\":null}} "
  -- CR 121.1's draw, with the ordinal CR 702.94a asks about. A player id and an
  -- ordinal, deliberately different numbers, so a codec that swapped them fails.
  Spec.it s "Drew" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.Drew (Drew.MkDrew (PlayerId.MkPlayerId 3) 2 False (ObjectId.MkObjectId 7)))
      " {\"type\":\"Drew\",\"value\":{\"player\":3,\"nth\":2,\"card\":7}} "
  Spec.it s "Revealed" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.Revealed (Revealed.MkRevealed (PlayerId.MkPlayerId 0) (ObjectId.MkObjectId 7) (RevealCause.ForMiracle (KeywordCost.ManaCostReducedBy (ManaCost.MkManaCost []))) ProjectedCharacteristicsSpec.testCharacteristics))
      ("{\"type\":\"Revealed\",\"value\":{\"player\":0,\"card\":7,\"cause\":{\"type\":\"ForMiracle\",\"value\":{\"type\":\"ManaCostReducedBy\",\"value\":[]}},\"characteristics\":" <> ProjectedCharacteristicsSpec.testCharacteristicsJson <> "}}")
  Spec.it s "KeptDrawUnrevealed" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.KeptDrawUnrevealed (KeptDrawUnrevealed.MkKeptDrawUnrevealed (PlayerId.MkPlayerId 0) (ObjectId.MkObjectId 7)))
      " {\"type\":\"KeptDrawUnrevealed\",\"value\":{\"player\":0,\"under\":7}} "
  Spec.it s "Looked" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.Looked (Looked.MkLooked (PlayerId.MkPlayerId 0) (ObjectId.MkObjectId 7) ProjectedCharacteristicsSpec.testCharacteristics (Set.fromList [PlayerId.MkPlayerId 0, PlayerId.MkPlayerId 2])))
      ("{\"type\":\"Looked\",\"value\":{\"player\":0,\"card\":7,\"characteristics\":" <> ProjectedCharacteristicsSpec.testCharacteristicsJson <> ",\"audience\":[0,2]}}")
  Spec.it s "Voted" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.Voted (Voted.MkVoted (Ballot.MkBallot (PlayerId.MkPlayerId 1) (BallotChoice.ForWord (SlotName.MkSlotName (Text.pack "truth")))) (Set.fromList [PlayerId.MkPlayerId 1, PlayerId.MkPlayerId 2]) False))
      " {\"type\":\"Voted\",\"value\":{\"ballot\":{\"voter\":1,\"choice\":{\"type\":\"ForWord\",\"value\":\"truth\"}},\"audience\":[1,2]}} "
  Spec.it s "ChoseSecretly" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.ChoseSecretly (ChoseSecretly.MkChoseSecretly (SecretChoice.MkSecretChoice (PlayerId.MkPlayerId 0) (ObjectId.MkObjectId 7) (AnnouncedChoice.MkSubtype (Subtype.Listed ListedSubtype.Merfolk))) (Set.fromList [PlayerId.MkPlayerId 0, PlayerId.MkPlayerId 2]) (Set.fromList [AnnouncedChoice.MkSubtype (Subtype.Listed ListedSubtype.Merfolk), AnnouncedChoice.MkNumber 3])))
      " {\"type\":\"ChoseSecretly\",\"value\":{\"choice\":{\"player\":0,\"object\":7,\"choice\":{\"type\":\"Subtype\",\"value\":\"Merfolk\"}},\"audience\":[0,2],\"among\":[{\"type\":\"Subtype\",\"value\":\"Merfolk\"},{\"type\":\"Number\",\"value\":3}]}} "
  Spec.it s "Announced" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.Announced (Announced.MkAnnounced (PlayerId.MkPlayerId 0) (ObjectId.MkObjectId 7) (AnnouncedChoice.MkColors (Set.singleton Color.Red))))
      " {\"type\":\"Announced\",\"value\":{\"player\":0,\"object\":7,\"choice\":{\"type\":\"Colors\",\"value\":[\"Red\"]}}} "
  Spec.it s "ChoiceRevealed" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.ChoiceRevealed (SecretChoice.MkSecretChoice (PlayerId.MkPlayerId 0) (ObjectId.MkObjectId 7) (AnnouncedChoice.MkSubtype (Subtype.Listed ListedSubtype.Merfolk))))
      " {\"type\":\"ChoiceRevealed\",\"value\":{\"player\":0,\"object\":7,\"choice\":{\"type\":\"Subtype\",\"value\":\"Merfolk\"}}} "
  -- Two ballots, so a codec that reordered them would fail.
  Spec.it s "VoteFinished" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.VoteFinished (VoteFinished.MkVoteFinished (Set.fromList [PlayerId.MkPlayerId 0, PlayerId.MkPlayerId 1]) (Seq.fromList [Ballot.MkBallot (PlayerId.MkPlayerId 1) (BallotChoice.ForWord (SlotName.MkSlotName (Text.pack "truth"))), Ballot.MkBallot (PlayerId.MkPlayerId 0) (BallotChoice.ForWord (SlotName.MkSlotName (Text.pack "consequences")))]) True))
      " {\"type\":\"VoteFinished\",\"value\":{\"voters\":[0,1],\"ballots\":[{\"voter\":1,\"choice\":{\"type\":\"ForWord\",\"value\":\"truth\"}},{\"voter\":0,\"choice\":{\"type\":\"ForWord\",\"value\":\"consequences\"}}],\"secret\":true}} "
  -- An object, a player, CR 508.1b's announcement and CR 506.5's declaration
  -- size. Distinct numbers throughout, so a codec that permuted them would fail,
  -- and the announcement is a PLANESWALKER rather than the defending player: the
  -- two fields are what rule 508.3a's two sentences read apart, so a codec that
  -- derived one from the other would not round-trip this.
  Spec.it s "AttackerDeclared" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.AttackerDeclared (AttackerDeclared.MkAttackerDeclared (ObjectId.MkObjectId 3) (PlayerId.MkPlayerId 1) (AttackTarget.OfPlaneswalker (ObjectId.MkObjectId 5)) 4 (PlayerId.MkPlayerId 0) (ObjectSnapshot.MkObjectSnapshot (ObjectId.MkObjectId 3) ProjectedCharacteristicsSpec.testCharacteristics (Just (PlayerId.MkPlayerId 0)) (PlayerId.MkPlayerId 0) Zone.Battlefield Zone.Battlefield Set.empty)))
      ( " {\"type\":\"AttackerDeclared\",\"value\":{\"attacker\":3,\"defender\":1,\"target\":{\"type\":\"OfPlaneswalker\",\"value\":5},\"count\":4,\"attackingPlayer\":0,\"snapshot\":{\"object\":3,\"characteristics\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"controller\":0,\"owner\":0,\"zone\":\"Battlefield\"}}} "
      )
  -- AttackerDeclared's grouping sibling: the target and the player who declared,
  -- with no creature and no count -- CR 508.3b's subject beside CR 508.3e's.
  Spec.it s "BecameAttacked" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.BecameAttacked (BecameAttacked.MkBecameAttacked (PlayerId.MkPlayerId 2) (AttackTarget.OfPlaneswalker (ObjectId.MkObjectId 6))))
      " {\"type\":\"BecameAttacked\",\"value\":{\"attacker\":2,\"target\":{\"type\":\"OfPlaneswalker\",\"value\":6}}} "
  -- CR 508.3d's once-per-declaration sibling: one PLAYER, the one who declared,
  -- where the arm above carries what was attacked and AttackerDeclared carries
  -- CR 508.5's defending player.
  Spec.it s "AttackersDeclared" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.AttackersDeclared (PlayerId.MkPlayerId 7))
      " {\"type\":\"AttackersDeclared\",\"value\":7} "
  Spec.it s "BandDeclared" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.BandDeclared (Set.fromList [ObjectId.MkObjectId 3, ObjectId.MkObjectId 5]))
      " {\"type\":\"BandDeclared\",\"value\":[3,5]} "
  -- Two ObjectIds and not an object and a player, unlike the sibling above: CR
  -- 509.1a's declaration pairs a blocker with the creature it blocks. Distinct
  -- numbers, so a codec that swapped the pair would fail.
  Spec.it s "BecameBlocking" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.BecameBlocking (BecameBlocking.MkBecameBlocking {BecameBlocking.blocker = ObjectId.MkObjectId 6, BecameBlocking.attacker = ObjectId.MkObjectId 7, BecameBlocking.producer = BlockProducer.Declared, BecameBlocking.attackerWasBlocked = False, BecameBlocking.blockersBefore = Set.empty, BecameBlocking.blockerSnapshot = ObjectSnapshot.MkObjectSnapshot (ObjectId.MkObjectId 6) ProjectedCharacteristicsSpec.testCharacteristics (Just (PlayerId.MkPlayerId 0)) (PlayerId.MkPlayerId 0) Zone.Battlefield Zone.Battlefield Set.empty, BecameBlocking.attackerSnapshot = ObjectSnapshot.MkObjectSnapshot (ObjectId.MkObjectId 7) ProjectedCharacteristicsSpec.testCharacteristics (Just (PlayerId.MkPlayerId 0)) (PlayerId.MkPlayerId 0) Zone.Battlefield Zone.Battlefield Set.empty}))
      ( " {\"type\":\"BecameBlocking\",\"value\":{\"blocker\":6,\"attacker\":7,\"blockerSnapshot\":{\"object\":6,\"characteristics\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"controller\":0,\"owner\":0,\"zone\":\"Battlefield\"},\"attackerSnapshot\":{\"object\":7,\"characteristics\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"controller\":0,\"owner\":0,\"zone\":\"Battlefield\"}}} "
      )
  -- An object and a SET: CR 509.3a's event is per blocking creature, and the
  -- set beside it is the attackers it took (CR 509.3e). Distinct numbers again,
  -- so a codec that swapped them would fail.
  Spec.it s "BlocksDeclared" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.BlocksDeclared (BlocksDeclared.MkBlocksDeclared (ObjectId.MkObjectId 9) (Set.singleton (ObjectId.MkObjectId 2))))
      " {\"type\":\"BlocksDeclared\",\"value\":{\"blocker\":9,\"blocked\":[2]}} "
  -- An object, a player and a set: CR 509.3c's event is per blocked ATTACKER,
  -- and CR 508.5's defending player and the creatures that blocked it (CR
  -- 509.3e) ride it. Three distinct numbers.
  Spec.it s "AttackerBlocked" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.AttackerBlocked (AttackerBlocked.MkAttackerBlocked (ObjectId.MkObjectId 8) (PlayerId.MkPlayerId 2) (Set.singleton (ObjectId.MkObjectId 3))))
      " {\"type\":\"AttackerBlocked\",\"value\":{\"attacker\":8,\"defender\":2,\"blockers\":[3]}} "
  -- CR 509.1h's other branch: the attacker and CR 508.5's defending player, and
  -- no count of the blockers there were none of.
  Spec.it s "AttackerUnblocked" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.AttackerUnblocked (AttackerUnblocked.MkAttackerUnblocked (ObjectId.MkObjectId 8) (PlayerId.MkPlayerId 2)))
      " {\"type\":\"AttackerUnblocked\",\"value\":{\"attacker\":8,\"defender\":2}} "
  Spec.it s "SpellCountered" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.SpellCountered (Countering.MkCountering (ObjectId.MkObjectId 4) (ObjectId.MkObjectId 5) (PlayerId.MkPlayerId 1) Nothing (PlayerId.MkPlayerId 3)))
      " {\"type\":\"SpellCountered\",\"value\":{\"countered\":4,\"source\":5,\"controller\":1,\"holder\":3}} "
  -- CR 701.6a's other subject over the same payload, so the tag is the whole of
  -- the difference on the wire.
  Spec.it s "AbilityCountered" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.AbilityCountered (Countering.MkCountering (ObjectId.MkObjectId 4) (ObjectId.MkObjectId 5) (PlayerId.MkPlayerId 1) Nothing (PlayerId.MkPlayerId 3)))
      " {\"type\":\"AbilityCountered\",\"value\":{\"countered\":4,\"source\":5,\"controller\":1,\"holder\":3}} "
  Spec.it s "AbilityActivated" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.AbilityActivated (AbilityWasActivated.MkAbilityWasActivated (PlayerId.MkPlayerId 1) (Just (ObjectId.MkObjectId 8)) (ObjectId.MkObjectId 7) (AbilityFacts.MkAbilityFacts Nothing Nothing AbilityKind.NonManaAbility LoyaltyKind.LoyaltyAbility (Set.singleton ProhibitedCost.EveryCost)) Nothing 0 Set.empty))
      " {\"type\":\"AbilityActivated\",\"value\":{\"player\":1,\"ability\":8,\"source\":7,\"kind\":\"NonManaAbility\",\"loyalty\":\"LoyaltyAbility\",\"costs\":[\"EveryCost\"]}} "
  Spec.it s "LifeLost" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.LifeLost (LifeChange.MkLifeChange (PlayerId.MkPlayerId 1) 2 True (Just LifeLossCause.ByEffect) Nothing))
      " {\"type\":\"LifeLost\",\"value\":{\"player\":1,\"amount\":2,\"first\":true,\"cause\":\"ByEffect\"}} "
  -- CR 119.3's other direction. A DIFFERENT tag from LifeLost above and the same
  -- payload shape, so the two must never decode to each other.
  Spec.it s "LifeGained" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.LifeGained (LifeChange.MkLifeChange (PlayerId.MkPlayerId 1) 2 True Nothing Nothing))
      " {\"type\":\"LifeGained\",\"value\":{\"player\":1,\"amount\":2,\"first\":true}} "
  -- CR 122.6. The two counts are BEFORE then AFTER, in that order, which CR
  -- 715.2b's threshold crossing needs to be able to tell apart.
  Spec.it s "CountersPut" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.CountersPut (CountersPlaced.MkCountersPlaced (PlayerId.MkPlayerId 1) (ObjectId.MkObjectId 3) CounterKind.Lore 1 2 (ObjectSnapshot.MkObjectSnapshot (ObjectId.MkObjectId 3) ProjectedCharacteristicsSpec.testCharacteristics (Just (PlayerId.MkPlayerId 0)) (PlayerId.MkPlayerId 0) Zone.Battlefield Zone.Battlefield Set.empty)))
      ( " {\"type\":\"CountersPut\",\"value\":{\"putter\":1,\"object\":3,\"kind\":{\"type\":\"Lore\"},\"before\":1,\"after\":2,\"snapshot\":{\"object\":3,\"characteristics\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"controller\":0,\"owner\":0,\"zone\":\"Battlefield\"}}} "
      )
  Spec.it s "PlayerCountersPut" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.PlayerCountersPut (PlayerCountersPlaced.MkPlayerCountersPlaced (PlayerId.MkPlayerId 1) (PlayerId.MkPlayerId 2) PlayerCounterKind.Poison 0 3))
      " {\"type\":\"PlayerCountersPut\",\"value\":{\"putter\":1,\"player\":2,\"kind\":\"Poison\",\"before\":0,\"after\":3}} "
  Spec.it s "PlayerCountersRemoved" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.PlayerCountersRemoved (PlayerCountersRemoved.MkPlayerCountersRemoved (PlayerId.MkPlayerId 2) PlayerCounterKind.Energy 3))
      " {\"type\":\"PlayerCountersRemoved\",\"value\":{\"player\":2,\"kind\":\"Energy\",\"amount\":3}} "
  -- CR 310.12b's record, and the pair runs the other way: before > after.
  Spec.it s "CountersRemoved" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.CountersRemoved (CounterChange.MkCounterChange (ObjectId.MkObjectId 3) CounterKind.Defense 2 0 (ObjectSnapshot.MkObjectSnapshot (ObjectId.MkObjectId 3) ProjectedCharacteristicsSpec.testCharacteristics (Just (PlayerId.MkPlayerId 0)) (PlayerId.MkPlayerId 0) Zone.Battlefield Zone.Battlefield Set.empty) Nothing Set.empty))
      ( " {\"type\":\"CountersRemoved\",\"value\":{\"object\":3,\"kind\":{\"type\":\"Defense\"},\"before\":2,\"after\":0,\"snapshot\":{\"object\":3,\"characteristics\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"controller\":0,\"owner\":0,\"zone\":\"Battlefield\"}}} "
      )
  -- CR 709.5c's designation, recorded by the permanent and the DOOR: CR 709.5h
  -- tells two unlock triggers on one Room apart by the half's name, so the pair
  -- has to survive the round trip together. The third field is CR 709.5i's
  -- "fully unlocks" flag, and BOTH directions of it are here, since it is exactly
  -- what the two rules disagree about: False is one door of two opening, True is
  -- the last one.
  Spec.it s "HalfUnlocked" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.HalfUnlocked (HalfUnlocked.MkHalfUnlocked (ObjectId.MkObjectId 4) (PlayerId.MkPlayerId 1) (CardName.MkCardName (Text.pack "Roaring Furnace")) False))
      " {\"type\":\"HalfUnlocked\",\"value\":{\"object\":4,\"actor\":1,\"name\":\"Roaring Furnace\",\"fully\":false}} "
  Spec.it s "HalfUnlocked carrying CR 709.5i's fully-unlocked flag" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.HalfUnlocked (HalfUnlocked.MkHalfUnlocked (ObjectId.MkObjectId 4) (PlayerId.MkPlayerId 1) (CardName.MkCardName (Text.pack "Steaming Sauna")) True))
      " {\"type\":\"HalfUnlocked\",\"value\":{\"object\":4,\"actor\":1,\"name\":\"Steaming Sauna\",\"fully\":true}} "
  -- CR 708.7, with CR 107.3d's X chosen for the cost. The payload's own round
  -- trip lives in Parun.Codec.TurnedFaceUpSpec.
  Spec.it s "TurnedFaceUp" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.TurnedFaceUp TurnedFaceUp.MkTurnedFaceUp {TurnedFaceUp.object = ObjectId.MkObjectId 5, TurnedFaceUp.player = PlayerId.MkPlayerId 1, TurnedFaceUp.announcedX = Just 2})
      " {\"type\":\"TurnedFaceUp\",\"value\":{\"object\":5,\"player\":1,\"announcedX\":2}} "
  -- CR 603.2. The action and the acting permanent alone: CR 701.44c and CR
  -- 701.50b make last known information answer who controlled it, so no seat
  -- rides along. The ACTION is all that separates a connive from an explore of
  -- the same object, so a codec that dropped it would turn one into the other.
  Spec.it s "PermanentActed" $ do
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.PermanentActed (PermanentActed.MkPermanentActed PermanentAction.Explore (ObjectId.MkObjectId 6) Nothing Nothing [] Nothing))
      " {\"type\":\"PermanentActed\",\"value\":{\"action\":\"Explore\",\"permanent\":6}} "
    Spec.assertBool
      s
      (Codec.encode GameEvent.codec (GameEvent.PermanentActed (PermanentActed.MkPermanentActed PermanentAction.Connive (ObjectId.MkObjectId 6) Nothing Nothing [] Nothing)) /= Codec.encode GameEvent.codec (GameEvent.PermanentActed (PermanentActed.MkPermanentActed PermanentAction.Explore (ObjectId.MkObjectId 6) Nothing Nothing [] Nothing)))
      "a connive and an explore of the same object encode differently"
    -- CR 701.44a's reveal rides along, Nicanzil, Current Conductor's reading.
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.PermanentActed (PermanentActed.MkPermanentActed PermanentAction.Explore (ObjectId.MkObjectId 6) (Just (Revealed.MkRevealed (PlayerId.MkPlayerId 0) (ObjectId.MkObjectId 7) RevealCause.Ordinary ProjectedCharacteristicsSpec.testCharacteristics)) Nothing [] Nothing))
      ("{\"type\":\"PermanentActed\",\"value\":{\"action\":\"Explore\",\"permanent\":6,\"revealed\":{\"player\":0,\"card\":7,\"cause\":{\"type\":\"Ordinary\"},\"characteristics\":" <> ProjectedCharacteristicsSpec.testCharacteristicsJson <> "}}}")
    -- CR 702.24a's payment rides along, Balduvian Fallen's "spent this way",
    -- and its payers, Hibernation's End's "you pay".
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.PermanentActed (PermanentActed.MkPermanentActed PermanentAction.PayCumulativeUpkeep (ObjectId.MkObjectId 6) Nothing (Just (Mana.MkMana [ManaSpec.plain (ManaType.Colored Color.Black)])) [PlayerId.MkPlayerId 1] Nothing))
      ("{\"type\":\"PermanentActed\",\"value\":{\"action\":\"PayCumulativeUpkeep\",\"permanent\":6,\"spent\":[" <> ManaSpec.plainJson "{\"type\":\"Colored\",\"value\":\"Black\"}" <> "],\"payers\":[1]}}")
  -- CR 701.27a, the different game action CR 701.27b holds it apart from. More
  -- than one field: CR 701.27f reads what the permanent turned INTO, and CR
  -- 603.10 adds the two axes CR 109.3 keeps out of that. The two CR 603.10 axes
  -- are at their defaults here and covered by Parun.Codec.TransformedSpec, which
  -- is where the payload's own round trip lives.
  Spec.it s "Transformed" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.Transformed Transformed.MkTransformed {Transformed.object = ObjectId.MkObjectId 5, Transformed.characteristics = ProjectedCharacteristicsSpec.testCharacteristics, Transformed.controller = Nothing, Transformed.attachments = Set.empty, Transformed.lapsedGrants = Set.empty})
      ("{\"type\":\"Transformed\",\"value\":{\"object\":5,\"characteristics\":" <> ProjectedCharacteristicsSpec.testCharacteristicsJson <> "}}")
  -- CR 702.112b. One id: the designation says only which permanent got it.
  Spec.it s "BecameDesignated Renowned" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.BecameDesignated (BecameDesignated.MkBecameDesignated Designation.Renowned (ObjectId.MkObjectId 5)))
      " {\"type\":\"BecameDesignated\",\"value\":{\"designation\":\"Renowned\",\"object\":5}} "
  Spec.it s "BecameDesignated Monstrous" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.BecameDesignated (BecameDesignated.MkBecameDesignated Designation.Monstrous (ObjectId.MkObjectId 5)))
      " {\"type\":\"BecameDesignated\",\"value\":{\"designation\":\"Monstrous\",\"object\":5}} "
  -- CR 702.134c: the mentor first, the creature it mentored second. Distinct ids
  -- prove the order, which is what "put a shield counter on THAT creature" reads.
  Spec.it s "Mentored" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.Mentored (Mentored.MkMentored (ObjectId.MkObjectId 6) (ObjectId.MkObjectId 7)))
      " {\"type\":\"Mentored\",\"value\":{\"mentor\":6,\"mentored\":7}} "
  -- CR 702.110b: the exploiter and the creature it exploited, Mentored's two ids
  -- for its reason -- the second is chosen as rule 702.110a's ability resolves.
  Spec.it s "Exploited" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.Exploited (Exploited.MkExploited (ObjectId.MkObjectId 8) (ObjectId.MkObjectId 9)))
      " {\"type\":\"Exploited\",\"value\":{\"exploiter\":8,\"exploited\":9}} "
  -- CR 702.154c: the enlister and the creature it tapped, distinct ids so a
  -- codec that crossed them goes red.
  Spec.it s "Enlisted" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.Enlisted (Enlisted.MkEnlisted (ObjectId.MkObjectId 10) (ObjectId.MkObjectId 11)))
      " {\"type\":\"Enlisted\",\"value\":{\"enlister\":10,\"enlisted\":11}} "
  -- CR 702.51c: the spell and the creatures tapped to pay for mana in its total
  -- cost, two convokers so a codec that dropped all but one goes red.
  Spec.it s "Convoked" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      ( GameEvent.Convoked
          Convoking.MkConvoking
            { Convoking.spell = ObjectId.MkObjectId 14,
              Convoking.convokedBy = Set.fromList [ObjectId.MkObjectId 15, ObjectId.MkObjectId 16]
            }
      )
      " {\"type\":\"Convoked\",\"value\":{\"convokedBy\":[15,16],\"spell\":14}} "
  -- CR 702.122e: the Vehicle whose crew ability resolved, and CR 702.122b's
  -- creatures that crewed it. The Vehicle is not among them -- rule 702.122a's
  -- "other" creatures -- so the fixture keeps the two sides apart.
  Spec.it s "BecameCrewed" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      ( GameEvent.BecameCrewed
          Crewing.MkCrewing
            { Crewing.vehicle = ObjectId.MkObjectId 9,
              Crewing.crewedBy = Set.fromList [ObjectId.MkObjectId 10]
            }
      )
      " {\"type\":\"BecameCrewed\",\"value\":{\"crewedBy\":[10],\"vehicle\":9}} "
  -- CR 702.171c: the Mount and a creature tapped to pay its saddle cost.
  Spec.it s "TappedForKeyword" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      ( GameEvent.TappedForKeyword
          TappedForKeyword.MkTappedForKeyword
            { TappedForKeyword.keyword = TapKeyword.Saddle,
              TappedForKeyword.permanent = ObjectId.MkObjectId 17,
              TappedForKeyword.creature = ObjectId.MkObjectId 18
            }
      )
      " {\"type\":\"TappedForKeyword\",\"value\":{\"keyword\":\"Saddle\",\"permanent\":17,\"creature\":18}} "
  -- CR 701.21a: the sacrificing player and the permanent, in that order, and the
  -- id is the PRE-MOVE one -- the record is written before the zone change, which
  -- is CR 603.10a's look-back.
  Spec.it s "PermanentSacrificed" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.PermanentSacrificed (PermanentWasSacrificed.MkPermanentWasSacrificed (PlayerId.MkPlayerId 0) (ObjectId.MkObjectId 6) SacrificeCause.Ordinary []))
      " {\"type\":\"PermanentSacrificed\",\"value\":{\"player\":0,\"permanent\":6}} "
  -- CR 603.3b: the ability's source (CR 113.7), its controller as it triggered
  -- (CR 603.3a) and the condition that says which ability it was.
  Spec.it s "AbilityTriggered" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      ( GameEvent.AbilityTriggered
          AbilityTriggered.MkAbilityTriggered
            { AbilityTriggered.source = TriggerSource.OfObject (ObjectId.MkObjectId 7),
              AbilityTriggered.controller = PlayerId.MkPlayerId 1,
              AbilityTriggered.ability = TriggeredAbilitySourceSpec.ability,
              AbilityTriggered.stackObject = Nothing,
              AbilityTriggered.causers = Map.empty,
              AbilityTriggered.printed = Nothing,
              AbilityTriggered.acquisition = Acquisition.Own,
              AbilityTriggered.audience = Nothing,
              AbilityTriggered.firedIn = Nothing
            }
      )
      " {\"type\":\"AbilityTriggered\",\"value\":{\"source\":{\"type\":\"OfObject\",\"value\":7},\"controller\":1,\"ability\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}}}} "
  -- The permanent, then the player control LEFT, then the player it went to. The
  -- order matters and distinct ids prove it: "when YOU lose control" reads the
  -- middle field, and a swap would make it read the gainer.
  Spec.it s "ControlChanged" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.ControlChanged (ControlChanged.MkControlChanged (ObjectId.MkObjectId 8) (PlayerId.MkPlayerId 2) (PlayerId.MkPlayerId 3)))
      " {\"type\":\"ControlChanged\",\"value\":{\"object\":8,\"before\":2,\"after\":3}} "
  Spec.it s "VentureMarkerEntered" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.VentureMarkerEntered (VentureMarkerEntered.MkVentureMarkerEntered (PlayerId.MkPlayerId 1) (ObjectId.MkObjectId 4) (RoomIndex.MkRoomIndex 2)))
      " {\"type\":\"VentureMarkerEntered\",\"value\":{\"player\":1,\"dungeon\":4,\"room\":2}} "
  -- The targeted recipient, then the spell or ability that named it, then which
  -- kind of stack object that was, then its controller. Distinct ids prove the
  -- order: CR 702.21a counters the SECOND field and offers the cost to the
  -- fourth, and a swap would counter the warded permanent.
  Spec.it s "BecameTarget" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.BecameTarget (BecameTarget.MkBecameTarget (Recipient.ToObject (ObjectId.MkObjectId 9)) (ObjectId.MkObjectId 10) StackObjectKind.ActivatedAbility (PlayerId.MkPlayerId 2) Nothing Nothing True))
      " {\"type\":\"BecameTarget\",\"value\":{\"targeted\":{\"type\":\"ToObject\",\"value\":9},\"source\":10,\"kind\":\"ActivatedAbility\",\"controller\":2}} "
  -- CR 115.1's other kind of target, and CR 112.1's other kind of stack object:
  -- Dormant Gomazoa's event, which the object case above cannot stand in for
  -- since both fields differ.
  Spec.it s "BecameTarget of a player, by a spell" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.BecameTarget (BecameTarget.MkBecameTarget (Recipient.ToPlayer (PlayerId.MkPlayerId 3)) (ObjectId.MkObjectId 11) StackObjectKind.Spell (PlayerId.MkPlayerId 2) Nothing Nothing True))
      " {\"type\":\"BecameTarget\",\"value\":{\"targeted\":{\"type\":\"ToPlayer\",\"value\":3},\"source\":11,\"kind\":\"Spell\",\"controller\":2}} "
  -- CR 115.7: a target a change made, stamped with the change's source.
  Spec.it s "BecameTarget by a change of targets" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.BecameTarget (BecameTarget.MkBecameTarget (Recipient.ToPlayer (PlayerId.MkPlayerId 3)) (ObjectId.MkObjectId 11) StackObjectKind.Spell (PlayerId.MkPlayerId 2) Nothing (Just (ObjectId.MkObjectId 12)) True))
      " {\"type\":\"BecameTarget\",\"value\":{\"targeted\":{\"type\":\"ToPlayer\",\"value\":3},\"source\":11,\"kind\":\"Spell\",\"controller\":2,\"changedBy\":12}} "
  -- CR 707.10d: a copy's target no player chose.
  Spec.it s "BecameTarget no player chose" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.BecameTarget (BecameTarget.MkBecameTarget (Recipient.ToPlayer (PlayerId.MkPlayerId 3)) (ObjectId.MkObjectId 11) StackObjectKind.Spell (PlayerId.MkPlayerId 2) Nothing Nothing False))
      " {\"type\":\"BecameTarget\",\"value\":{\"targeted\":{\"type\":\"ToPlayer\",\"value\":3},\"source\":11,\"kind\":\"Spell\",\"controller\":2,\"chosen\":false}} "
  -- CR 800.4a / 730.4a. The id and the zone it left: the object left the game,
  -- so there is no destination zone to carry and no new incarnation to name.
  Spec.it s "LeftTheGame" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.LeftTheGame (LeftTheGame.MkLeftTheGame (ObjectId.MkObjectId 7) Zone.Battlefield GameExit.OwnerLeft True))
      " {\"type\":\"LeftTheGame\",\"value\":{\"object\":7,\"from\":\"Battlefield\",\"cause\":\"OwnerLeft\",\"revealed\":true}} "
  -- CR 702.26n. The new object in exile.
  Spec.it s "ArrivedUnseen" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.ArrivedUnseen (ObjectId.MkObjectId 7))
      " {\"type\":\"ArrivedUnseen\",\"value\":7} "
  -- CR 603.9. One player id: the player who lost.
  Spec.it s "LostTheGame" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.LostTheGame (PlayerId.MkPlayerId 2))
      " {\"type\":\"LostTheGame\",\"value\":2} "
  -- CR 701.17a. Two cards in one entry, milled at once (Contaminated Drink's ruling).
  Spec.it s "Milled" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.Milled (Milled.MkMilled (PlayerId.MkPlayerId 1) (Seq.fromList [ObjectId.MkObjectId 3, ObjectId.MkObjectId 4])))
      " {\"type\":\"Milled\",\"value\":{\"player\":1,\"cards\":[3,4]}} "
  -- CR 603.2 / 609.1. The action, the acting player and what caused the act.
  Spec.it s "PlayerActed" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.PlayerActed (PlayerActed.MkPlayerActed PlayerAction.CompleteDungeon (PlayerId.MkPlayerId 5) Nothing))
      " {\"type\":\"PlayerActed\",\"value\":{\"action\":\"CompleteDungeon\",\"player\":5}} "
  Spec.it s "PlayerActed under a cause" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.PlayerActed (PlayerActed.MkPlayerActed PlayerAction.Shuffle (PlayerId.MkPlayerId 5) (Just (Cause.MkCause (PlayerId.MkPlayerId 1) (ObjectId.MkObjectId 7) Nothing Nothing))))
      " {\"type\":\"PlayerActed\",\"value\":{\"action\":\"Shuffle\",\"player\":5,\"causedBy\":{\"controller\":1,\"source\":7}}} "
  -- CR 103.5 / 103.5c.
  Spec.it s "MulliganDeclared" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.MulliganDeclared (MulliganDeclared.MkMulliganDeclared (PlayerId.MkPlayerId 1) MulliganDecision.Mulligan 2))
      " {\"type\":\"MulliganDeclared\",\"value\":{\"player\":1,\"decision\":\"Mulligan\",\"bottomCount\":2}} "
  -- CR 103.1.
  Spec.it s "PickedToChooseStarter" $
    CommonSpec.assertCodec s GameEvent.codec (GameEvent.PickedToChooseStarter (PlayerId.MkPlayerId 1)) " {\"type\":\"PickedToChooseStarter\",\"value\":1} "
  -- CR 103.1.
  Spec.it s "StartingPlayerDetermined" $
    CommonSpec.assertCodec s GameEvent.codec (GameEvent.StartingPlayerDetermined (PlayerId.MkPlayerId 0)) " {\"type\":\"StartingPlayerDetermined\",\"value\":0} "
  -- CR 305.1. The player, the land as it arrived, and the zone it was played
  -- from, which is what Urianger Augurelt's condition reads.
  Spec.it s "LandPlayed" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.LandPlayed (LandPlayed.MkLandPlayed (PlayerId.MkPlayerId 1) (ObjectId.MkObjectId 7) (CastOrigin.FromZone Zone.Exile) Nothing Nothing))
      " {\"type\":\"LandPlayed\",\"value\":{\"player\":1,\"land\":7,\"from\":{\"type\":\"FromZone\",\"value\":\"Exile\"}}} "
  -- CR 701.62b. The cards the process put into the graveyard ride along, the
  -- "this way" a trigger on it reads back.
  Spec.it s "ManifestedDread" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.ManifestedDread (ManifestedDread.MkManifestedDread (PlayerId.MkPlayerId 1) (Seq.fromList [ObjectId.MkObjectId 5])))
      " {\"type\":\"ManifestedDread\",\"value\":{\"player\":1,\"cards\":[5]}} "
  -- CR 700.17. The chooser and the spell or ability, distinct numbers so a codec
  -- that swapped them would not round-trip.
  Spec.it s "Instructed" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.Instructed (Instructed.MkInstructed InstructedAct.FaceDilemma (Just (PlayerId.MkPlayerId 1)) (ObjectId.MkObjectId 5)))
      " {\"type\":\"Instructed\",\"value\":{\"act\":\"FaceDilemma\",\"player\":1,\"object\":5}} "
  -- CR 700.13, on Instructed's terms.
  Spec.it s "CommittedCrime" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.CommittedCrime (CommittedCrime.MkCommittedCrime (PlayerId.MkPlayerId 1) (ObjectId.MkObjectId 5)))
      " {\"type\":\"CommittedCrime\",\"value\":{\"player\":1,\"object\":5}} "
  -- CR 700.14. Distinct totals, so a codec that swapped them would not
  -- round-trip.
  Spec.it s "Expended" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.Expended (Expended.MkExpended (PlayerId.MkPlayerId 1) (ObjectId.MkObjectId 7) 2 5))
      " {\"type\":\"Expended\",\"value\":{\"player\":1,\"spell\":7,\"before\":2,\"after\":5}} "
  -- The payer and the controller distinct, so a codec that swapped them would
  -- not round-trip.
  Spec.it s "CostAnswered" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.CostAnswered (CostAnswered.MkCostAnswered (PlayerId.MkPlayerId 1) (PlayerId.MkPlayerId 0) (CostAnswer.Paid 2)))
      " {\"type\":\"CostAnswered\",\"value\":{\"payer\":1,\"controller\":0,\"answer\":{\"type\":\"Paid\",\"value\":2}}} "
  -- CR 706.2. The roller, a number distinct from it so a codec that swapped
  -- them would not round-trip, and a natural result's reading.
  Spec.it s "DieResultSettled" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.DieResultSettled DieResult.MkDieResult {DieResult.roller = PlayerId.MkPlayerId 3, DieResult.sides = 20, DieResult.result = 6, DieResult.reading = RollReading.NaturalResult, DieResult.nth = Nothing, DieResult.cause = Nothing})
      " {\"type\":\"DieResultSettled\",\"value\":{\"roller\":3,\"sides\":20,\"result\":6,\"reading\":\"NaturalResult\"}} "
  -- CR 701.52a.
  Spec.it s "RolledToVisit" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.RolledToVisit VisitRoll.MkVisitRoll {VisitRoll.rolled = DieResult.MkDieResult {DieResult.roller = PlayerId.MkPlayerId 2, DieResult.sides = 8, DieResult.result = 5, DieResult.reading = RollReading.FinalResult, DieResult.nth = Nothing, DieResult.cause = Nothing}, VisitRoll.visited = Set.singleton (ObjectId.MkObjectId 7)})
      " {\"type\":\"RolledToVisit\",\"value\":{\"rolled\":{\"roller\":2,\"sides\":8,\"result\":5},\"visited\":[7]}} "
  -- CR 701.32.
  Spec.it s "TurnedUpOffDeck" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.TurnedUpOffDeck (TurnedUpOffDeck.MkTurnedUpOffDeck SideDeck.Scheme (PlayerId.MkPlayerId 1) (ObjectId.MkObjectId 7) Set.empty))
      " {\"type\":\"TurnedUpOffDeck\",\"value\":{\"card\":7,\"deck\":\"Scheme\",\"player\":1}} "
  -- CR 311.7.
  Spec.it s "ChaosEnsued" $
    CommonSpec.assertCodec s GameEvent.codec (GameEvent.ChaosEnsued ChaosCause.PlanarDie) " {\"type\":\"ChaosEnsued\",\"value\":{\"type\":\"PlanarDie\"}} "
  -- CR 311.7's last case: for one plane card.
  Spec.it s "ChaosEnsued for an object" $
    CommonSpec.assertCodec s GameEvent.codec (GameEvent.ChaosEnsued (ChaosCause.Instruction (Just (ObjectId.MkObjectId 7)))) " {\"type\":\"ChaosEnsued\",\"value\":{\"type\":\"Instruction\",\"value\":7}} "
  -- CR 732.1a.
  Spec.it s "DaytimeChanged" $
    CommonSpec.assertCodec s GameEvent.codec (GameEvent.DaytimeChanged Daytime.Night) " {\"type\":\"DaytimeChanged\",\"value\":\"Night\"} "
  Spec.it s "GameBegan" $
    CommonSpec.assertCodec s GameEvent.codec GameEvent.GameBegan " {\"type\":\"GameBegan\"} "
  -- CR 701.57b.
  Spec.it s "CountedAct" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.CountedAct (CountedAct.MkCountedAct PlayerAction.Discover (PlayerId.MkPlayerId 2) 5 Nothing Seq.empty))
      " {\"type\":\"CountedAct\",\"value\":{\"action\":\"Discover\",\"player\":2,\"value\":5}} "
  -- CR 706.2.
  Spec.it s "CountedAct for a roll" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.CountedAct (CountedAct.MkCountedAct PlayerAction.RollDice (PlayerId.MkPlayerId 2) 5 (Just 8) Seq.empty))
      " {\"type\":\"CountedAct\",\"value\":{\"action\":\"RollDice\",\"player\":2,\"value\":5,\"total\":8}} "
  Spec.it s "CountedAct for a conjure" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.CountedAct (CountedAct.MkCountedAct PlayerAction.Conjure (PlayerId.MkPlayerId 2) 1 Nothing (Seq.singleton (ObjectId.MkObjectId 7))))
      " {\"type\":\"CountedAct\",\"value\":{\"action\":\"Conjure\",\"player\":2,\"value\":1,\"cards\":[7]}} "
  -- CR 901.9.
  Spec.it s "PlanarDieRolled" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.PlanarDieRolled (PlanarDieRolled.MkPlanarDieRolled (PlayerId.MkPlayerId 2) (Just PlanarDieFace.Chaos) PlanarRollCause.SpecialAction Nothing))
      " {\"type\":\"PlanarDieRolled\",\"value\":{\"roller\":2,\"face\":\"Chaos\"}} "
  -- CR 717.2a. The object then the level BEFORE then the level AFTER, and the two
  -- levels deliberately differ by more than one: a level bar can only step N-1 to
  -- N, so a fixture crossing one threshold would round-trip a codec that dropped
  -- `before` entirely.
  Spec.it s "ClassLevelSet" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.ClassLevelSet (ClassLevelChange.MkClassLevelChange (ObjectId.MkObjectId 4) (ClassLevel.MkClassLevel 1) (ClassLevel.MkClassLevel 3)))
      " {\"type\":\"ClassLevelSet\",\"value\":{\"object\":4,\"before\":1,\"after\":3}} "
  Spec.it s "TrackerChanged" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.TrackerChanged (TrackerChange.MkTrackerChange (ObjectId.MkObjectId 4) (TrackerPlace.Worded (Text.pack "doom")) 1 5))
      " {\"type\":\"TrackerChanged\",\"value\":{\"object\":4,\"place\":{\"type\":\"Worded\",\"value\":\"doom\"},\"before\":1,\"after\":5}} "
  -- CR 702.170a. The id is the CR 400.7 incarnation in exile, not the one that
  -- was in the hand.
  Spec.it s "Plotted" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.Plotted (ObjectId.MkObjectId 5))
      " {\"type\":\"Plotted\",\"value\":5} "
  -- CR 701.26a: the permanent and who tapped it.
  Spec.it s "BecameTapped" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.BecameTapped (BecameTapped.MkBecameTapped (ObjectId.MkObjectId 8) (PlayerId.MkPlayerId 1) TapCause.OtherTap (Set.singleton CardType.Land)))
      " {\"type\":\"BecameTapped\",\"value\":{\"permanent\":8,\"tapper\":1,\"cause\":\"OtherTap\",\"cardTypes\":[\"Land\"]}} "
  -- CR 601.2h / 701.26a. The keyword is what separates it from the
  -- BecameTapped the same tap wrote.
  Spec.it s "TappedToPay" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.TappedToPay (TappedToPay.MkTappedToPay {TappedToPay.permanent = ObjectId.MkObjectId 8, TappedToPay.source = ObjectId.MkObjectId 9, TappedToPay.keyword = Just KeywordFamily.Teamwork, TappedToPay.snapshot = Nothing}))
      " {\"type\":\"TappedToPay\",\"value\":{\"permanent\":8,\"source\":9,\"keyword\":\"Teamwork\"}} "
  -- CR 701.26b. A bare ObjectId, the acting permanent PermanentActed carries, so
  -- the TAG is the whole difference from a phase-in of the same object.
  Spec.it s "BecameUntapped" $ do
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.BecameUntapped (BecameUntapped.MkBecameUntapped (ObjectId.MkObjectId 8) (PlayerId.MkPlayerId 1)))
      " {\"type\":\"BecameUntapped\",\"value\":{\"permanent\":8,\"untapper\":1}} "
    Spec.assertBool
      s
      (Codec.encode GameEvent.codec (GameEvent.BecameUntapped (BecameUntapped.MkBecameUntapped (ObjectId.MkObjectId 8) (PlayerId.MkPlayerId 1))) /= Codec.encode GameEvent.codec (GameEvent.PermanentActed (PermanentActed.MkPermanentActed PermanentAction.PhaseIn (ObjectId.MkObjectId 8) Nothing Nothing [] Nothing)))
      "an untap and a phase-in of the same object encode differently"
  -- CR 106.12a. BecameTapped's permanent plus the mana that activation produced,
  -- which is what that rule's "of a specified type" narrowing reads -- and the
  -- two events one mana activation writes about the same permanent stay
  -- distinguishable.
  Spec.it s "TappedForMana" $ do
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.TappedForMana (TappedForMana.MkTappedForMana {TappedForMana.permanent = ObjectId.MkObjectId 9, TappedForMana.mana = Set.singleton (ManaType.Colored Color.Green), TappedForMana.player = PlayerId.MkPlayerId 1, TappedForMana.snapshot = TappedForManaSpec.testSnapshot}))
      (" {\"type\":\"TappedForMana\",\"value\":{\"mana\":[{\"type\":\"Colored\",\"value\":\"Green\"}],\"permanent\":9,\"player\":1,\"snapshot\":" <> TappedForManaSpec.testSnapshotJson <> "}} ")
    Spec.assertBool
      s
      (Codec.encode GameEvent.codec (GameEvent.TappedForMana (TappedForMana.MkTappedForMana {TappedForMana.permanent = ObjectId.MkObjectId 9, TappedForMana.mana = Set.singleton (ManaType.Colored Color.Green), TappedForMana.player = PlayerId.MkPlayerId 1, TappedForMana.snapshot = TappedForManaSpec.testSnapshot})) /= Codec.encode GameEvent.codec (GameEvent.BecameTapped (BecameTapped.MkBecameTapped (ObjectId.MkObjectId 9) (PlayerId.MkPlayerId 1) TapCause.OtherTap (Set.singleton CardType.Land))))
      "a tap for mana and a plain tap of the same object encode differently"
  -- CR 605.1b's other event about one activation, keyed by the recipient as
  -- well as the source.
  Spec.it s "ManaAdded" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.ManaAdded (ManaAdded.MkManaAdded {ManaAdded.player = PlayerId.MkPlayerId 1, ManaAdded.source = ObjectId.MkObjectId 9, ManaAdded.mana = Set.singleton (ManaType.Colored Color.Green), ManaAdded.cause = ManaAddedCause.ManaAbility}))
      " {\"type\":\"ManaAdded\",\"value\":{\"player\":1,\"source\":9,\"mana\":[{\"type\":\"Colored\",\"value\":\"Green\"}],\"cause\":\"ManaAbility\"}} "
  -- CR 605.3b's moment, distinguished from the tap event about the same
  -- permanent: the amount is what this one carries and that one does not.
  Spec.it s "ManaAbilityResolved" $ do
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.ManaAbilityResolved (ManaAbilityResolved.MkManaAbilityResolved {ManaAbilityResolved.permanent = ObjectId.MkObjectId 9, ManaAbilityResolved.amount = 2}))
      " {\"type\":\"ManaAbilityResolved\",\"value\":{\"amount\":2,\"permanent\":9}} "
    Spec.assertBool
      s
      (Codec.encode GameEvent.codec (GameEvent.ManaAbilityResolved (ManaAbilityResolved.MkManaAbilityResolved {ManaAbilityResolved.permanent = ObjectId.MkObjectId 9, ManaAbilityResolved.amount = 1})) /= Codec.encode GameEvent.codec (GameEvent.TappedForMana (TappedForMana.MkTappedForMana {TappedForMana.permanent = ObjectId.MkObjectId 9, TappedForMana.mana = Set.singleton (ManaType.Colored Color.Green), TappedForMana.player = PlayerId.MkPlayerId 1, TappedForMana.snapshot = TappedForManaSpec.testSnapshot})))
      "a mana ability resolving and a tap for mana by the same object encode differently"
  -- CR 701.3a's two ends, and the ORDER is what the distinct ids prove: the
  -- attachment first, then what it went onto. A swap would credit the host with
  -- becoming attached to the Aura.
  Spec.it s "BecameAttached" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.BecameAttached (BecameAttached.MkBecameAttached (ObjectId.MkObjectId 12) (Recipient.ToCreature (ObjectId.MkObjectId 13))))
      " {\"type\":\"BecameAttached\",\"value\":{\"attachment\":12,\"host\":{\"type\":\"ToCreature\",\"value\":13}}} "
  -- CR 702.5a's other destination: an enchant ability may name a player, which is
  -- why `host` is a Recipient at all. The object case above cannot stand in for
  -- it, the tag being the whole difference.
  Spec.it s "BecameAttached to a player" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.BecameAttached (BecameAttached.MkBecameAttached (ObjectId.MkObjectId 14) (Recipient.ToPlayer (PlayerId.MkPlayerId 3))))
      " {\"type\":\"BecameAttached\",\"value\":{\"attachment\":14,\"host\":{\"type\":\"ToPlayer\",\"value\":3}}} "
  -- CR 701.3d's mirror of the two above. Encoded under its own tag: the payload
  -- is BecameAttached's shape field for field, so only the tag keeps a coming-off
  -- from round-tripping as a coming-on.
  Spec.it s "BecameUnattached" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.BecameUnattached (BecameUnattached.MkBecameUnattached (ObjectId.MkObjectId 15) (Recipient.ToCreature (ObjectId.MkObjectId 16))))
      " {\"type\":\"BecameUnattached\",\"value\":{\"attachment\":15,\"host\":{\"type\":\"ToCreature\",\"value\":16}}} "
  -- CR 705.2's two outcomes over the same seat. BOTH legs, because the outcome
  -- is the only thing that separates them: a codec that dropped `won` would
  -- round-trip the won flip and silently turn the lost one into it. The third
  -- outcome -- rule 705.2's first sentence, which settles none -- is
  -- Parun.Codec.CoinFlippedSpec's, where the key's absence is the assertion.
  Spec.it s "CoinFlipped, a won flip" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.CoinFlipped CoinFlipped.MkCoinFlipped {CoinFlipped.flipper = PlayerId.MkPlayerId 5, CoinFlipped.won = Just True})
      " {\"type\":\"CoinFlipped\",\"value\":{\"flipper\":5,\"won\":true}} "
  Spec.it s "CoinFlipped, a lost flip" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.CoinFlipped CoinFlipped.MkCoinFlipped {CoinFlipped.flipper = PlayerId.MkPlayerId 5, CoinFlipped.won = Just False})
      " {\"type\":\"CoinFlipped\",\"value\":{\"flipper\":5,\"won\":false}} "
  Spec.it s "StickerPut" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      (GameEvent.StickerPut (StickerPut.MkStickerPut (PlayerId.MkPlayerId 9) (Just (ObjectId.MkObjectId 3)) StickerKind.Art))
      " {\"type\":\"StickerPut\",\"value\":{\"placer\":9,\"object\":3,\"kind\":\"Art\"}} "
  -- CR 608.2n. The source object and the ability, in that order, which is the
  -- pair CR 707.10b counts by: a swap would file the resolution under the
  -- ability's own id.
  Spec.it s "ActivatedAbilityResolved" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      ( GameEvent.ActivatedAbilityResolved
          ActivatedAbilitySource.MkActivatedAbilitySource
            { ActivatedAbilitySource.source = ObjectId.MkObjectId 6,
              ActivatedAbilitySource.ability = ActivatedAbilitySourceSpec.ability,
              ActivatedAbilitySource.delayed = Map.empty,
              ActivatedAbilitySource.acquisition = Acquisition.Own
            }
      )
      " {\"type\":\"ActivatedAbilityResolved\",\"value\":{\"source\":6,\"ability\":{\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":1}]},\"modal\":{\"modes\":[{}]}}}} "
  -- CR 608.2n, the triggered twin: the record Source's OfTrigger arm carries,
  -- createdAt included when present.
  Spec.it s "TriggeredAbilityResolved" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      ( GameEvent.TriggeredAbilityResolved
          TriggeredAbilitySource.MkTriggeredAbilitySource
            { TriggeredAbilitySource.source = ObjectId.MkObjectId 7,
              TriggeredAbilitySource.ability = TriggeredAbilitySourceSpec.ability,
              TriggeredAbilitySource.createdAt = Just (Timestamp.MkTimestamp 4),
              TriggeredAbilitySource.delayed = Map.empty,
              TriggeredAbilitySource.acquisition = Acquisition.Own,
              TriggeredAbilitySource.printed = Nothing,
              TriggeredAbilitySource.audience = Nothing,
              TriggeredAbilitySource.asEnters = Nothing
            }
      )
      " {\"type\":\"TriggeredAbilityResolved\",\"value\":{\"source\":7,\"ability\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}},\"createdAt\":4}} "
  -- CR 608.2n's end of the resolution: AbilityTriggered's record.
  Spec.it s "TriggeredAbilityFinished" $
    CommonSpec.assertCodec
      s
      GameEvent.codec
      ( GameEvent.TriggeredAbilityFinished
          AbilityTriggered.MkAbilityTriggered
            { AbilityTriggered.source = TriggerSource.OfObject (ObjectId.MkObjectId 7),
              AbilityTriggered.controller = PlayerId.MkPlayerId 1,
              AbilityTriggered.ability = TriggeredAbilitySourceSpec.ability,
              AbilityTriggered.stackObject = Nothing,
              AbilityTriggered.causers = Map.empty,
              AbilityTriggered.printed = Nothing,
              AbilityTriggered.acquisition = Acquisition.Own,
              AbilityTriggered.audience = Nothing,
              AbilityTriggered.firedIn = Nothing
            }
      )
      " {\"type\":\"TriggeredAbilityFinished\",\"value\":{\"source\":{\"type\":\"OfObject\",\"value\":7},\"controller\":1,\"ability\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}}}} "
