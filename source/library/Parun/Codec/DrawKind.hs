{-# LANGUAGE Safe #-}

module Parun.Codec.DrawKind where

import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.DrawKind as DrawKind

codec :: Codec.Codec DrawKind.DrawKind
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "TurnBased" PlayerId.codec DrawKind.TurnBased (\x -> case x of DrawKind.TurnBased y -> Just y; _ -> Nothing),
      Arm.nullary "OpeningHand" DrawKind.OpeningHand,
      Arm.nullary "Other" DrawKind.Other
    ]

tagOf :: DrawKind.DrawKind -> String
tagOf x = case x of
  DrawKind.TurnBased {} -> "TurnBased"
  DrawKind.OpeningHand -> "OpeningHand"
  DrawKind.Other -> "Other"
