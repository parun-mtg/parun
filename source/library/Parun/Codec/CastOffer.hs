{-# LANGUAGE Safe #-}

module Parun.Codec.CastOffer where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.InsteadCost as InsteadCost
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ManaCost as ManaCost
import qualified Parun.Codec.ManaSpending as ManaSpending
import qualified Parun.Codec.ManaValuePayment as ManaValuePayment
import qualified Parun.Codec.TurnUpEvent as TurnUpEvent
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.ManaSpending as ManaSpending.Type

codec :: Codec.Codec CastOffer.CastOffer
codec =
  Fields.object $
    CastOffer.MkCastOffer
      <$> Fields.defaulted "transformed" False Common.boolean CastOffer.transformed
      <*> Fields.defaulted "withoutPayingManaCost" False Common.boolean CastOffer.withoutPayingManaCost
      <*> Fields.defaulted "payingInstead" Nothing (Common.maybe InsteadCost.codec) CastOffer.payingInstead
      <*> Fields.defaulted "payingManaValue" Nothing (Common.maybe ManaValuePayment.codec) CastOffer.payingManaValue
      <*> Fields.defaulted "spending" ManaSpending.Type.AsProduced ManaSpending.codec CastOffer.spending
      <*> Fields.defaulted "restriction" Nothing (Common.maybe (Filter.codec Keyword.codec)) CastOffer.restriction
      <*> Fields.defaulted "offeredBy" Nothing (Common.maybe Keyword.codec) CastOffer.offeredBy
      <*> Fields.defaulted "faceDown" Nothing (Common.maybe (Common.set TurnUpEvent.codec)) CastOffer.faceDown
      <*> Fields.defaulted "payableFromSpent" False Common.boolean CastOffer.payableFromSpent
      <*> Fields.defaulted "reduction" 0 Common.natural CastOffer.reduction
      <*> Fields.defaulted "additionalMana" Nothing (Common.maybe ManaCost.codec) CastOffer.additionalMana
      <*> Fields.defaulted "x" Nothing (Common.maybe Common.natural) CastOffer.x
      <*> Fields.defaulted "additionalModes" 0 Common.natural CastOffer.additionalModes
      <*> Fields.defaulted "withoutExtraTurns" False Common.boolean CastOffer.withoutExtraTurns

-- | The value the codec elides entirely: an offer that transforms nothing,
-- applies no alternative cost, widens no payment and narrows no half is an
-- ordinary cast of the card (CR 712.8's default face, CR 601.2b's own
-- candidates, CR 118.14 unsaid, CR 709.3a's halves all offered, and no keyword
-- ability behind the cost, and nothing taken off it or added to it, and no extra turn withheld).
defaultValue :: CastOffer.CastOffer
defaultValue =
  CastOffer.MkCastOffer
    { CastOffer.transformed = False,
      CastOffer.withoutPayingManaCost = False,
      CastOffer.payingInstead = Nothing,
      CastOffer.payingManaValue = Nothing,
      CastOffer.spending = ManaSpending.Type.AsProduced,
      CastOffer.restriction = Nothing,
      CastOffer.offeredBy = Nothing,
      CastOffer.faceDown = Nothing,
      CastOffer.payableFromSpent = False,
      CastOffer.reduction = 0,
      CastOffer.additionalMana = Nothing,
      CastOffer.x = Nothing,
      CastOffer.additionalModes = 0,
      CastOffer.withoutExtraTurns = False
    }
