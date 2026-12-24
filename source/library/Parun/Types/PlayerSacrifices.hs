{-# LANGUAGE Safe #-}

module Parun.Types.PlayerSacrifices where

import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's PlayerSacrifices arm (#1305): each player
-- the reference names sacrifices this many permanents matching the filter, in CR
-- 101.4's APNAP order -- every seat's pick is made before any of them is
-- sacrificed, which is that rule's own worked example.
data PlayerSacrifices = MkPlayerSacrifices
  { players :: PlayerRef.PlayerRef,
    -- | The player Filter narrowing `players`, Parun.Types.PlayersWho's `who`
    -- -- Desolation's "each player who tapped a land for mana this turn".
    who :: Maybe (Filter.Filter Keyword.Keyword),
    filter :: Filter.Filter Keyword.Keyword,
    -- | CR 101.4 / 608.2f: the further kinds sacrificed in the same action,
    -- `quantity` of each and no permanent for two kinds -- Perilous
    -- Predicament's "an artifact creature and a nonartifact creature". Elided
    -- rather than written empty.
    also :: [Filter.Filter Keyword.Keyword],
    quantity :: Quantity.Quantity,
    -- | Where the PERMANENTS CR 701.21a sacrificed are written as a group, under
    -- the ids they held on the battlefield, so a later effect reads them off CR
    -- 608.2h's last known information -- Consume's "its power".
    -- Parun.Types.Destroy's `permanents`.
    permanents :: Maybe SlotName.SlotName,
    -- | Where the CARDS CR 701.21a put into a graveyard are written, as they are
    -- there (CR 400.7j) -- Eumidian Wastewaker's "each land card put into a
    -- graveyard this way". Parun.Types.Destroy's `buried`.
    buried :: Maybe SlotName.SlotName,
    -- | Whether each victim picks (CR 701.21a) or nothing does: Tyrant of
    -- Discord's "chooses a permanent they control at random".
    selection :: CardSelection.CardSelection
  }
  deriving (Eq, Ord, Show)
