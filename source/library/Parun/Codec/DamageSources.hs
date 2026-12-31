{-# LANGUAGE Safe #-}

module Parun.Codec.DamageSources where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.SourceDealtDamage as SourceDealtDamage
import qualified Parun.Codec.WhichTurn as WhichTurn
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.DamageSources as DamageSources
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.WhichTurn as WhichTurn.Type

-- | A bare object keyed by the record's field names; an absent `by` admits any
-- source, and an absent `turn` is this one.
codec :: Codec.Codec DamageSources.DamageSources
codec =
  Fields.object $
    DamageSources.MkDamageSources
      <$> Fields.required "dealt" (SourceDealtDamage.codec Keyword.codec) DamageSources.dealt
      <*> Fields.defaulted "by" (Filter.Type.And []) (Filter.codec Keyword.codec) DamageSources.by
      <*> Fields.defaulted "turn" WhichTurn.Type.ThisTurn WhichTurn.codec DamageSources.turn
