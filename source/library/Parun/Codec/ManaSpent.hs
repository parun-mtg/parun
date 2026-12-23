{-# LANGUAGE Safe #-}

module Parun.Codec.ManaSpent where

import qualified Parun.Codec.ColorWording as ColorWording
import qualified Parun.Codec.CostPortion as CostPortion
import qualified Parun.Codec.ManaType as ManaType
import qualified Parun.Codec.ProductionTag as ProductionTag
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ColorWording as ColorWording.Type
import qualified Parun.Types.CostPortion as CostPortion.Type
import qualified Parun.Types.ManaSpent as ManaSpent
import qualified Parun.Types.ManaType as ManaType.Type

codec :: Codec.Codec ManaSpent.ManaSpent
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "Total" ManaSpent.Total,
      Arm.payload "OfType" ofTypeCodec (\(x, y, z) -> ManaSpent.OfType x y z) (\x -> case x of ManaSpent.OfType y z wording -> Just (y, z, wording); _ -> Nothing),
      Arm.nullary "Colors" ManaSpent.Colors,
      Arm.payload "Tagged" ProductionTag.codec ManaSpent.Tagged (\x -> case x of ManaSpent.Tagged y -> Just y; _ -> Nothing)
    ]

-- OfType's payload: which type of mana, spent on which portion of the cost, and how
-- the card states it.
ofTypeCodec :: Codec.Codec (ManaType.Type.ManaType, CostPortion.Type.CostPortion, ColorWording.Type.ColorWording)
ofTypeCodec =
  Fields.object $
    (,,)
      <$> Fields.required "manaType" ManaType.codec (\(x, _, _) -> x)
      <*> Fields.required "portion" CostPortion.codec (\(_, x, _) -> x)
      <*> Fields.defaulted "wording" ColorWording.Type.Unwritten ColorWording.codec (\(_, _, x) -> x)

tagOf :: ManaSpent.ManaSpent -> String
tagOf x = case x of
  ManaSpent.Total {} -> "Total"
  ManaSpent.OfType {} -> "OfType"
  ManaSpent.Colors {} -> "Colors"
  ManaSpent.Tagged {} -> "Tagged"
