{-# LANGUAGE Safe #-}

module Parun.Types.ExchangedZones where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.ZonePair as ZonePair

-- | Which zones an exchange of zones swaps the cards of.
data ExchangedZones
  = -- | CR 701.12d: two of the player's own zones.
    Own ZonePair.ZonePair
  | -- | The player's hand, library and graveyard, each with the one named player's, for the rest of the game.
    EachWith PlayerRef.PlayerRef
  deriving (Eq, Ord, Show)
