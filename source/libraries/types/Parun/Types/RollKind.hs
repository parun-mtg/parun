{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.RollKind where

import qualified Data.Data as Data

-- | Which die rolls a Parun.Types.RollTrigger watches.
data RollKind
  = -- | CR 706.2: any die roll, each die once (Night Shift of the Living Dead).
    AnyRoll
  | -- | CR 701.52a: a roll to visit Attractions ("Lifetime" Pass Holder).
    ToVisit
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
