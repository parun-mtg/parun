{-# LANGUAGE Safe #-}

module Parun.Codec.ActedCards where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.ActedCards as ActedCards

codec :: Codec.Codec ActedCards.ActedCards
codec = Arm.enum
