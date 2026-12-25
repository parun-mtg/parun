{-# LANGUAGE Safe #-}

module Parun.Codec.MovedSpec where

import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Moved as Moved
import qualified Parun.Codec.ProjectedCharacteristicsSpec as ProjectedCharacteristicsSpec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityFacts as AbilityFacts
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityWasActivated as AbilityWasActivated
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.LoyaltyKind as LoyaltyKind
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProhibitedCost as ProhibitedCost
import qualified Parun.Types.Removal as Removal
import qualified Parun.Types.Sight as Sight
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Moved" $ do
  -- CR 400.7's move, with a NEW id on arrival -- the shape that makes the two
  -- ObjectId keys inside the ZoneChange distinguishable.
  Spec.it s "MkMoved, both keys" $
    CommonSpec.assertCodec
      s
      Moved.codec
      ( Moved.MkMoved
          { Moved.change = ZoneChange.MkZoneChange (ObjectId.MkObjectId 1) (ObjectId.MkObjectId 2) Zone.Battlefield Zone.Graveyard,
            Moved.characteristics = ProjectedCharacteristicsSpec.testCharacteristics,
            Moved.otherArrivals = Seq.empty,
            Moved.otherDepartures = Seq.empty,
            Moved.duringResolution = False,
            Moved.sightLeaving = Sight.Unseen,
            Moved.seenArriving = False,
            Moved.causedBy = Nothing,
            Moved.removal = Nothing,
            Moved.arrived = Nothing,
            Moved.whileActivating = [],
            Moved.putBy = Nothing,
            Moved.enteredTransformed = False,
            Moved.fromNothing = False
          }
      )
      ( "{\"change\":{\"departed\":1,\"object\":2,\"from\":\"Battlefield\",\"to\":\"Graveyard\"},\"characteristics\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"otherArrivals\":[]}"
      )
  -- CR 713.8's departure: one permanent left and TWO cards arrived, so the
  -- second one rides in `otherArrivals` while `change` names the first.
  Spec.it s "MkMoved, a melded permanent's second arriving card" $
    CommonSpec.assertCodec
      s
      Moved.codec
      ( Moved.MkMoved
          { Moved.change = ZoneChange.MkZoneChange (ObjectId.MkObjectId 1) (ObjectId.MkObjectId 2) Zone.Battlefield Zone.Graveyard,
            Moved.characteristics = ProjectedCharacteristicsSpec.testCharacteristics,
            Moved.otherArrivals = Seq.fromList [ObjectId.MkObjectId 3],
            Moved.otherDepartures = Seq.empty,
            Moved.duringResolution = False,
            Moved.sightLeaving = Sight.Unseen,
            Moved.seenArriving = False,
            Moved.causedBy = Nothing,
            Moved.removal = Nothing,
            Moved.arrived = Nothing,
            Moved.whileActivating = [],
            Moved.putBy = Nothing,
            Moved.enteredTransformed = False,
            Moved.fromNothing = False
          }
      )
      ( "{\"change\":{\"departed\":1,\"object\":2,\"from\":\"Battlefield\",\"to\":\"Graveyard\"},\"characteristics\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"otherArrivals\":[3]}"
      )
  -- CR 701.42a's entry: two cards left exile and ONE permanent arrived, so the
  -- second departure rides in `otherDepartures` while `change` names the first.
  Spec.it s "MkMoved, a meld's second departing card" $
    CommonSpec.assertCodec
      s
      Moved.codec
      ( Moved.MkMoved
          { Moved.change = ZoneChange.MkZoneChange (ObjectId.MkObjectId 1) (ObjectId.MkObjectId 2) Zone.Exile Zone.Battlefield,
            Moved.characteristics = ProjectedCharacteristicsSpec.testCharacteristics,
            Moved.otherArrivals = Seq.empty,
            Moved.otherDepartures = Seq.fromList [ObjectId.MkObjectId 3],
            Moved.duringResolution = False,
            Moved.sightLeaving = Sight.Unseen,
            Moved.seenArriving = False,
            Moved.causedBy = Nothing,
            Moved.removal = Nothing,
            Moved.arrived = Nothing,
            Moved.whileActivating = [],
            Moved.putBy = Nothing,
            Moved.enteredTransformed = False,
            Moved.fromNothing = False
          }
      )
      ( "{\"change\":{\"departed\":1,\"object\":2,\"from\":\"Exile\",\"to\":\"Battlefield\"},\"characteristics\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"otherArrivals\":[],\"otherDepartures\":[3]}"
      )
  -- CR 608.2n's own move: the one Moved event that carries the flag, which is
  -- also the one shape the defaulted key appears in.
  Spec.it s "MkMoved, CR 608.2n's move during a spell's own resolution" $
    CommonSpec.assertCodec
      s
      Moved.codec
      ( Moved.MkMoved
          { Moved.change = ZoneChange.MkZoneChange (ObjectId.MkObjectId 1) (ObjectId.MkObjectId 2) Zone.Stack Zone.Graveyard,
            Moved.characteristics = ProjectedCharacteristicsSpec.testCharacteristics,
            Moved.otherArrivals = Seq.empty,
            Moved.otherDepartures = Seq.empty,
            Moved.duringResolution = True,
            Moved.sightLeaving = Sight.Unseen,
            Moved.seenArriving = False,
            Moved.causedBy = Nothing,
            Moved.removal = Nothing,
            Moved.arrived = Nothing,
            Moved.whileActivating = [],
            Moved.putBy = Nothing,
            Moved.enteredTransformed = False,
            Moved.fromNothing = False
          }
      )
      ( "{\"change\":{\"departed\":1,\"object\":2,\"from\":\"Stack\",\"to\":\"Graveyard\"},\"characteristics\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"otherArrivals\":[],\"duringResolution\":true}"
      )
  -- CR 603.10a's revealed card leaving a hand: the one shape the flag's
  -- defaulted key appears in.
  Spec.it s "MkMoved, CR 603.10a's revealed card leaving a hidden zone" $
    CommonSpec.assertCodec
      s
      Moved.codec
      ( Moved.MkMoved
          { Moved.change = ZoneChange.MkZoneChange (ObjectId.MkObjectId 1) (ObjectId.MkObjectId 2) Zone.Hand Zone.Library,
            Moved.characteristics = ProjectedCharacteristicsSpec.testCharacteristics,
            Moved.otherArrivals = Seq.empty,
            Moved.otherDepartures = Seq.empty,
            Moved.duringResolution = False,
            Moved.sightLeaving = Sight.Revealed,
            Moved.seenArriving = False,
            Moved.causedBy = Nothing,
            Moved.removal = Nothing,
            Moved.arrived = Nothing,
            Moved.whileActivating = [],
            Moved.putBy = Nothing,
            Moved.enteredTransformed = False,
            Moved.fromNothing = False
          }
      )
      ( "{\"change\":{\"departed\":1,\"object\":2,\"from\":\"Hand\",\"to\":\"Library\"},\"characteristics\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"otherArrivals\":[],\"sightLeaving\":\"Revealed\"}"
      )
  -- CR 400.2's card seen arriving: a land put onto the battlefield from a
  -- library, the one shape the flag's defaulted key appears in.
  Spec.it s "MkMoved, CR 400.2's card seen arriving in a public zone" $
    CommonSpec.assertCodec
      s
      Moved.codec
      ( Moved.MkMoved
          { Moved.change = ZoneChange.MkZoneChange (ObjectId.MkObjectId 1) (ObjectId.MkObjectId 2) Zone.Library Zone.Battlefield,
            Moved.characteristics = ProjectedCharacteristicsSpec.testCharacteristics,
            Moved.otherArrivals = Seq.empty,
            Moved.otherDepartures = Seq.empty,
            Moved.duringResolution = False,
            Moved.sightLeaving = Sight.Unseen,
            Moved.seenArriving = True,
            Moved.causedBy = Nothing,
            Moved.removal = Nothing,
            Moved.arrived = Nothing,
            Moved.whileActivating = [],
            Moved.putBy = Nothing,
            Moved.enteredTransformed = False,
            Moved.fromNothing = False
          }
      )
      ( "{\"change\":{\"departed\":1,\"object\":2,\"from\":\"Library\",\"to\":\"Battlefield\"},\"characteristics\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"otherArrivals\":[],\"seenArriving\":true}"
      )
  -- CR 609.1's cause: a land an opponent's effect destroyed, the one shape the
  -- defaulted key appears in.
  Spec.it s "MkMoved, CR 609.1's move an effect made" $
    CommonSpec.assertCodec
      s
      Moved.codec
      ( Moved.MkMoved
          { Moved.change = ZoneChange.MkZoneChange (ObjectId.MkObjectId 1) (ObjectId.MkObjectId 2) Zone.Battlefield Zone.Graveyard,
            Moved.characteristics = ProjectedCharacteristicsSpec.testCharacteristics,
            Moved.otherArrivals = Seq.empty,
            Moved.otherDepartures = Seq.empty,
            Moved.duringResolution = False,
            Moved.sightLeaving = Sight.Unseen,
            Moved.seenArriving = False,
            Moved.causedBy = Just (Cause.MkCause (PlayerId.MkPlayerId 1) (ObjectId.MkObjectId 7) (Just KeywordFamily.Champion) Nothing),
            Moved.removal = Nothing,
            Moved.arrived = Nothing,
            Moved.whileActivating = [],
            Moved.putBy = Nothing,
            Moved.enteredTransformed = False,
            Moved.fromNothing = False
          }
      )
      ( "{\"change\":{\"departed\":1,\"object\":2,\"from\":\"Battlefield\",\"to\":\"Graveyard\"},\"characteristics\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"otherArrivals\":[],\"causedBy\":{\"controller\":1,\"source\":7,\"keyword\":\"Champion\"}}"
      )
  -- CR 608.2i's arrival as it stood once the move finished, under a
  -- controller and owner who differ.
  Spec.it s "MkMoved, CR 608.2i's arrival as it entered" $
    CommonSpec.assertCodec
      s
      Moved.codec
      ( Moved.MkMoved
          { Moved.change = ZoneChange.MkZoneChange (ObjectId.MkObjectId 1) (ObjectId.MkObjectId 2) Zone.Hand Zone.Battlefield,
            Moved.characteristics = ProjectedCharacteristicsSpec.testCharacteristics,
            Moved.otherArrivals = Seq.empty,
            Moved.otherDepartures = Seq.empty,
            Moved.duringResolution = False,
            Moved.sightLeaving = Sight.Unseen,
            Moved.seenArriving = False,
            Moved.causedBy = Nothing,
            Moved.removal = Nothing,
            Moved.arrived =
              Just
                ObjectSnapshot.MkObjectSnapshot
                  { ObjectSnapshot.object = ObjectId.MkObjectId 2,
                    ObjectSnapshot.characteristics = ProjectedCharacteristicsSpec.testCharacteristics,
                    ObjectSnapshot.controller = Just (PlayerId.MkPlayerId 1),
                    ObjectSnapshot.owner = PlayerId.MkPlayerId 0,
                    ObjectSnapshot.zone = Zone.Battlefield,
                    ObjectSnapshot.home = Zone.Battlefield,
                    ObjectSnapshot.lapsedGrants = Set.empty
                  },
            Moved.whileActivating = [],
            Moved.putBy = Nothing,
            Moved.enteredTransformed = False,
            Moved.fromNothing = False
          }
      )
      ( "{\"change\":{\"departed\":1,\"object\":2,\"from\":\"Hand\",\"to\":\"Battlefield\"},\"characteristics\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"otherArrivals\":[],\"arrived\":{\"object\":2,\"characteristics\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"controller\":1,\"owner\":0,\"zone\":\"Battlefield\"}}"
      )
  -- CR 701.8a's destruction, a shape the defaulted key appears in.
  Spec.it s "MkMoved, CR 701.8a's destruction" $
    CommonSpec.assertCodec
      s
      Moved.codec
      ((Moved.moved (ZoneChange.MkZoneChange (ObjectId.MkObjectId 1) (ObjectId.MkObjectId 2) Zone.Battlefield Zone.Graveyard) ProjectedCharacteristicsSpec.testCharacteristics) {Moved.removal = Just Removal.Destruction})
      ( "{\"change\":{\"departed\":1,\"object\":2,\"from\":\"Battlefield\",\"to\":\"Graveyard\"},\"characteristics\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"otherArrivals\":[],\"removal\":\"Destruction\"}"
      )
  -- CR 110.2a's player putting it onto the battlefield, the defaulted key's one
  -- shape: Arboria's look-back reads it.
  Spec.it s "MkMoved, CR 110.2a's player who put it onto the battlefield" $
    CommonSpec.assertCodec
      s
      Moved.codec
      ((Moved.moved (ZoneChange.MkZoneChange (ObjectId.MkObjectId 1) (ObjectId.MkObjectId 2) Zone.Hand Zone.Battlefield) ProjectedCharacteristicsSpec.testCharacteristics) {Moved.putBy = Just (PlayerId.MkPlayerId 1)})
      ( "{\"change\":{\"departed\":1,\"object\":2,\"from\":\"Hand\",\"to\":\"Battlefield\"},\"characteristics\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"otherArrivals\":[],\"putBy\":1}"
      )
  -- CR 712.11a's transformed entry, the defaulted key's one shape.
  Spec.it s "MkMoved, CR 712.11a's transformed entry" $
    CommonSpec.assertCodec
      s
      Moved.codec
      ((Moved.moved (ZoneChange.MkZoneChange (ObjectId.MkObjectId 1) (ObjectId.MkObjectId 2) Zone.Exile Zone.Battlefield) ProjectedCharacteristicsSpec.testCharacteristics) {Moved.enteredTransformed = True})
      ( "{\"change\":{\"departed\":1,\"object\":2,\"from\":\"Exile\",\"to\":\"Battlefield\"},\"characteristics\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"otherArrivals\":[],\"enteredTransformed\":true}"
      )
  -- A card conjured into exile, the defaulted key's one shape.
  Spec.it s "MkMoved, a card created in the zone" $
    CommonSpec.assertCodec
      s
      Moved.codec
      ((Moved.moved (ZoneChange.MkZoneChange (ObjectId.MkObjectId 1) (ObjectId.MkObjectId 1) Zone.Exile Zone.Exile) ProjectedCharacteristicsSpec.testCharacteristics) {Moved.fromNothing = True})
      ( "{\"change\":{\"departed\":1,\"object\":1,\"from\":\"Exile\",\"to\":\"Exile\"},\"characteristics\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"otherArrivals\":[],\"fromNothing\":true}"
      )
  -- CR 602.2's activation under way, the one shape the defaulted key appears
  -- in: Market Gnome exiled to pay a craft cost.
  Spec.it s "MkMoved, CR 602.2's move made while activating" $
    CommonSpec.assertCodec
      s
      Moved.codec
      ( (Moved.moved (ZoneChange.MkZoneChange (ObjectId.MkObjectId 1) (ObjectId.MkObjectId 2) Zone.Battlefield Zone.Exile) ProjectedCharacteristicsSpec.testCharacteristics)
          { Moved.whileActivating =
              [ AbilityWasActivated.MkAbilityWasActivated
                  { AbilityWasActivated.player = PlayerId.MkPlayerId 1,
                    AbilityWasActivated.ability = Just (ObjectId.MkObjectId 7),
                    AbilityWasActivated.source = ObjectId.MkObjectId 3,
                    AbilityWasActivated.facts = AbilityFacts.MkAbilityFacts Nothing Nothing AbilityKind.NonManaAbility LoyaltyKind.NonLoyaltyAbility (Set.singleton ProhibitedCost.EveryCost),
                    AbilityWasActivated.activationCost = Nothing,
                    AbilityWasActivated.lifePaid = 0,
                    AbilityWasActivated.sacrificed = Set.empty
                  }
              ]
          }
      )
      ( "{\"change\":{\"departed\":1,\"object\":2,\"from\":\"Battlefield\",\"to\":\"Exile\"},\"characteristics\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"otherArrivals\":[],\"whileActivating\":[{\"player\":1,\"ability\":7,\"source\":3,\"kind\":\"NonManaAbility\",\"loyalty\":\"NonLoyaltyAbility\",\"costs\":[\"EveryCost\"]}]}"
      )
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Moved.codec
