{-# LANGUAGE Safe #-}

module Parun.Types.AimedAt where

import qualified Data.Set as Set
import qualified Parun.Types.AimedPlayers as AimedPlayers
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | CR 508.1c through CR 802.3a: what a resolution-generated attack restriction
-- says the attack may not be AIMED at -- whose side of the board, and which of
-- CR 506.3's attackable things on that side.
data AimedAt = MkAimedAt
  { defenders :: AimedPlayers.AimedPlayers,
    -- | CR 506.3: which announcements aimed at a player in 'defenders' are barred.
    kinds :: Set.Set AttackTargetKind.AttackTargetKind,
    -- | CR 508.1c: which permanents of those kinds are barred, never the player; Nothing bars all.
    permanents :: Maybe (Filter.Filter Keyword.Keyword)
  }
  deriving (Eq, Ord, Show)
