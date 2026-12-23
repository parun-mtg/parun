{-# LANGUAGE Safe #-}

module Parun.Codec.BoardSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Board as Board
import qualified Parun.Codec.PlacementSpec as PlacementSpec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackOption as AttackOption.Type
import qualified Parun.Types.Board as Board.Type
import qualified Parun.Types.CombatStep as CombatStep.Type
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.GraveyardOrder as GraveyardOrder.Type
import qualified Parun.Types.Label as Label.Type
import qualified Parun.Types.Phase as Phase.Type
import qualified Parun.Types.Seat as Seat.Type
import qualified Parun.Types.StackPlacement as StackPlacement.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Board" $ do
  Spec.it s "the step is its flat name" $
    CommonSpec.assertCodec
      s
      Board.codec
      Board.Type.MkBoard
        { Board.Type.seats = seat "alice" :| [seat "bob"],
          Board.Type.active = Label.Type.MkLabel (Text.pack "alice"),
          Board.Type.stack = Seq.empty,
          Board.Type.turn = 1,
          Board.Type.phase = Phase.Type.Combat CombatStep.Type.DeclareAttackers,
          Board.Type.crowns = Map.empty,
          Board.Type.initiative = Nothing,
          Board.Type.attackOption = Just AttackOption.Type.MultiplePlayers,
          Board.Type.brawl = False,
          Board.Type.sharedTeamTurns = False,
          Board.Type.sharedTeamLife = False,
          Board.Type.deployCreatures = False,
          Board.Type.twoHeadedGiant = False,
          Board.Type.alternatingTeams = False,
          Board.Type.ante = False
        }
      " {\"seats\":[{\"name\":\"alice\"},{\"name\":\"bob\"}],\"active\":\"alice\",\"step\":\"DeclareAttackers\"} "
  Spec.it s "a monarch, and who has the initiative" $
    CommonSpec.assertCodec
      s
      Board.codec
      Board.Type.MkBoard
        { Board.Type.seats = seat "alice" :| [seat "bob"],
          Board.Type.active = Label.Type.MkLabel (Text.pack "alice"),
          Board.Type.stack = Seq.empty,
          Board.Type.turn = 1,
          Board.Type.phase = Phase.Type.PrecombatMain,
          Board.Type.crowns = Map.singleton Crown.Monarch (Label.Type.MkLabel (Text.pack "bob")),
          Board.Type.initiative = Just (Label.Type.MkLabel (Text.pack "alice")),
          Board.Type.attackOption = Just AttackOption.Type.MultiplePlayers,
          Board.Type.brawl = False,
          Board.Type.sharedTeamTurns = False,
          Board.Type.sharedTeamLife = False,
          Board.Type.deployCreatures = False,
          Board.Type.twoHeadedGiant = False,
          Board.Type.alternatingTeams = False,
          Board.Type.ante = False
        }
      " {\"seats\":[{\"name\":\"alice\"},{\"name\":\"bob\"}],\"active\":\"alice\",\"step\":\"PrecombatMain\",\"monarch\":\"bob\",\"initiative\":\"alice\"} "
  Spec.it s "an attack option, and none" $ do
    CommonSpec.assertCodec
      s
      Board.codec
      Board.Type.MkBoard
        { Board.Type.seats = seat "alice" :| [seat "bob"],
          Board.Type.active = Label.Type.MkLabel (Text.pack "alice"),
          Board.Type.stack = Seq.empty,
          Board.Type.turn = 1,
          Board.Type.phase = Phase.Type.PrecombatMain,
          Board.Type.crowns = Map.empty,
          Board.Type.initiative = Nothing,
          Board.Type.attackOption = Just AttackOption.Type.Leftward,
          Board.Type.brawl = False,
          Board.Type.sharedTeamTurns = False,
          Board.Type.sharedTeamLife = False,
          Board.Type.deployCreatures = False,
          Board.Type.twoHeadedGiant = False,
          Board.Type.alternatingTeams = False,
          Board.Type.ante = False
        }
      " {\"seats\":[{\"name\":\"alice\"},{\"name\":\"bob\"}],\"active\":\"alice\",\"step\":\"PrecombatMain\",\"attackOption\":\"Leftward\"} "
    CommonSpec.assertCodec
      s
      Board.codec
      Board.Type.MkBoard
        { Board.Type.seats = seat "alice" :| [seat "bob"],
          Board.Type.active = Label.Type.MkLabel (Text.pack "alice"),
          Board.Type.stack = Seq.empty,
          Board.Type.turn = 1,
          Board.Type.phase = Phase.Type.PrecombatMain,
          Board.Type.crowns = Map.empty,
          Board.Type.initiative = Nothing,
          Board.Type.attackOption = Nothing,
          Board.Type.brawl = False,
          Board.Type.sharedTeamTurns = False,
          Board.Type.sharedTeamLife = False,
          Board.Type.deployCreatures = False,
          Board.Type.twoHeadedGiant = False,
          Board.Type.alternatingTeams = False,
          Board.Type.ante = False
        }
      " {\"seats\":[{\"name\":\"alice\"},{\"name\":\"bob\"}],\"active\":\"alice\",\"step\":\"PrecombatMain\",\"attackOption\":null} "
  Spec.it s "game-wide options" $
    CommonSpec.assertCodec
      s
      Board.codec
      Board.Type.MkBoard
        { Board.Type.seats = seat "alice" :| [seat "bob"],
          Board.Type.active = Label.Type.MkLabel (Text.pack "alice"),
          Board.Type.stack = Seq.empty,
          Board.Type.turn = 1,
          Board.Type.phase = Phase.Type.PrecombatMain,
          Board.Type.crowns = Map.empty,
          Board.Type.initiative = Nothing,
          Board.Type.attackOption = Just AttackOption.Type.MultiplePlayers,
          Board.Type.brawl = True,
          Board.Type.sharedTeamTurns = True,
          Board.Type.sharedTeamLife = True,
          Board.Type.deployCreatures = True,
          Board.Type.twoHeadedGiant = True,
          Board.Type.alternatingTeams = False,
          Board.Type.ante = False
        }
      " {\"seats\":[{\"name\":\"alice\"},{\"name\":\"bob\"}],\"active\":\"alice\",\"step\":\"PrecombatMain\",\"brawl\":true,\"sharedTeamTurns\":true,\"sharedTeamLife\":true,\"deployCreatures\":true,\"twoHeadedGiant\":true} "
  Spec.it s "a later turn" $
    CommonSpec.assertCodec
      s
      Board.codec
      Board.Type.MkBoard
        { Board.Type.seats = seat "alice" :| [seat "bob"],
          Board.Type.active = Label.Type.MkLabel (Text.pack "bob"),
          Board.Type.stack = Seq.empty,
          Board.Type.turn = 2,
          Board.Type.phase = Phase.Type.PrecombatMain,
          Board.Type.crowns = Map.empty,
          Board.Type.initiative = Nothing,
          Board.Type.attackOption = Just AttackOption.Type.MultiplePlayers,
          Board.Type.brawl = False,
          Board.Type.sharedTeamTurns = False,
          Board.Type.sharedTeamLife = False,
          Board.Type.deployCreatures = False,
          Board.Type.twoHeadedGiant = False,
          Board.Type.alternatingTeams = False,
          Board.Type.ante = False
        }
      " {\"seats\":[{\"name\":\"alice\"},{\"name\":\"bob\"}],\"active\":\"bob\",\"turn\":2,\"step\":\"PrecombatMain\"} "
  Spec.it s "a stack, top first" $
    CommonSpec.assertCodec
      s
      Board.codec
      Board.Type.MkBoard
        { Board.Type.seats = seat "alice" :| [seat "bob"],
          Board.Type.active = Label.Type.MkLabel (Text.pack "alice"),
          Board.Type.stack = Seq.fromList [onStack "bob" "Goblin Piker", onStack "alice" "Divination"],
          Board.Type.turn = 1,
          Board.Type.phase = Phase.Type.PrecombatMain,
          Board.Type.crowns = Map.empty,
          Board.Type.initiative = Nothing,
          Board.Type.attackOption = Just AttackOption.Type.MultiplePlayers,
          Board.Type.brawl = False,
          Board.Type.sharedTeamTurns = False,
          Board.Type.sharedTeamLife = False,
          Board.Type.deployCreatures = False,
          Board.Type.twoHeadedGiant = False,
          Board.Type.alternatingTeams = False,
          Board.Type.ante = False
        }
      " {\"seats\":[{\"name\":\"alice\"},{\"name\":\"bob\"}],\"active\":\"alice\",\"stack\":[{\"owner\":\"bob\",\"card\":\"Goblin Piker\"},{\"owner\":\"alice\",\"card\":\"Divination\"}],\"step\":\"PrecombatMain\"} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Board.codec

seat :: String -> Seat.Type.Seat
seat name =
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

onStack :: String -> String -> StackPlacement.Type.StackPlacement
onStack owner name =
  StackPlacement.Type.MkStackPlacement
    { StackPlacement.Type.owner = Label.Type.MkLabel (Text.pack owner),
      StackPlacement.Type.placement = PlacementSpec.plain name
    }
