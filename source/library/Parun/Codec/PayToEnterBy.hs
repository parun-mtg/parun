{-# LANGUAGE Safe #-}

module Parun.Codec.PayToEnterBy where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.PayToEnterBy as PayToEnterBy

codec :: Codec.Codec PayToEnterBy.PayToEnterBy
codec = Arm.enum
