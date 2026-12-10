{-# LANGUAGE Safe #-}

module Parun.Types.Clash where

import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's Clash arm (CR 701.30b): where the
-- outcome is bound, and where the chosen opponent is.
data Clash = MkClash
  { -- | Bound to 1 where the resolving controller won (CR 701.30d) and 0 where
    -- they did not: Pulling Teeth's "if you win" and its "otherwise".
    slot :: SlotName.SlotName,
    -- | Where CR 701.30b's chosen opponent is bound as a player, for "that
    -- player" (Captivating Glance, Pollen Lullaby). Nothing for the cards that
    -- read only the outcome.
    opponent :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
