{-# LANGUAGE Safe #-}

module Parun.Types.PlayerSacrifices where

import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's PlayerSacrifices arm: each player the
-- reference names sacrifices this many permanents matching the filter.
-- CR 101.4: every seat's pick is made, in APNAP order, before any of them is
-- sacrificed.
data PlayerSacrifices = MkPlayerSacrifices
  { players :: PlayerRef.PlayerRef,
    -- | The player Filter narrowing `players`.
    who :: Maybe (Filter.Filter Keyword.Keyword),
    filter :: Filter.Filter Keyword.Keyword,
    -- | CR 101.4 / 608.2f: further kinds sacrificed in the same action, `quantity` of each.
    --
    -- No permanent counts for two kinds.
    also :: [Filter.Filter Keyword.Keyword],
    quantity :: Quantity.Quantity,
    -- | Where the PERMANENTS sacrificed are bound as a group, by battlefield id (CR 608.2h).
    permanents :: Maybe SlotName.SlotName,
    -- | Where the CARDS sacrificed are bound, as they are in the graveyard (CR 400.7j).
    buried :: Maybe SlotName.SlotName,
    -- | Whether each victim picks (CR 701.21a) or nothing does ("at random").
    selection :: CardSelection.CardSelection
  }
  deriving (Eq, Ord, Show)
