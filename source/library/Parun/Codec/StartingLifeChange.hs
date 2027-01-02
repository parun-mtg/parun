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
    [ Arm.payload "IncreasedBy" Common.natural StartingLifeChange.IncreasedBy (\x -> case x of StartingLifeChange.IncreasedBy n -> Just n; _ -> Nothing),
      Arm.payload "SetTo" Common.natural StartingLifeChange.SetTo (\x -> case x of StartingLifeChange.SetTo n -> Just n; _ -> Nothing)
    ]

-- | Total, which is what makes a new constructor an error here rather than a
-- silent @{}@ -- 'Arm.tagged' says why it takes this beside the arm list.
tagOf :: StartingLifeChange.StartingLifeChange -> String
tagOf x = case x of
  StartingLifeChange.IncreasedBy _ -> "IncreasedBy"
  StartingLifeChange.SetTo _ -> "SetTo"
