{-# LANGUAGE Safe #-}

module Parun.Codec.PairedAction where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.PairedAction as PairedAction

codec :: Codec.Codec PairedAction.PairedAction
codec = Arm.enum
