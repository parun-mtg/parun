{-# LANGUAGE Safe #-}

module Parun.Codec.BlockCompany where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.BlockCompany as BlockCompany

-- | Nullary tags, Parun.Codec.LoyaltyKind's shape.
codec :: Codec.Codec BlockCompany.BlockCompany
codec = Arm.enum
