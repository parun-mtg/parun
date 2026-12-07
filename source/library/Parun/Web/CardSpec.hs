{-# LANGUAGE Safe #-}

module Parun.Web.CardSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ObjectViewSpec as ObjectViewSpec
import qualified Parun.Codec.PlayerViewSpec as PlayerViewSpec
import qualified Parun.Codec.ProjectedCharacteristicsSpec as ProjectedCharacteristicsSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.ObjectView as ObjectView
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange
import qualified Parun.Web.Attribute as Attribute
import qualified Parun.Web.Card as Web.Card

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Web.Card" $ do
  let cast = ObjectId.MkObjectId 3
      spell = ObjectId.MkObjectId 4
      permanent = ObjectId.MkObjectId 5
      move departed object from to = LoggedEvent.MkLoggedEvent EventGroup.first (GameEvent.Moved (Moved.moved (ZoneChange.MkZoneChange departed object from to) ProjectedCharacteristicsSpec.testCharacteristics))
      view = PlayerViewSpec.testView
      you = PlayerId.MkPlayerId 0
      them = PlayerId.MkPlayerId 1
      -- A move whose arrival the given seat owns.
      owned owner departed object from to =
        let snapshot = ObjectSnapshot.MkObjectSnapshot object ProjectedCharacteristicsSpec.testCharacteristics Nothing owner to to Set.empty
         in LoggedEvent.MkLoggedEvent EventGroup.first (GameEvent.Moved (Moved.moved (ZoneChange.MkZoneChange departed object from to) ProjectedCharacteristicsSpec.testCharacteristics) {Moved.arrived = Just snapshot})

  Spec.describe s "movedFrom" $ do
    Spec.it s "names the object a witnessed move left behind" $ do
      let seen = view {PlayerView.witnessed = [move cast spell Zone.Hand Zone.Stack, move spell permanent Zone.Stack Zone.Battlefield]}
      Spec.assertEqWith s "spell" (Web.Card.movedFrom seen spell) (Just cast)
      Spec.assertEqWith s "permanent" (Web.Card.movedFrom seen permanent) (Just spell)
      Spec.assertEqWith s "first" (Web.Card.movedFrom seen cast) Nothing

    Spec.it s "reads last turn's log too" $ do
      let seen = view {PlayerView.witnessed = [], PlayerView.witnessedLastTurn = [move cast spell Zone.Hand Zone.Stack]}
      Spec.assertEq s (Web.Card.movedFrom seen spell) (Just cast)

    Spec.it s "names nothing for a move the seat did not witness" $ do
      Spec.assertEq s (Web.Card.movedFrom view {PlayerView.witnessed = [], PlayerView.witnessedLastTurn = []} spell) Nothing

  Spec.describe s "zoneTraffic" $ do
    let drawn = ObjectId.MkObjectId 6
        died = ObjectId.MkObjectId 7
        seen =
          view
            { PlayerView.witnessed = [owned you cast drawn Zone.Library Zone.Hand, owned you permanent died Zone.Battlefield Zone.Graveyard, owned them spell permanent Zone.Library Zone.Hand],
              PlayerView.witnessedLastTurn = []
            }
    Spec.it s "names what left the seat's zone as what it became" $ do
      Spec.assertEq s (snd (Web.Card.zoneTraffic seen you Zone.Library)) [drawn]

    Spec.it s "names what reached the seat's zone as what it was" $ do
      Spec.assertEq s (fst (Web.Card.zoneTraffic seen you Zone.Graveyard)) [permanent]

    Spec.it s "keeps to the seat that owns the card" $ do
      Spec.assertEqWith s "theirs" (Web.Card.zoneTraffic seen them Zone.Library) ([], [permanent])
      Spec.assertEqWith s "nothing else" (Web.Card.zoneTraffic seen you Zone.Exile) ([], [])

  Spec.describe s "objectData" $ do
    let attr name value = Attribute.MkProperty (Text.pack name) (Text.pack value) :: Attribute.Attribute ()
        named oid = ObjectViewSpec.hidden {ObjectView.object = oid}
        attacker = ObjectId.MkObjectId 8
        blocker = ObjectId.MkObjectId 9
        walker = ObjectId.MkObjectId 10
        quiet = view {PlayerView.witnessed = [], PlayerView.witnessedLastTurn = []}
    Spec.it s "names what a stack item targets, players by seat" $ do
      let item = (named spell) {ObjectView.targets = [Recipient.ToCreature permanent, Recipient.ToPlayer them]}
      Spec.assertEq s (Web.Card.objectData quiet item) [attr "data-object" "4", attr "data-targets" "5 p1"]

    Spec.it s "names what an attacker attacks and what a blocker blocks" $ do
      let combat = quiet {PlayerView.attackers = Map.fromList [(attacker, AttackTarget.OfPlayer them), (walker, AttackTarget.OfPlaneswalker permanent)], PlayerView.blockers = Map.singleton attacker (Set.singleton blocker)}
      Spec.assertEqWith s "attacker" (Web.Card.objectData combat (named attacker)) [attr "data-object" "8", attr "data-attacks" "p1"]
      Spec.assertEqWith s "planeswalker" (Web.Card.objectData combat (named walker)) [attr "data-object" "10", attr "data-attacks" "5"]
      Spec.assertEqWith s "blocker" (Web.Card.objectData combat (named blocker)) [attr "data-object" "9", attr "data-blocks" "8"]
