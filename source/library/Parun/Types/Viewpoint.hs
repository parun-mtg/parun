{-# LANGUAGE Safe #-}

module Parun.Types.Viewpoint where

import qualified Parun.Types.PlayerId as PlayerId

-- | Whose view of the game one is (CR 400.2).
data Viewpoint
  = -- | CR 400.2 / 724.4: what this player may see.
    Seat PlayerId.PlayerId
  | -- | CR 400.2: what every player may see, whoever they are.
    Public
  | -- | CR 400.2: what any player may see, one who has left included.
    EverySeat
  | -- | The whole game, what no player may look at (CR 406.3, 708.5) included.
    Everything
  deriving (Eq, Ord, Show)
