{-# LANGUAGE Safe #-}

module Parun.Codec.SearchMethod where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.SearchMethod as SearchMethod

-- | Nullary tags, derived from the type by Arm.enum.
codec :: Codec.Codec SearchMethod.SearchMethod
codec = Arm.enum
