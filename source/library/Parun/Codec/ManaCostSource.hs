{-# LANGUAGE Safe #-}

module Parun.Codec.ManaCostSource where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CostAmount as CostAmount
import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.Hop as Hop
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.ManaCostSource as ManaCostSource

-- | The keyword codec is a PARAMETER; see Parun.Codec.Filter's header.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (ManaCostSource.ManaCostSource keyword)
codec keywordCodec =
  Arm.tagged
    tagOf
    [ Arm.payload "OfObject" Hop.codec ManaCostSource.OfObject (\x -> case x of ManaCostSource.OfObject y -> Just y; _ -> Nothing),
      Arm.nullary "OfMovedCard" ManaCostSource.OfMovedCard,
      Arm.payload "Amount" CostAmount.codec ManaCostSource.Amount (\x -> case x of ManaCostSource.Amount y -> Just y; _ -> Nothing),
      Arm.payload "PerCounterOnThis" (CounterKind.codec keywordCodec) ManaCostSource.PerCounterOnThis (\x -> case x of ManaCostSource.PerCounterOnThis y -> Just y; _ -> Nothing)
    ]

tagOf :: ManaCostSource.ManaCostSource keyword -> String
tagOf x = case x of
  ManaCostSource.OfObject {} -> "OfObject"
  ManaCostSource.OfMovedCard -> "OfMovedCard"
  ManaCostSource.Amount {} -> "Amount"
  ManaCostSource.PerCounterOnThis {} -> "PerCounterOnThis"
