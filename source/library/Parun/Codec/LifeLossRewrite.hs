{-# LANGUAGE Safe #-}

module Parun.Codec.LifeLossRewrite where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.DamageRewrite as DamageRewrite
import qualified Parun.Codec.Scaling as Scaling
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.LifeLossRewrite as LifeLossRewrite

codec ::
  (Typeable.Typeable effect, Eq effect) =>
  Codec.Codec effect ->
  Codec.Codec (LifeLossRewrite.LifeLossRewrite effect)
codec effectCodec =
  Arm.tagged
    tagOf
    [ Arm.payload "LeaveAtLeast" Common.natural LifeLossRewrite.LeaveAtLeast (\x -> case x of LifeLossRewrite.LeaveAtLeast y -> Just y; _ -> Nothing),
      Arm.payload "Scaled" Scaling.codec LifeLossRewrite.Scaled (\x -> case x of LifeLossRewrite.Scaled y -> Just y; _ -> Nothing),
      Arm.nullary "ExileFromTopOfYourLibrary" LifeLossRewrite.ExileFromTopOfYourLibrary,
      Arm.nullary "GainInstead" LifeLossRewrite.GainInstead,
      Arm.payload "TransformSourceOrLose" Common.natural LifeLossRewrite.TransformSourceOrLose (\x -> case x of LifeLossRewrite.TransformSourceOrLose y -> Just y; _ -> Nothing),
      Arm.payload "RunEffects" (DamageRewrite.runEffects effectCodec) (uncurry LifeLossRewrite.RunEffects) (\x -> case x of LifeLossRewrite.RunEffects y z -> Just (y, z); _ -> Nothing)
    ]

tagOf :: LifeLossRewrite.LifeLossRewrite effect -> String
tagOf x = case x of
  LifeLossRewrite.LeaveAtLeast {} -> "LeaveAtLeast"
  LifeLossRewrite.Scaled {} -> "Scaled"
  LifeLossRewrite.ExileFromTopOfYourLibrary {} -> "ExileFromTopOfYourLibrary"
  LifeLossRewrite.GainInstead {} -> "GainInstead"
  LifeLossRewrite.TransformSourceOrLose {} -> "TransformSourceOrLose"
  LifeLossRewrite.RunEffects {} -> "RunEffects"
