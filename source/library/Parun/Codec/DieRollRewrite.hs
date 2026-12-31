{-# LANGUAGE Safe #-}

module Parun.Codec.DieRollRewrite where

import qualified Parun.Codec.IgnoredRoll as IgnoredRoll
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.DieRollRewrite as DieRollRewrite

codec :: Codec.Codec DieRollRewrite.DieRollRewrite
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "ExtraIgnoring" IgnoredRoll.codec DieRollRewrite.ExtraIgnoring (\x -> case x of DieRollRewrite.ExtraIgnoring y -> Just y; _ -> Nothing),
      Arm.nullary "EachTwice" DieRollRewrite.EachTwice,
      Arm.nullary "FlipCoinInstead" DieRollRewrite.FlipCoinInstead
    ]

tagOf :: DieRollRewrite.DieRollRewrite -> String
tagOf x = case x of
  DieRollRewrite.ExtraIgnoring {} -> "ExtraIgnoring"
  DieRollRewrite.EachTwice -> "EachTwice"
  DieRollRewrite.FlipCoinInstead -> "FlipCoinInstead"
