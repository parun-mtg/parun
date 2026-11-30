{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.PhaseGrant where

import qualified Data.Data as Data

-- | Whom an effect adding a phase says gets it.
data PhaseGrant
  = -- | The turn gets it ("there is an additional combat phase").
    ThereIs
  | -- | CR 500.10a: its controller gets it ("you get"), so it adds nothing on
    -- another player's turn.
    YouGet
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
