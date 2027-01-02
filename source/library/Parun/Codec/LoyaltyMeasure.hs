{-# LANGUAGE Safe #-}

module Parun.Codec.LoyaltyMeasure where

import qualified Parun.Codec.CountedLoyalty as CountedLoyalty
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.LoyaltyMeasure as LoyaltyMeasure

codec :: Codec.Codec LoyaltyMeasure.LoyaltyMeasure
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "Toughness" LoyaltyMeasure.Toughness,
      Arm.payload "Permanents" CountedLoyalty.codec LoyaltyMeasure.Permanents (\x -> case x of LoyaltyMeasure.Permanents y -> Just y; LoyaltyMeasure.Toughness -> Nothing)
    ]

tagOf :: LoyaltyMeasure.LoyaltyMeasure -> String
tagOf x = case x of
  LoyaltyMeasure.Toughness {} -> "Toughness"
  LoyaltyMeasure.Permanents {} -> "Permanents"
