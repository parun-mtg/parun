{-# LANGUAGE Safe #-}

module Parun.Types.Crowned where

-- | A player paired with a Parun.Types.Crown or, where the question is only
-- who holds it, a Parun.Types.SoleDesignation: who becomes it
-- (Effect.BecomeMonarch, a Parun.Types.MonarchTarget), who became it
-- (GameEvent.BecameMonarch, a Parun.Types.PlayerId) and who is asked whether
-- they hold it (Quantity.IsMonarch, a Parun.Types.PlayerRef).
data Crowned crown player = MkCrowned
  { crown :: crown,
    player :: player
  }
  deriving (Eq, Ord, Show)
