{-# LANGUAGE Safe #-}

module Parun.Codec.Untargetable where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.Untargetable as Untargetable

codec :: Codec.Codec Untargetable.Untargetable
codec = Arm.enum
