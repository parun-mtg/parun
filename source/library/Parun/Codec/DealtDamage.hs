{-# LANGUAGE Safe #-}

module Parun.Codec.DealtDamage where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CardType as CardType
import qualified Parun.Codec.DamageKind as DamageKind
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.DealtDamage as DealtDamage

-- | A bare object keyed by the record's field names, the recipient written with
-- whichever codec its parameter takes. `kind` and `by` are 'Fields.defaulted', so
-- a card watching any damage writes only `recipient`.
codec :: (Typeable.Typeable recipient) => Codec.Codec recipient -> Codec.Codec (DealtDamage.DealtDamage recipient)
codec = Fields.object . fields

-- | The keys alone, which Parun.Codec.DamageTally writes into its own object.
fields :: Codec.Codec recipient -> Fields.Fields (DealtDamage.DealtDamage recipient) (DealtDamage.DealtDamage recipient)
fields recipientCodec =
  DealtDamage.MkDealtDamage
    <$> Fields.required "recipient" recipientCodec DealtDamage.recipient
    <*> Fields.defaulted "kind" Nothing (Common.maybe DamageKind.codec) DealtDamage.kind
    <*> Fields.defaulted "by" Nothing (Common.maybe CardType.codec) DealtDamage.by
