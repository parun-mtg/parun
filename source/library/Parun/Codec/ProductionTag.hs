{-# LANGUAGE Safe #-}

module Parun.Codec.ProductionTag where

import qualified Parun.Codec.CardType as CardType
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.Codec.Supertype as Supertype
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.ProductionTag as ProductionTag

codec :: Codec.Codec ProductionTag.ProductionTag
codec =
  Arm.keyed
    tagOf
    [ Arm.payload "Supertype" Supertype.codec ProductionTag.Supertype (\x -> case x of ProductionTag.Supertype y -> Just y; _ -> Nothing),
      Arm.payload "Subtype" Subtype.codec ProductionTag.Subtype (\x -> case x of ProductionTag.Subtype y -> Just y; _ -> Nothing),
      Arm.payload "CardType" CardType.codec ProductionTag.CardType (\x -> case x of ProductionTag.CardType y -> Just y; _ -> Nothing),
      Arm.nullary "Rainbow" ProductionTag.Rainbow,
      Arm.nullary "CostLife" ProductionTag.CostLife
    ]

tagOf :: ProductionTag.ProductionTag -> String
tagOf x = case x of
  ProductionTag.Supertype {} -> "Supertype"
  ProductionTag.Subtype {} -> "Subtype"
  ProductionTag.CardType {} -> "CardType"
  ProductionTag.Rainbow {} -> "Rainbow"
  ProductionTag.CostLife {} -> "CostLife"
