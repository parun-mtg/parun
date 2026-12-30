{-# LANGUAGE Safe #-}

module Parun.Types.ExileLooker where

import qualified Parun.Types.PlayerId as PlayerId

-- | CR 406.3: one grant of permission to look at a card exiled face down.
data ExileLooker
  = -- | CR 406.3: the seat the instruction named, stored (Extract Power).
    ThePlayer PlayerId.PlayerId
  | -- | CR 702.75a: whoever controls the permanent that exiled the card, asked afresh each time.
    --
    -- CR 406.3 keeps the look a seat once had:
    -- 'Parun.Engine.Exile.accrueLookers' stamps each such controller as a
    -- 'ThePlayer' beside this one.
    TheExiler
  deriving (Eq, Ord, Show)
