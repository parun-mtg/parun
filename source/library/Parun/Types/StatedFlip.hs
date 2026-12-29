{-# LANGUAGE Safe #-}

module Parun.Types.StatedFlip where

import qualified Parun.Types.CoinFace as CoinFace

-- | The payload of Parun.Types.PlayerEffect's StateCoinFlip arm: what an effect
-- states about a coin flip this player flips, in CR 705.3's two halves. A card
-- stating only one leaves the other field inert.
data StatedFlip = MkStatedFlip
  { -- | CR 705.3's "a coin flip has a certain result": the face to use instead of
    -- the one the coin came up. Nothing states no face, and the actual flip
    -- stands.
    face :: Maybe CoinFace.CoinFace,
    -- | CR 705.3's "a certain player wins a coin flip". Reaches even CR 705.2's
    -- first-sentence flip, which no player could otherwise win -- Edgar's own
    -- ruling says so, and rule 705.3's last sentence is what allows it.
    wins :: Bool,
    -- | Edgar, King of Figaro's "the FIRST time you flip one or more coins each
    -- turn". False states every flip, which no card prints: Parun.CardSpec's "a
    -- stated coin flip is the turn's first".
    --
    -- Spent on the first INSTRUCTION, not the first FLIP (Edgar's ruling on a
    -- multi-coin instruction): data/scenarios/coin's "CR 705.3 a statement
    -- spent on an instruction reaches every coin of it" proves it.
    firstEachTurn :: Bool
  }
  deriving (Eq, Ord, Show)
