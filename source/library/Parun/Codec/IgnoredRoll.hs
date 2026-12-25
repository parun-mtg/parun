{-# LANGUAGE Safe #-}

module Parun.Codec.IgnoredRoll where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.IgnoredRoll as IgnoredRoll

codec :: Codec.Codec IgnoredRoll.IgnoredRoll
codec = Arm.enum
