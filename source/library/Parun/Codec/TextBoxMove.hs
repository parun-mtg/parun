{-# LANGUAGE Safe #-}

module Parun.Codec.TextBoxMove where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.TextBoxMove as TextBoxMove

codec :: Codec.Codec TextBoxMove.TextBoxMove
codec = Arm.enum
