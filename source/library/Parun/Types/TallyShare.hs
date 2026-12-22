{-# LANGUAGE Safe #-}

module Parun.Types.TallyShare where

import qualified Data.Set as Set
import qualified Parun.Types.CardType as CardType

-- | What one object brings to the Parun.Types.CardTally of the group exiled
-- with it (Parun.Engine.Filter.shareTotal).
data TallyShare
  = -- | A number the total adds (CR 202.3, 202.1).
    Amount Integer
  | -- | Card types the total counts once each, however many hold them (CR
    -- 205.2a).
    Holds (Set.Set CardType.CardType)
  deriving (Eq, Ord, Show)
