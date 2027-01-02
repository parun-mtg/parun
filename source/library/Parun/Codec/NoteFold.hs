{-# LANGUAGE Safe #-}

module Parun.Codec.NoteFold where

import qualified Parun.Codec.Color as Color
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.NoteFold as NoteFold

codec :: Codec.Codec NoteFold.NoteFold
codec =
  Arm.keyed
    tagOf
    [ Arm.nullary "Total" NoteFold.Total,
      Arm.nullary "Highest" NoteFold.Highest,
      Arm.optionalPayload "Colors" (Common.set Color.codec) NoteFold.Colors (\x -> case x of NoteFold.Colors y -> Just y; _ -> Nothing)
    ]

tagOf :: NoteFold.NoteFold -> String
tagOf x = case x of
  NoteFold.Total {} -> "Total"
  NoteFold.Highest {} -> "Highest"
  NoteFold.Colors {} -> "Colors"
