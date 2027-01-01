{-# LANGUAGE Safe #-}

module Parun.Codec.Playout where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.Playout as Playout

-- | Nullary tags, derived from the type by Arm.enum.
codec :: Codec.Codec Playout.Playout
codec = Arm.enum
