{-# LANGUAGE Safe #-}

module Parun.Codec.TargetSlot where

import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified Parun.Codec.DivisionBound as DivisionBound
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.IllegalTarget as IllegalTarget
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.PlayerSlot as PlayerSlot
import qualified Parun.Codec.Pool as Pool
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.SlotChooser as SlotChooser
import qualified Parun.Codec.SlotCount as SlotCount
import qualified Parun.Codec.TargetSelection as TargetSelection
import qualified Parun.Codec.Together as Together
import qualified Parun.Codec.TotalCap as TotalCap
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.DivisionBound as DivisionBound.Type
import qualified Parun.Types.IllegalTarget as IllegalTarget.Type
import qualified Parun.Types.SlotCount as SlotCount
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TargetCount as TargetCount
import qualified Parun.Types.TargetSelection as TargetSelection.Type
import qualified Parun.Types.TargetSlot as TargetSlot

-- | Every key but @pool@ is omitted at its default, so an ordinary "target
-- creature" spends none of them. The printed "another" is a Not IsSource
-- conjunct inside the filter, not a key of its own (#163).
--
-- Unprinted, and refused: several targets a random player controls, which
-- would need that one player kept between the draws, and "up to" a total
-- divided at random, which would need the part handed out drawn too.
codec :: Codec.Codec TargetSlot.TargetSlot
codec =
  Fields.objectWith check $
    TargetSlot.MkTargetSlot
      <$> Fields.required "pool" Pool.codec TargetSlot.pool
      <*> Fields.defaulted "filter" Nothing (Common.maybe (Filter.codec Keyword.codec)) TargetSlot.filter
      <*> Fields.defaulted "count" (SlotCount.Printed TargetCount.one) SlotCount.codec TargetSlot.count
      <*> Fields.defaulted "amount" Nothing (Common.maybe Quantity.codec) TargetSlot.amount
      <*> Fields.defaulted "chooser" Nothing (Common.maybe SlotChooser.codec) TargetSlot.chooser
      <*> Fields.defaulted "perPlayer" Nothing (Common.maybe PlayerSlot.codec) TargetSlot.perPlayer
      <*> Fields.defaulted "divided" Nothing (Common.maybe Quantity.codec) TargetSlot.divided
      <*> Fields.defaulted "dividedBound" DivisionBound.Type.Exactly DivisionBound.codec TargetSlot.dividedBound
      <*> Fields.defaulted "together" Nothing (Common.maybe Together.codec) TargetSlot.together
      <*> Fields.defaulted "total" Nothing (Common.maybe TotalCap.codec) TargetSlot.total
      <*> Fields.defaulted "asCast" Nothing (Common.maybe (Filter.codec Keyword.codec)) TargetSlot.asCast
      <*> Fields.defaulted "selection" TargetSelection.Type.ByChoice TargetSelection.codec TargetSlot.selection
      <*> Fields.defaulted "illegal" IllegalTarget.Type.Removes IllegalTarget.codec TargetSlot.illegal

-- | The random selections `codec` refuses.
check :: TargetSlot.TargetSlot -> Either Text.Text TargetSlot.TargetSlot
check slot = case TargetSlot.selection slot of
  TargetSelection.Type.OfRandomController
    | TargetSlot.count slot /= SlotCount.Printed TargetCount.one -> Left (Text.pack "TargetSlot: OfRandomController draws one target")
  TargetSelection.Type.WithNumberAtRandom
    | TargetSlot.dividedBound slot /= DivisionBound.Type.Exactly -> Left (Text.pack "TargetSlot: WithNumberAtRandom divides the whole total")
  _ -> Right slot

-- | A slot-keyed map as a JSON object keyed by the slot name.
codecMap :: Codec.Codec (Map.Map SlotName.SlotName TargetSlot.TargetSlot)
codecMap = Common.textMap SlotName.unwrap (Right . SlotName.MkSlotName) codec
