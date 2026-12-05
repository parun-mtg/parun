{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.CreateCopy where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CopyException as CopyException
import qualified Parun.Codec.CopyOriginal as CopyOriginal
import qualified Parun.Codec.EntryRiders as EntryRiders
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CreateCopy as CreateCopy
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | The count is ELIDED when it is one, so every card that mints a single copy
-- writes the original alone. Previously that was two whole payload SHAPES -- a bare
-- ObjectRef or a [quantity, ref] array -- told apart by JSON type; as a
-- defaulted key there is one shape with an optional field (#1305).
--
-- 'Fields.defaulted' takes the default once, where the old pair held it twice:
-- the encoder's @q == Quantity.Literal 1@ guard and the decoder's fallback had
-- to agree, or a round trip stopped being the identity.
--
-- The riders are elided the same way and for Create's reason: CR 110.5b's
-- default is no riders at all, which is every copy token in the pool but
-- Littjara Mirrorlake's. So are the CR 707.9 exceptions, and for AsCopy's
-- reason: the "except ..." clause is absent from most printings.
codec :: (Typeable.Typeable card, Typeable.Typeable ability, Eq ability) => Codec.Codec card -> Codec.Codec ability -> Codec.Codec (CreateCopy.CreateCopy card ability)
codec cardCodec abilityCodec = Fields.object $ do
  quantity <- Fields.defaulted "quantity" CreateCopy.defaultQuantity Quantity.codec CreateCopy.quantity
  original <- Fields.required "original" (CopyOriginal.codec cardCodec) CreateCopy.original
  riders <- Fields.defaulted "riders" EntryRiders.defaultValue (EntryRiders.codec abilityCodec) CreateCopy.riders
  slot <- Fields.defaulted "slot" Nothing (Common.maybe SlotName.codec) CreateCopy.slot
  exceptions <- Fields.defaulted "exceptions" [] (Common.list (CopyException.codec abilityCodec)) CreateCopy.exceptions
  creator <- Fields.defaulted "creator" (PlayerRef.Relative PlayerRelation.You) PlayerRef.codec CreateCopy.creator
  linked <- Fields.defaulted "linked" False Common.boolean CreateCopy.linked
  linkExiled <- Fields.defaulted "linkExiled" Nothing (Common.maybe SlotName.codec) CreateCopy.linkExiled
  pure
    CreateCopy.MkCreateCopy
      { CreateCopy.quantity = quantity,
        CreateCopy.original = original,
        CreateCopy.riders = riders,
        CreateCopy.slot = slot,
        CreateCopy.exceptions = exceptions,
        CreateCopy.creator = creator,
        CreateCopy.linked = linked,
        CreateCopy.linkExiled = linkExiled
      }
