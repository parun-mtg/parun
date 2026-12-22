{-# LANGUAGE Safe #-}

module Parun.Types.JoinedAttack where

import qualified Parun.Types.PlayerRef as PlayerRef

-- | What a creature an effect states is attacking is attacking (CR 508.4).
data JoinedAttack
  = -- | CR 508.4: what the resolving controller chooses among the players and
    -- planeswalkers this attacking player is attacking (Tahngarth, First Mate).
    Alongside PlayerRef.PlayerRef
  | -- | CR 508.4b: this player, specified by the effect, and nothing else of
    -- theirs (Midnight Crusader Shuttle).
    ThatPlayer PlayerRef.PlayerRef
  deriving (Eq, Ord, Show)
