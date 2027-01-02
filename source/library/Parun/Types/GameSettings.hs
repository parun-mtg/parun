{-# LANGUAGE Safe #-}

module Parun.Types.GameSettings where

import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Types.AttackOption as AttackOption
import qualified Parun.Types.Emperors as Emperors
import qualified Parun.Types.Format as Format
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.RangeOfInfluence as RangeOfInfluence
import qualified Parun.Types.Teams as Teams

-- | CR 800.2: the options a game was started with; a named format is a preset
-- over them (CR 903.12a). Never written once the game begins. A subgame
-- (CR 730) and a restarted game (CR 728) each carry their own copy.
data GameSettings = MkGameSettings
  { -- | CR 903.12a: whether this is a Brawl game; its deck construction is Parun.Legality's.
    brawl :: Bool,
    -- | CR 806.2b: the attack option in use; Nothing (CR 507.1) is for two seats alone.
    attackOption :: Maybe AttackOption.AttackOption,
    -- | CR 808.1: which team each player is on; Teams.none is a game not between teams (CR 102.4).
    teams :: Teams.Teams,
    -- | CR 805.1: whether each team takes its turns together (Parun.Engine.Turn.sharesTurn).
    sharedTeamTurns :: Bool,
    -- | CR 810.4 / 904.13b: whether each team shares one life total (Game.lifeSharers).
    sharedTeamLife :: Bool,
    -- | CR 801.2a: each player's range of influence, read through Parun.Engine.Game.inRangeOf.
    rangeOfInfluence :: RangeOfInfluence.RangeOfInfluence,
    -- | CR 804.2: whether each creature has the deploy ability (Parun.Engine.Deploy).
    deployCreatures :: Bool,
    -- | CR 809.2: each team's emperor; Emperors.none outside that variant.
    emperors :: Emperors.Emperors,
    -- | CR 810: whether this is a Two-Headed Giant game.
    --
    -- The variant's other options are their own fields: a caller sets teams
    -- (CR 810.1), sharedTeamTurns (CR 810.2) and sharedTeamLife (CR 810.4)
    -- beside it.
    twoHeadedGiant :: Bool,
    -- | CR 811: whether this is an Alternating Teams game (Parun.Engine.AlternatingTeams.setUp).
    alternatingTeams :: Bool,
    -- | CR 807: whether this is a Grand Melee game (Parun.Engine.GrandMelee.setUp).
    grandMelee :: Bool,
    -- | CR 407.1: whether this game is played for ante.
    ante :: Bool,
    -- | CR 901.15: whether a Planechase game uses one communal planar deck.
    singlePlanarDeck :: Bool,
    -- | CR 100.2: the format the decks were built for; Nothing is no format's construction rules.
    format :: Maybe Format.Format,
    -- | CR 102.1: what each player is called, where the host says; an absent player has no name.
    playerNames :: Map.Map PlayerId.PlayerId Text.Text,
    -- | CR 100.6a: how many games of its match each player lost before this one.
    losses :: Map.Map PlayerId.PlayerId Natural.Natural
  }
  deriving (Eq, Ord, Show)

-- | CR 800.2 / CR 103: a game with no option in use. CR 802.1 is the default
-- attack option: at two seats it coincides with CR 506.2, and at three or more,
-- where CR 806.2b requires one of the three, it alone needs no seating agreed.
plain :: GameSettings
plain =
  MkGameSettings
    { brawl = False,
      attackOption = Just AttackOption.MultiplePlayers,
      teams = Teams.none,
      sharedTeamTurns = False,
      sharedTeamLife = False,
      rangeOfInfluence = RangeOfInfluence.unlimited,
      deployCreatures = False,
      emperors = Emperors.none,
      twoHeadedGiant = False,
      alternatingTeams = False,
      grandMelee = False,
      ante = False,
      singlePlanarDeck = False,
      format = Nothing,
      playerNames = Map.empty,
      losses = Map.empty
    }
