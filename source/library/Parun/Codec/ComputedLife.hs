{-# LANGUAGE Safe #-}

module Parun.Codec.ComputedLife where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.LifePerCounter as LifePerCounter
import qualified Parun.Codec.Rounding as Rounding
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.ComputedLife as ComputedLife

-- | The keyword codec is a PARAMETER; see Parun.Codec.Filter's header.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (ComputedLife.ComputedLife keyword)
codec keywordCodec =
  Arm.tagged
    tagOf
    [ Arm.payload "HalfLife" Rounding.codec ComputedLife.HalfLife (\x -> case x of ComputedLife.HalfLife y -> Just y; _ -> Nothing),
      Arm.nullary "CommanderColorCount" ComputedLife.CommanderColorCount,
      Arm.nullary "CardsInHand" ComputedLife.CardsInHand,
      Arm.payload "PerCounterOnThis" (LifePerCounter.codec keywordCodec) ComputedLife.PerCounterOnThis (\x -> case x of ComputedLife.PerCounterOnThis y -> Just y; _ -> Nothing)
    ]

tagOf :: ComputedLife.ComputedLife keyword -> String
tagOf x = case x of
  ComputedLife.HalfLife {} -> "HalfLife"
  ComputedLife.CommanderColorCount {} -> "CommanderColorCount"
  ComputedLife.CardsInHand {} -> "CardsInHand"
  ComputedLife.PerCounterOnThis {} -> "PerCounterOnThis"
