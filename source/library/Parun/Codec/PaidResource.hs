{-# LANGUAGE Safe #-}

module Parun.Codec.PaidResource where

import qualified Parun.Codec.Color as Color
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.PaidResource as PaidResource

-- | Tagged; @Mana@'s @value@ is its colour, absent for generic mana.
codec :: Codec.Codec PaidResource.PaidResource
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "Energy" PaidResource.Energy,
      Arm.nullary "Life" PaidResource.Life,
      Arm.optionalPayload "Mana" Color.codec PaidResource.Mana (\x -> case x of PaidResource.Mana color -> Just color; _ -> Nothing)
    ]

tagOf :: PaidResource.PaidResource -> String
tagOf x = case x of
  PaidResource.Energy -> "Energy"
  PaidResource.Life -> "Life"
  PaidResource.Mana _ -> "Mana"
