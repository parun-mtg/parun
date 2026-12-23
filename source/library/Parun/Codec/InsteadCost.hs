{-# LANGUAGE Safe #-}

module Parun.Codec.InsteadCost where

import qualified Parun.Codec.Cost as Cost
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ManaCost as ManaCost
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.InsteadCost as InsteadCost

codec :: Codec.Codec InsteadCost.InsteadCost
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Stated" (Cost.codec Keyword.codec) InsteadCost.Stated (\x -> case x of InsteadCost.Stated y -> Just y; _ -> Nothing),
      Arm.payload "ManaCostReducedBy" ManaCost.codec InsteadCost.ManaCostReducedBy (\x -> case x of InsteadCost.ManaCostReducedBy y -> Just y; _ -> Nothing),
      Arm.nullary "SuspendCost" InsteadCost.SuspendCost
    ]

tagOf :: InsteadCost.InsteadCost -> String
tagOf x = case x of
  InsteadCost.Stated {} -> "Stated"
  InsteadCost.ManaCostReducedBy {} -> "ManaCostReducedBy"
  InsteadCost.SuspendCost -> "SuspendCost"
