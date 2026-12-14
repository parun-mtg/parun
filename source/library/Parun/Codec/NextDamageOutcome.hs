{-# LANGUAGE Safe #-}

module Parun.Codec.NextDamageOutcome where

import qualified Parun.Codec.Rounding as Rounding
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.NextDamageOutcome as NextDamageOutcome

-- | Tagged, Parun.Codec.DamageRewrite's shape: @PreventedAllBut@ carries what
-- survives, @PreventedHalf@ its rounding,
-- @Multiplied@ its multiplier.
codec :: Codec.Codec NextDamageOutcome.NextDamageOutcome
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "Prevented" NextDamageOutcome.Prevented,
      Arm.payload "PreventedAllBut" Common.natural NextDamageOutcome.PreventedAllBut (\x -> case x of NextDamageOutcome.PreventedAllBut y -> Just y; _ -> Nothing),
      Arm.payload "PreventedHalf" Rounding.codec NextDamageOutcome.PreventedHalf (\x -> case x of NextDamageOutcome.PreventedHalf y -> Just y; _ -> Nothing),
      Arm.nullary "AlsoToSourceController" NextDamageOutcome.AlsoToSourceController,
      Arm.payload "Multiplied" Common.natural NextDamageOutcome.Multiplied (\x -> case x of NextDamageOutcome.Multiplied y -> Just y; _ -> Nothing)
    ]

tagOf :: NextDamageOutcome.NextDamageOutcome -> String
tagOf x = case x of
  NextDamageOutcome.Prevented -> "Prevented"
  NextDamageOutcome.PreventedAllBut {} -> "PreventedAllBut"
  NextDamageOutcome.PreventedHalf {} -> "PreventedHalf"
  NextDamageOutcome.AlsoToSourceController -> "AlsoToSourceController"
  NextDamageOutcome.Multiplied {} -> "Multiplied"
