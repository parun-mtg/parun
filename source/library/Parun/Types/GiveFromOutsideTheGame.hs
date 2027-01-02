{-# LANGUAGE Safe #-}

module Parun.Types.GiveFromOutsideTheGame where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.SlotName as SlotName

-- | CR 108.3b: the resolving controller gives an opponent a card they own from
-- outside the game, where it stays.
data GiveFromOutsideTheGame = MkGiveFromOutsideTheGame
  { -- | Which cards may be given, matched against the PRINTED FACE (CR 604.3).
    filter :: Filter.Filter Keyword.Keyword,
    -- | The slot the opponent is bound to.
    player :: SlotName.SlotName,
    -- | The slot bound to an object standing for the card, still outside the game.
    slot :: SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
