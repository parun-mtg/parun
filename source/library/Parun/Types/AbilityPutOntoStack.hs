{-# LANGUAGE Safe #-}

module Parun.Types.AbilityPutOntoStack where

import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 603.3 / 707.10: an ability that was not activated was put onto the
-- stack: a triggered ability placed, or a copy of an ability.
data AbilityPutOntoStack = MkAbilityPutOntoStack
  { controller :: PlayerId.PlayerId,
    ability :: ObjectId.ObjectId,
    -- | Whether it is a triggered ability only its audience is shown (TriggeredAbilitySource.audience).
    concealed :: Bool
  }
  deriving (Eq, Ord, Show)
