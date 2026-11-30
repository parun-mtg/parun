{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.CastsCounted where

import qualified Data.Data as Data
import qualified Parun.Types.EventGroup as EventGroup

-- | CR 601.2i: which of this turn's casts a CR 601.3 cast limit counts.
data CastsCounted
  = -- | Every cast this turn (Rule of Law's "each turn").
    EachTurn
  | -- | The casts after the effect began (Irencrag Feat's "one more").
    FromNow
  | -- | The casts logged in this event group or later: FromNow as baked.
    Since EventGroup.EventGroup
  deriving (Data.Data, Eq, Ord, Show)
