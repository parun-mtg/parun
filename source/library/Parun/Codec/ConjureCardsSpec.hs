{-# LANGUAGE Safe #-}

module Parun.Codec.ConjureCardsSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ConjureCards as ConjureCards
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ConjureCards as ConjureCards
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FromReference as FromReference
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName

-- | The @card@ parameter is instantiated at 'Text.Text', 'Parun.Codec.ConjureSpec''s
-- reason: this codec reaches it only through the supplied codec.
codec :: Codec.Codec (ConjureCards.ConjureCards Text.Text)
codec = ConjureCards.codec Common.text

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ConjureCards" $ do
  Spec.it s "Written" $
    CommonSpec.assertCodec
      s
      codec
      (ConjureCards.Written (Text.pack "Ornithopter" :| []))
      " {\"type\":\"Written\",\"value\":[\"Ornithopter\"]} "
  Spec.it s "Duplicate" $
    CommonSpec.assertCodec
      s
      codec
      (ConjureCards.Duplicate (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))
      " {\"type\":\"Duplicate\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
  Spec.it s "Reference" $
    CommonSpec.assertCodec
      s
      codec
      (ConjureCards.Reference (FromReference.MkFromReference (Filter.HasCardType CardType.Creature) Nothing))
      " {\"type\":\"Reference\",\"value\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s codec
