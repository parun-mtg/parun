{-# LANGUAGE Safe #-}

module Parun.Codec.OptionList where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.OptionList as OptionList

codec :: Codec.Codec OptionList.OptionList
codec = Arm.enum
