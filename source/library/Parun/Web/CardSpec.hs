{-# LANGUAGE Safe #-}

module Parun.Web.CardSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ObjectViewSpec as ObjectViewSpec
import qualified Parun.Codec.PlayerViewSpec as PlayerViewSpec
import qualified Parun.Codec.ProjectedCharacteristicsSpec as ProjectedCharacteristicsSpec
import qualified Parun.Codec.TriggeredAbilitySourceSpec as TriggeredAbilitySourceSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityView as AbilityView
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.ObjectView as ObjectView
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.StackedAbility as StackedAbility
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange
import qualified Parun.Web.Attribute as Attribute
import qualified Parun.Web.Card as Web.Card
import qualified Parun.Web.Html as Html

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
      Spec.assertEqWith s "spell" (Web.Card.movedFrom seen spell) [cast]
      Spec.assertEqWith s "permanent" (Web.Card.movedFrom seen permanent) [spell]
      Spec.assertEqWith s "first" (Web.Card.movedFrom seen cast) []

    Spec.it s "reads last turn's log too" $ do
      let seen = view {PlayerView.witnessed = [], PlayerView.witnessedLastTurn = [move cast spell Zone.Hand Zone.Stack]}
      Spec.assertEq s (Web.Card.movedFrom seen spell) [cast]

    Spec.it s "names nothing for a move the seat did not witness" $ do
      Spec.assertEq s (Web.Card.movedFrom view {PlayerView.witnessed = [], PlayerView.witnessedLastTurn = []} spell) []

    Spec.it s "CR 701.42a names every card a meld put onto the battlefield as one permanent" $ do
      let melding = LoggedEvent.MkLoggedEvent EventGroup.first (GameEvent.Moved (Moved.moved (ZoneChange.MkZoneChange cast permanent Zone.Battlefield Zone.Battlefield) ProjectedCharacteristicsSpec.testCharacteristics) {Moved.otherDepartures = Seq.fromList [spell]})
      Spec.assertEq s (Web.Card.movedFrom view {PlayerView.witnessed = [melding], PlayerView.witnessedLastTurn = []} permanent) [cast, spell]

    Spec.it s "CR 713.8 names the melded permanent behind each card it splits into" $ do
      let split = LoggedEvent.MkLoggedEvent EventGroup.first (GameEvent.Moved (Moved.moved (ZoneChange.MkZoneChange permanent cast Zone.Battlefield Zone.Graveyard) ProjectedCharacteristicsSpec.testCharacteristics) {Moved.otherArrivals = Seq.fromList [spell]})
          seen = view {PlayerView.witnessed = [split], PlayerView.witnessedLastTurn = []}
      Spec.assertEqWith s "first" (Web.Card.movedFrom seen cast) [permanent]
      Spec.assertEqWith s "other" (Web.Card.movedFrom seen spell) [permanent]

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

    Spec.it s "names what reached the seat's zone as what it was and what it became" $ do
      Spec.assertEq s (fst (Web.Card.zoneTraffic seen you Zone.Graveyard)) [(permanent, died)]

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

    Spec.it s "CR 406.3 names a card back and what a witnessed move left behind as it" $ do
      let back = (named permanent) {ObjectView.characteristics = Nothing, ObjectView.face = Nothing}
          exiled = quiet {PlayerView.witnessed = [move spell permanent Zone.Battlefield Zone.Exile]}
          rendered = Html.toText (Web.Card.tile (Naming.MkNaming Map.empty) exiled (Web.Card.MkCue [] () Nothing []) back)
      Spec.assertBool s (Text.isInfixOf (Text.pack "class=\"card back") rendered) "the tile is a back"
      Spec.assertBool s (Text.isInfixOf (Text.pack "data-object=\"5\"") rendered) "it names its object"
      Spec.assertBool s (Text.isInfixOf (Text.pack "data-from=\"4\"") rendered) "it names what it was"

  Spec.describe s "artName" $ do
    let quiet = view {PlayerView.witnessed = [], PlayerView.witnessedLastTurn = []}
        card = ObjectViewSpec.hidden {ObjectView.object = permanent, ObjectView.characteristics = Just ProjectedCharacteristicsSpec.testCharacteristics}
        faceDown = card {ObjectView.characteristics = Just ProjectedCharacteristicsSpec.testCharacteristics {ProjectedCharacteristics.names = Set.empty}}
        ability source = ObjectViewSpec.hidden {ObjectView.object = spell, ObjectView.ability = Just (AbilityView.MkAbilityView source (StackedAbility.Triggered TriggeredAbilitySourceSpec.ability))}
        drawn o = Text.isInfixOf (Text.pack "<svg class=\"art\"") (Html.toText (Web.Card.tile (Naming.MkNaming Map.empty) quiet (Web.Card.MkCue [] () Nothing []) o))
    Spec.it s "draws a card by its name" $ do
      Spec.assertEqWith s "name" (Web.Card.artName quiet card) (Just (Text.pack "Test Creature"))
      Spec.assertBool s (drawn card) "the tile draws it"

    Spec.it s "CR 708.2a draws nothing for a card the seat cannot name" $ do
      Spec.assertEqWith s "hidden" (Web.Card.artName quiet ObjectViewSpec.hidden) Nothing
      Spec.assertEqWith s "face down" (Web.Card.artName quiet faceDown) Nothing
      Spec.assertBool s (not (drawn faceDown)) "the tile draws nothing"

    Spec.it s "draws an ability by its source's name" $ do
      Spec.assertEqWith s "on the battlefield" (Web.Card.artName quiet {PlayerView.battlefield = [card]} (ability (Just permanent))) (Just (Text.pack "Test Creature"))
      Spec.assertEqWith s "unknown" (Web.Card.artName quiet (ability (Just permanent))) Nothing
      Spec.assertEqWith s "inherent" (Web.Card.artName quiet (ability Nothing)) Nothing
