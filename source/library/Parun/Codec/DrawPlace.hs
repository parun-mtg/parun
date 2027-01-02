{-# LANGUAGE Safe #-}

module Parun.Codec.DrawPlace where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.DrawPlace as DrawPlace

-- | Nullary tags, derived from the type by Arm.enum.
codec :: Codec.Codec DrawPlace.DrawPlace
codec = Arm.enum
