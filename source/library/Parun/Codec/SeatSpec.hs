{-# LANGUAGE Safe #-}

module Parun.Codec.SeatSpec where

import qualified Data.Either as Either
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Seat as Seat
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName.Type
import qualified Parun.Types.Color as Color.Type
import qualified Parun.Types.EventTeam as EventTeam.Type
import qualified Parun.Types.GraveyardOrder as GraveyardOrder.Type
import qualified Parun.Types.Label as Label.Type
import qualified Parun.Types.ManaType as ManaType.Type
import qualified Parun.Types.Placement as Placement.Type
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind.Type
import qualified Parun.Types.Readiness as Readiness.Type
import qualified Parun.Types.Seat as Seat.Type
import qualified Parun.Types.SideDeck as SideDeck.Type
import qualified Parun.Types.TapState as TapState.Type
import qualified Parun.Types.TeamId as TeamId.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Seat" $ do
  Spec.it s "life defaults to twenty, and counters and zones to empty" $
    CommonSpec.assertCodec s Seat.codec (empty "bob") " {\"name\":\"bob\"} "
  Spec.it s "every field" $
    CommonSpec.assertCodec
      s
      Seat.codec
      (empty "alice")
        { Seat.Type.life = 7,
          Seat.Type.counters = Map.fromList [(PlayerCounterKind.Type.Energy, 3)],
          Seat.Type.team = Just (TeamId.Type.MkTeamId 1),
          Seat.Type.range = Just 2,
          Seat.Type.emperor = True,
          Seat.Type.speed = Just 0,
          Seat.Type.eventTeam = Just EventTeam.Type.Cloudspire,
          Seat.Type.graveyardOrder = GraveyardOrder.Type.Matters,
          Seat.Type.manaPool = [ManaType.Type.Colored Color.Type.Red, ManaType.Type.Colorless],
          Seat.Type.battlefield = Seq.singleton (card "Mountain"),
          Seat.Type.hand = Seq.singleton (card "Lightning Bolt"),
          Seat.Type.graveyard = Seq.singleton (card "Goblin Piker"),
          Seat.Type.library = Seq.singleton (card "Island"),
          Seat.Type.exile = Seq.singleton (card "Bad Moon"),
          Seat.Type.command = Seq.singleton (card "Shimatsu the Bloodcloaked"),
          Seat.Type.ante = Seq.singleton (card "Contract from Below"),
          Seat.Type.sideDecks = Map.fromList [(SideDeck.Type.Attraction, Seq.singleton (card "Bumper Cars")), (SideDeck.Type.Scheme, Seq.fromList [card "Look Skyward and Despair", card "All in Good Time"])],
          Seat.Type.startingDeck = Map.fromList [(CardName.Type.MkCardName (Text.pack "Plains"), 199)],
          Seat.Type.outsideTheGame = Map.fromList [(CardName.Type.MkCardName (Text.pack "Lightning Bolt"), 2)],
          Seat.Type.dungeons = Set.fromList [CardName.Type.MkCardName (Text.pack "Lost Mine of Phandelver"), CardName.Type.MkCardName (Text.pack "Undercity")],
          Seat.Type.stickerSheets = Seq.fromList [Text.pack "Night Brushwagg Ringmaster", Text.pack "Slimy Burrito Illusion"]
        }
      " {\"name\":\"alice\",\"life\":7,\"counters\":[{\"key\":\"Energy\",\"value\":3}],\"team\":1,\"range\":2,\"emperor\":true,\"speed\":0,\"eventTeam\":\"Cloudspire\",\"graveyardOrder\":\"Matters\",\"manaPool\":\"RC\",\"battlefield\":[{\"card\":\"Mountain\"}],\"hand\":[{\"card\":\"Lightning Bolt\"}],\"graveyard\":[{\"card\":\"Goblin Piker\"}],\"library\":[{\"card\":\"Island\"}],\"exile\":[{\"card\":\"Bad Moon\"}],\"command\":[{\"card\":\"Shimatsu the Bloodcloaked\"}],\"ante\":[{\"card\":\"Contract from Below\"}],\"sideDecks\":[{\"key\":\"Attraction\",\"value\":[{\"card\":\"Bumper Cars\"}]},{\"key\":\"Scheme\",\"value\":[{\"card\":\"Look Skyward and Despair\"},{\"card\":\"All in Good Time\"}]}],\"startingDeck\":[{\"key\":\"Plains\",\"value\":199}],\"outsideTheGame\":[{\"key\":\"Lightning Bolt\",\"value\":2}],\"dungeons\":[\"Lost Mine of Phandelver\",\"Undercity\"],\"stickerSheets\":[\"Night Brushwagg Ringmaster\",\"Slimy Burrito Illusion\"]} "
  Spec.it s "an unknown mana symbol is refused" $
    Spec.assertBool
      s
      (Either.isLeft (Common.parse (Text.pack " {\"name\":\"bob\",\"manaPool\":\"RX\"} ") >>= Codec.decode Seat.codec))
      "expected a decode failure"
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Seat.codec

empty :: String -> Seat.Type.Seat
empty name =
  Seat.Type.MkSeat
    { Seat.Type.name = Label.Type.MkLabel (Text.pack name),
      Seat.Type.life = 20,
      Seat.Type.counters = Map.empty,
      Seat.Type.team = Nothing,
      Seat.Type.range = Nothing,
      Seat.Type.emperor = False,
      Seat.Type.speed = Nothing,
      Seat.Type.eventTeam = Nothing,
      Seat.Type.graveyardOrder = GraveyardOrder.Type.Indifferent,
      Seat.Type.manaPool = [],
      Seat.Type.battlefield = Seq.empty,
      Seat.Type.hand = Seq.empty,
      Seat.Type.graveyard = Seq.empty,
      Seat.Type.library = Seq.empty,
      Seat.Type.exile = Seq.empty,
      Seat.Type.command = Seq.empty,
      Seat.Type.ante = Seq.empty,
      Seat.Type.sideDecks = Map.empty,
      Seat.Type.startingDeck = Map.empty,
      Seat.Type.outsideTheGame = Map.empty,
      Seat.Type.dungeons = Set.empty,
      Seat.Type.stickerSheets = Seq.empty,
      Seat.Type.draftNotes = Map.empty
    }

card :: String -> Placement.Type.Placement
card name =
  Placement.Type.MkPlacement
    { Placement.Type.card = CardName.Type.MkCardName (Text.pack name),
      Placement.Type.label = Nothing,
      Placement.Type.tapped = TapState.Type.Untapped,
      Placement.Type.readiness = Readiness.Type.Sick,
      Placement.Type.damage = 0,
      Placement.Type.counters = Map.empty,
      Placement.Type.token = False,
      Placement.Type.controller = Nothing,
      Placement.Type.attached = Nothing,
      Placement.Type.commander = False,
      Placement.Type.face = Nothing,
      Placement.Type.faceDown = Nothing,
      Placement.Type.protector = Nothing,
      Placement.Type.lights = Set.empty,
      Placement.Type.circled = Set.empty,
      Placement.Type.exiledWith = Nothing,
      Placement.Type.designations = Set.empty,
      Placement.Type.stickers = []
    }
