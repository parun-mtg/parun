{-# LANGUAGE Safe #-}

module Parun.Codec.ManaAddition where

import qualified Parun.Codec.ManaProduction as ManaProduction
import qualified Parun.Codec.ManaRestriction as ManaRestriction
import qualified Parun.Codec.ManaRetention as ManaRetention
import qualified Parun.Codec.ManaRider as ManaRider
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.WhenSpent as WhenSpent
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity

-- | CR 109.5's "you", the recipient a card that names nobody means.
defaultPlayer :: PlayerRef.PlayerRef
defaultPlayer = PlayerRef.Relative PlayerRelation.You

-- | A bare object keyed by the record's field names.
--
-- Each optional key's default is what a card saying nothing means: @player@ is
-- CR 109.5's "you", @retention@ is Ordinary (CR 106.4), @count@ is @Literal 1@,
-- @restriction@, @rider@ and @whenSpent@ (CR 106.6's three shapes, independent
-- of one another) are Nothing, and @choosesColor@ is False.
codec :: Codec.Codec ManaAddition.ManaAddition
codec =
  Fields.object $
    ManaAddition.MkManaAddition
      <$> Fields.defaulted "player" defaultPlayer PlayerRef.codec ManaAddition.player
      <*> Fields.required "production" ManaProduction.codec ManaAddition.production
      <*> Fields.defaulted "count" (Quantity.Literal 1) Quantity.codec ManaAddition.count
      <*> Fields.defaulted "retention" ManaRetention.Ordinary ManaRetention.codec ManaAddition.retention
      <*> Fields.defaulted "restriction" Nothing (Common.maybe ManaRestriction.codec) ManaAddition.restriction
      <*> Fields.defaulted "rider" Nothing (Common.maybe ManaRider.codec) ManaAddition.rider
      <*> Fields.defaulted "whenSpent" Nothing (Common.maybe WhenSpent.codec) ManaAddition.whenSpent
      <*> Fields.defaulted "choosesColor" False Common.boolean ManaAddition.choosesColor
