{-# LANGUAGE Safe #-}

module Parun.Codec.ForbiddenPayment where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.ForbiddenPayment as ForbiddenPayment

codec :: Codec.Codec ForbiddenPayment.ForbiddenPayment
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "PayingLife" ForbiddenPayment.PayingLife,
      Arm.payload "Sacrificing" (Filter.codec Keyword.codec) ForbiddenPayment.Sacrificing (\x -> case x of ForbiddenPayment.Sacrificing y -> Just y; _ -> Nothing)
    ]

tagOf :: ForbiddenPayment.ForbiddenPayment -> String
tagOf x = case x of
  ForbiddenPayment.PayingLife -> "PayingLife"
  ForbiddenPayment.Sacrificing {} -> "Sacrificing"
