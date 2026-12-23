{-# LANGUAGE Safe #-}

module Parun.Codec.OwnPrice where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.OwnPrice as OwnPrice

codec :: Codec.Codec OwnPrice.OwnPrice
codec = Arm.enum
