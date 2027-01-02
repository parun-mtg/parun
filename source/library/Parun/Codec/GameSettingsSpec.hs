{-# LANGUAGE Safe #-}

module Parun.Codec.GameSettingsSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.GameSettings as GameSettings
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackOption as AttackOption
import qualified Parun.Types.Emperors as Emperors
import qualified Parun.Types.Format as Format
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.RangeOfInfluence as RangeOfInfluence
import qualified Parun.Types.RuleFamily as RuleFamily
import qualified Parun.Types.TeamId as TeamId
import qualified Parun.Types.Teams as Teams

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.GameSettings" $ do
  -- CR 103: a two-player game, which uses no option at all -- CR 800.2's
  -- options being ones a multiplayer game adds.
  Spec.it s "a game started with no options" $
    CommonSpec.assertCodec
      s
      GameSettings.codec
      GameSettings.MkGameSettings {GameSettings.brawl = False, GameSettings.attackOption = Nothing, GameSettings.teams = Teams.none, GameSettings.sharedTeamTurns = False, GameSettings.sharedTeamLife = False, GameSettings.rangeOfInfluence = RangeOfInfluence.unlimited, GameSettings.deployCreatures = False, GameSettings.emperors = Emperors.none, GameSettings.twoHeadedGiant = False, GameSettings.alternatingTeams = False, GameSettings.grandMelee = False, GameSettings.ante = False, GameSettings.singlePlanarDeck = False, GameSettings.format = Nothing, GameSettings.playerNames = Map.empty, GameSettings.losses = Map.empty}
      " {\"brawl\":false,\"attackOption\":null,\"teams\":{},\"sharedTeamTurns\":false,\"sharedTeamLife\":false,\"rangeOfInfluence\":{},\"deployCreatures\":false,\"emperors\":{},\"twoHeadedGiant\":false,\"alternatingTeams\":false,\"grandMelee\":false,\"ante\":false,\"singlePlanarDeck\":false,\"format\":null} "
  -- CR 102.1: what the host calls the players, emitted only where it does.
  Spec.it s "a game whose host names a player" $
    CommonSpec.assertCodec
      s
      GameSettings.codec
      GameSettings.plain {GameSettings.playerNames = Map.singleton (PlayerId.MkPlayerId 1) (Text.pack "Ben")}
      " {\"brawl\":false,\"attackOption\":\"MultiplePlayers\",\"teams\":{},\"sharedTeamTurns\":false,\"sharedTeamLife\":false,\"rangeOfInfluence\":{},\"deployCreatures\":false,\"emperors\":{},\"twoHeadedGiant\":false,\"alternatingTeams\":false,\"grandMelee\":false,\"ante\":false,\"singlePlanarDeck\":false,\"format\":null,\"playerNames\":{\"1\":\"Ben\"}} "
  -- CR 903.12a: the same record with the Brawl option turned on.
  Spec.it s "a Brawl game" $
    CommonSpec.assertCodec
      s
      GameSettings.codec
      GameSettings.MkGameSettings {GameSettings.brawl = True, GameSettings.attackOption = Nothing, GameSettings.teams = Teams.none, GameSettings.sharedTeamTurns = False, GameSettings.sharedTeamLife = False, GameSettings.rangeOfInfluence = RangeOfInfluence.unlimited, GameSettings.deployCreatures = False, GameSettings.emperors = Emperors.none, GameSettings.twoHeadedGiant = False, GameSettings.alternatingTeams = False, GameSettings.grandMelee = False, GameSettings.ante = False, GameSettings.singlePlanarDeck = False, GameSettings.format = Nothing, GameSettings.playerNames = Map.empty, GameSettings.losses = Map.empty}
      " {\"brawl\":true,\"attackOption\":null,\"teams\":{},\"sharedTeamTurns\":false,\"sharedTeamLife\":false,\"rangeOfInfluence\":{},\"deployCreatures\":false,\"emperors\":{},\"twoHeadedGiant\":false,\"alternatingTeams\":false,\"grandMelee\":false,\"ante\":false,\"singlePlanarDeck\":false,\"format\":null} "
  -- CR 802.1: and the option every game parun starts uses.
  Spec.it s "a game using the attack multiple players option" $
    CommonSpec.assertCodec
      s
      GameSettings.codec
      GameSettings.MkGameSettings {GameSettings.brawl = False, GameSettings.attackOption = Just AttackOption.MultiplePlayers, GameSettings.teams = Teams.none, GameSettings.sharedTeamTurns = False, GameSettings.sharedTeamLife = False, GameSettings.rangeOfInfluence = RangeOfInfluence.unlimited, GameSettings.deployCreatures = False, GameSettings.emperors = Emperors.none, GameSettings.twoHeadedGiant = False, GameSettings.alternatingTeams = False, GameSettings.grandMelee = False, GameSettings.ante = False, GameSettings.singlePlanarDeck = False, GameSettings.format = Nothing, GameSettings.playerNames = Map.empty, GameSettings.losses = Map.empty}
      " {\"brawl\":false,\"attackOption\":\"MultiplePlayers\",\"teams\":{},\"sharedTeamTurns\":false,\"sharedTeamLife\":false,\"rangeOfInfluence\":{},\"deployCreatures\":false,\"emperors\":{},\"twoHeadedGiant\":false,\"alternatingTeams\":false,\"grandMelee\":false,\"ante\":false,\"singlePlanarDeck\":false,\"format\":null} "
  -- CR 803.1a: the option CR 807.2b makes the Grand Melee default. Its sibling
  -- Rightward is Parun.Codec.AttackOptionSpec's business; what is this record's
  -- is that the field carries a NAMED option rather than a flag.
  Spec.it s "a game using the attack left option" $
    CommonSpec.assertCodec
      s
      GameSettings.codec
      GameSettings.MkGameSettings {GameSettings.brawl = False, GameSettings.attackOption = Just AttackOption.Leftward, GameSettings.teams = Teams.none, GameSettings.sharedTeamTurns = False, GameSettings.sharedTeamLife = False, GameSettings.rangeOfInfluence = RangeOfInfluence.unlimited, GameSettings.deployCreatures = False, GameSettings.emperors = Emperors.none, GameSettings.twoHeadedGiant = False, GameSettings.alternatingTeams = False, GameSettings.grandMelee = False, GameSettings.ante = False, GameSettings.singlePlanarDeck = False, GameSettings.format = Nothing, GameSettings.playerNames = Map.empty, GameSettings.losses = Map.empty}
      " {\"brawl\":false,\"attackOption\":\"Leftward\",\"teams\":{},\"sharedTeamTurns\":false,\"sharedTeamLife\":false,\"rangeOfInfluence\":{},\"deployCreatures\":false,\"emperors\":{},\"twoHeadedGiant\":false,\"alternatingTeams\":false,\"grandMelee\":false,\"ante\":false,\"singlePlanarDeck\":false,\"format\":null} "
  -- CR 810.1 / 810.2 / 810.4 / 804.1: a Two-Headed Giant game, two teams of two
  -- each taking its turns together and sharing one life total, with the deploy
  -- creatures option.
  Spec.it s "a game played between teams" $
    CommonSpec.assertCodec
      s
      GameSettings.codec
      GameSettings.MkGameSettings
        { GameSettings.brawl = False,
          GameSettings.attackOption = Just AttackOption.MultiplePlayers,
          GameSettings.teams =
            Teams.MkTeams
              ( Map.fromList
                  [ (PlayerId.MkPlayerId 0, TeamId.MkTeamId 0),
                    (PlayerId.MkPlayerId 1, TeamId.MkTeamId 1),
                    (PlayerId.MkPlayerId 2, TeamId.MkTeamId 0),
                    (PlayerId.MkPlayerId 3, TeamId.MkTeamId 1)
                  ]
              ),
          GameSettings.sharedTeamTurns = True,
          GameSettings.sharedTeamLife = True,
          GameSettings.rangeOfInfluence = RangeOfInfluence.unlimited,
          GameSettings.deployCreatures = True,
          GameSettings.emperors = Emperors.none,
          GameSettings.twoHeadedGiant = True,
          GameSettings.alternatingTeams = False,
          GameSettings.grandMelee = False,
          GameSettings.ante = False,
          GameSettings.singlePlanarDeck = False,
          GameSettings.format = Nothing,
          GameSettings.playerNames = Map.empty,
          GameSettings.losses = Map.empty
        }
      " {\"brawl\":false,\"attackOption\":\"MultiplePlayers\",\"teams\":{\"0\":0,\"1\":1,\"2\":0,\"3\":1},\"sharedTeamTurns\":true,\"sharedTeamLife\":true,\"rangeOfInfluence\":{},\"deployCreatures\":true,\"emperors\":{},\"twoHeadedGiant\":true,\"alternatingTeams\":false,\"grandMelee\":false,\"ante\":false,\"singlePlanarDeck\":false,\"format\":null} "
  -- CR 801.2a: the limited range of influence option, one seat for two players.
  Spec.it s "a game using a limited range of influence" $
    CommonSpec.assertCodec
      s
      GameSettings.codec
      GameSettings.MkGameSettings
        { GameSettings.brawl = False,
          GameSettings.attackOption = Just AttackOption.MultiplePlayers,
          GameSettings.teams = Teams.none,
          GameSettings.sharedTeamTurns = False,
          GameSettings.sharedTeamLife = False,
          GameSettings.rangeOfInfluence = RangeOfInfluence.MkRangeOfInfluence (Map.fromList [(PlayerId.MkPlayerId 0, 1), (PlayerId.MkPlayerId 1, 1)]),
          GameSettings.deployCreatures = False,
          GameSettings.emperors = Emperors.none,
          GameSettings.twoHeadedGiant = False,
          GameSettings.alternatingTeams = False,
          GameSettings.grandMelee = False,
          GameSettings.ante = False,
          GameSettings.singlePlanarDeck = False,
          GameSettings.format = Nothing,
          GameSettings.playerNames = Map.empty,
          GameSettings.losses = Map.empty
        }
      " {\"brawl\":false,\"attackOption\":\"MultiplePlayers\",\"teams\":{},\"sharedTeamTurns\":false,\"sharedTeamLife\":false,\"rangeOfInfluence\":{\"0\":1,\"1\":1},\"deployCreatures\":false,\"emperors\":{},\"twoHeadedGiant\":false,\"alternatingTeams\":false,\"grandMelee\":false,\"ante\":false,\"singlePlanarDeck\":false,\"format\":null} "
  -- CR 809.2 / 809.3: an Emperor game, two teams of three with each team's
  -- emperor in its middle seat.
  Spec.it s "an Emperor game" $
    CommonSpec.assertCodec
      s
      GameSettings.codec
      GameSettings.MkGameSettings
        { GameSettings.brawl = False,
          GameSettings.attackOption = Just AttackOption.Adjacent,
          GameSettings.teams = Teams.MkTeams (Map.fromList (fmap (\p -> (PlayerId.MkPlayerId p, TeamId.MkTeamId (if p < 3 then 0 else 1))) [0 .. 5])),
          GameSettings.sharedTeamTurns = False,
          GameSettings.sharedTeamLife = False,
          GameSettings.rangeOfInfluence = RangeOfInfluence.MkRangeOfInfluence (Map.fromList (fmap (\p -> (PlayerId.MkPlayerId p, if p == 1 || p == 4 then 2 else 1)) [0 .. 5])),
          GameSettings.deployCreatures = True,
          GameSettings.emperors = Emperors.MkEmperors (Map.fromList [(TeamId.MkTeamId 0, PlayerId.MkPlayerId 1), (TeamId.MkTeamId 1, PlayerId.MkPlayerId 4)]),
          GameSettings.twoHeadedGiant = False,
          GameSettings.alternatingTeams = False,
          GameSettings.grandMelee = False,
          GameSettings.ante = False,
          GameSettings.singlePlanarDeck = False,
          GameSettings.format = Nothing,
          GameSettings.playerNames = Map.empty,
          GameSettings.losses = Map.empty
        }
      " {\"brawl\":false,\"attackOption\":\"Adjacent\",\"teams\":{\"0\":0,\"1\":0,\"2\":0,\"3\":1,\"4\":1,\"5\":1},\"sharedTeamTurns\":false,\"sharedTeamLife\":false,\"rangeOfInfluence\":{\"0\":1,\"1\":2,\"2\":1,\"3\":1,\"4\":2,\"5\":1},\"deployCreatures\":true,\"emperors\":{\"0\":1,\"1\":4},\"twoHeadedGiant\":false,\"alternatingTeams\":false,\"grandMelee\":false,\"ante\":false,\"singlePlanarDeck\":false,\"format\":null} "
  -- CR 407.1: the same record with the ante option turned on.
  Spec.it s "a game played for ante" $
    CommonSpec.assertCodec
      s
      GameSettings.codec
      GameSettings.plain {GameSettings.ante = True}
      " {\"brawl\":false,\"attackOption\":\"MultiplePlayers\",\"teams\":{},\"sharedTeamTurns\":false,\"sharedTeamLife\":false,\"rangeOfInfluence\":{},\"deployCreatures\":false,\"emperors\":{},\"twoHeadedGiant\":false,\"alternatingTeams\":false,\"grandMelee\":false,\"ante\":true,\"singlePlanarDeck\":false,\"format\":null} "
  -- CR 901.15: the same record with the single planar deck option turned on.
  Spec.it s "a Planechase game with one communal planar deck" $
    CommonSpec.assertCodec
      s
      GameSettings.codec
      GameSettings.plain {GameSettings.singlePlanarDeck = True}
      " {\"brawl\":false,\"attackOption\":\"MultiplePlayers\",\"teams\":{},\"sharedTeamTurns\":false,\"sharedTeamLife\":false,\"rangeOfInfluence\":{},\"deployCreatures\":false,\"emperors\":{},\"twoHeadedGiant\":false,\"alternatingTeams\":false,\"grandMelee\":false,\"ante\":false,\"singlePlanarDeck\":true,\"format\":null} "
  -- CR 100.2b: the same record for a game of limited decks.
  Spec.it s "a game under a format" $
    CommonSpec.assertCodec
      s
      GameSettings.codec
      GameSettings.plain {GameSettings.format = Just (Format.MkFormat RuleFamily.Limited Nothing Set.empty)}
      " {\"brawl\":false,\"attackOption\":\"MultiplePlayers\",\"teams\":{},\"sharedTeamTurns\":false,\"sharedTeamLife\":false,\"rangeOfInfluence\":{},\"deployCreatures\":false,\"emperors\":{},\"twoHeadedGiant\":false,\"alternatingTeams\":false,\"grandMelee\":false,\"ante\":false,\"singlePlanarDeck\":false,\"format\":{\"rules\":\"Limited\"}} "
  -- CR 807: the same record with the Grand Melee variant turned on.
  Spec.it s "a Grand Melee game" $
    CommonSpec.assertCodec
      s
      GameSettings.codec
      GameSettings.plain {GameSettings.grandMelee = True}
      " {\"brawl\":false,\"attackOption\":\"MultiplePlayers\",\"teams\":{},\"sharedTeamTurns\":false,\"sharedTeamLife\":false,\"rangeOfInfluence\":{},\"deployCreatures\":false,\"emperors\":{},\"twoHeadedGiant\":false,\"alternatingTeams\":false,\"grandMelee\":true,\"ante\":false,\"singlePlanarDeck\":false,\"format\":null} "
  -- CR 811: an Alternating Teams game, two teams of two seated alternately.
  Spec.it s "an Alternating Teams game" $
    CommonSpec.assertCodec
      s
      GameSettings.codec
      GameSettings.plain
        { GameSettings.teams = Teams.MkTeams (Map.fromList (fmap (\p -> (PlayerId.MkPlayerId p, TeamId.MkTeamId (mod p 2))) [0 .. 3])),
          GameSettings.alternatingTeams = True,
          GameSettings.ante = False,
          GameSettings.singlePlanarDeck = False,
          GameSettings.format = Nothing,
          GameSettings.playerNames = Map.empty,
          GameSettings.losses = Map.empty
        }
      " {\"brawl\":false,\"attackOption\":\"MultiplePlayers\",\"teams\":{\"0\":0,\"1\":1,\"2\":0,\"3\":1},\"sharedTeamTurns\":false,\"sharedTeamLife\":false,\"rangeOfInfluence\":{},\"deployCreatures\":false,\"emperors\":{},\"twoHeadedGiant\":false,\"alternatingTeams\":true,\"grandMelee\":false,\"ante\":false,\"singlePlanarDeck\":false,\"format\":null} "
  -- CR 100.6a: the third game of a match its first player has lost one of.
  Spec.it s "a later game of a match" $
    CommonSpec.assertCodec
      s
      GameSettings.codec
      GameSettings.plain {GameSettings.losses = Map.singleton (PlayerId.MkPlayerId 0) 1}
      " {\"brawl\":false,\"attackOption\":\"MultiplePlayers\",\"teams\":{},\"sharedTeamTurns\":false,\"sharedTeamLife\":false,\"rangeOfInfluence\":{},\"deployCreatures\":false,\"emperors\":{},\"twoHeadedGiant\":false,\"alternatingTeams\":false,\"grandMelee\":false,\"ante\":false,\"singlePlanarDeck\":false,\"format\":null,\"losses\":[{\"key\":0,\"value\":1}]} "
