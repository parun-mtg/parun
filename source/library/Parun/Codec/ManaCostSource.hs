{-# LANGUAGE Safe #-}

module Parun.Codec.ManaCostSource where

import qualified Parun.Codec.CostAmount as CostAmount
import qualified Parun.Codec.Hop as Hop
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.ManaCostSource as ManaCostSource

codec :: Codec.Codec ManaCostSource.ManaCostSource
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "OfObject" Hop.codec ManaCostSource.OfObject (\x -> case x of ManaCostSource.OfObject y -> Just y; _ -> Nothing),
      Arm.nullary "OfMovedCard" ManaCostSource.OfMovedCard,
      Arm.payload "Amount" CostAmount.codec ManaCostSource.Amount (\x -> case x of ManaCostSource.Amount y -> Just y; _ -> Nothing)
    ]

tagOf :: ManaCostSource.ManaCostSource -> String
tagOf x = case x of
  ManaCostSource.OfObject {} -> "OfObject"
  ManaCostSource.OfMovedCard -> "OfMovedCard"
  ManaCostSource.Amount {} -> "Amount"
