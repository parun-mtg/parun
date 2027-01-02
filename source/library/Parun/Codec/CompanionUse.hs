{-# LANGUAGE Safe #-}

module Parun.Codec.CompanionUse where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.CompanionUse as CompanionUse

codec :: Codec.Codec CompanionUse.CompanionUse
codec = Arm.enum
