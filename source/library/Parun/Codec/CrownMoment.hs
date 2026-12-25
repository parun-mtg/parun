{-# LANGUAGE Safe #-}

module Parun.Codec.CrownMoment where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.CrownMoment as CrownMoment

codec :: Codec.Codec CrownMoment.CrownMoment
codec = Arm.enum
