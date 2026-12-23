{-# LANGUAGE Safe #-}

module Parun.Codec.ExtraTurnPlacement where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.ExtraTurnPlacement as ExtraTurnPlacement

-- | Nullary tags, Parun.Codec.AbilityKind's shape and for its reason.
codec :: Codec.Codec ExtraTurnPlacement.ExtraTurnPlacement
codec = Arm.enum
