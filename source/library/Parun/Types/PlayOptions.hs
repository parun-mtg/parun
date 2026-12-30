{-# LANGUAGE Safe #-}

module Parun.Types.PlayOptions where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Types.FirstTurn as FirstTurn
import qualified Parun.Types.Key as Key
import qualified Parun.Types.Limits as Limits
import qualified Parun.Types.Playout as Playout
import qualified Parun.Types.SearchBudget as SearchBudget
import qualified Parun.Types.SearchMethod as SearchMethod
import qualified Parun.Types.Weights as Weights

-- | What `parun play` was asked for, seats numbered from one.
data PlayOptions = MkPlayOptions
  { -- | The generator's key; drawn from the operating system when absent.
    seed :: Maybe Key.Key,
    first :: FirstTurn.FirstTurn,
    -- | The seats the search bot plays, with how hard it looks and what it values in a position.
    bots :: Map.Map Natural.Natural (SearchBudget.SearchBudget, Weights.Weights),
    -- | The seats the goldfish plays (Parun.Play.Game.goldfish).
    goldfish :: Set.Set Natural.Natural,
    -- | Whether every seat not the bot's speaks the line protocol.
    json :: Bool,
    -- | Where to save the game as a scenario.
    save :: Maybe FilePath,
    -- | CR 404.3: the seats that arrange cards put into their graveyard at the same time.
    arrangesGraveyard :: Set.Set Natural.Natural,
    -- | The format both decks must be legal in, a file under data/formats; any deck when absent.
    format :: Maybe Text.Text,
    -- | How large the game may grow.
    limits :: Limits.Limits,
    -- | The meta file whose decks the search bot infers an opponent's unseen cards from.
    meta :: Maybe FilePath,
    -- | The format the search bot deals unseen cards from, absent a meta; the game's when absent.
    pool :: Maybe Text.Text,
    -- | The milliseconds the search bot may think over a decision; 0, no limit.
    thinkLimit :: Natural.Natural
  }
  deriving (Eq, Show)

-- | The defaults. No seat is the bot's, the goldfish's or on the line protocol.
none :: PlayOptions
none = MkPlayOptions {seed = Nothing, first = FirstTurn.Drawn, bots = Map.empty, goldfish = Set.empty, json = False, save = Nothing, arrangesGraveyard = Set.empty, format = Nothing, limits = Limits.standard, meta = Nothing, pool = Nothing, thinkLimit = 5000}

-- | A seat the search bot plays unless told otherwise.
bot :: (SearchBudget.SearchBudget, Weights.Weights)
bot = (budget, Weights.neutral)

-- | The search bot's budget unless told otherwise, one a browser turn stays
-- responsive at (docs/calibration.md).
budget :: SearchBudget.SearchBudget
budget = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 0, SearchBudget.prompts = 40, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Tactical, SearchBudget.mistakes = 0, SearchBudget.margin = 1, SearchBudget.finals = 0, SearchBudget.method = SearchMethod.Flat}
