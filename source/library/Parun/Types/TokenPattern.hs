{-# LANGUAGE Safe #-}

module Parun.Types.TokenPattern where

import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | CR 111.1 / 614.1: which token creations a token replacement intercepts.
data TokenPattern = MkTokenPattern
  { -- | CR 111.2: the player creating the tokens, "if YOU would create" (Xorn).
    creator :: ControllerRelation.ControllerRelation,
    -- | Whose control they would be created under, who need not be the creator.
    whose :: ControllerRelation.ControllerRelation,
    -- | CR 111.3: what the token would be. A creation matches when any lot does; only those change.
    whatToken :: Filter.Filter Keyword.Keyword,
    -- | CR 614.16: only a lot TokenLot.byEffect marks, "if an effect would"; False is every lot.
    effectsOnly :: Bool,
    -- | CR 614.1a: only the first time each turn, spent by any creation of the player's this turn.
    firstEachTurn :: Bool
  }
  deriving (Eq, Ord, Show)
