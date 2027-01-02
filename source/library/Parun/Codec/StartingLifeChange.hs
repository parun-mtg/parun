{-# LANGUAGE Safe #-}

module Parun.Codec.StartingLifeChange where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.StartingLifeChange as StartingLifeChange

codec :: Codec.Codec StartingLifeChange.StartingLifeChange
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "IncreasedBy" Common.natural StartingLifeChange.IncreasedBy (\(StartingLifeChange.IncreasedBy n) -> Just n)
    ]

-- | Total, which is what makes a new constructor an error here rather than a
-- silent @{}@ -- 'Arm.tagged' says why it takes this beside the arm list.
tagOf :: StartingLifeChange.StartingLifeChange -> String
tagOf x = case x of
  StartingLifeChange.IncreasedBy _ -> "IncreasedBy"
