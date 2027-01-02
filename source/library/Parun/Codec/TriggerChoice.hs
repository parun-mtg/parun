{-# LANGUAGE Safe #-}

module Parun.Codec.TriggerChoice where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.TriggerChoice as TriggerChoice

codec :: Codec.Codec TriggerChoice.TriggerChoice
codec = Arm.enum
