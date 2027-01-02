{-# LANGUAGE Safe #-}

module Parun.Codec.RollModifier where

import qualified Parun.Codec.RerollReach as RerollReach
import qualified Parun.Codec.RollShift as RollShift
import qualified Parun.Codec.SwapSource as SwapSource
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.RollModifier as RollModifier

codec :: Codec.Codec RollModifier.RollModifier
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Reroll" RerollReach.codec RollModifier.Reroll (\x -> case x of RollModifier.Reroll y -> Just y; _ -> Nothing),
      Arm.payload "Shift" RollShift.codec RollModifier.Shift (\x -> case x of RollModifier.Shift y -> Just y; _ -> Nothing),
      Arm.payload "Swap" SwapSource.codec RollModifier.Swap (\x -> case x of RollModifier.Swap y -> Just y; _ -> Nothing)
    ]

tagOf :: RollModifier.RollModifier -> String
tagOf x = case x of
  RollModifier.Reroll {} -> "Reroll"
  RollModifier.Shift {} -> "Shift"
  RollModifier.Swap {} -> "Swap"
