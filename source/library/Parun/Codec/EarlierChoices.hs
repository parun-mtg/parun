{-# LANGUAGE Safe #-}

module Parun.Codec.EarlierChoices where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.EarlierChoices as EarlierChoices

codec :: Codec.Codec EarlierChoices.EarlierChoices
codec = Arm.enum
