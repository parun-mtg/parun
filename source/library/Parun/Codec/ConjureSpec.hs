{-# LANGUAGE Safe #-}

module Parun.Codec.ConjureSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Conjure as Conjure
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.Conjure as Conjure
import qualified Parun.Types.ConjureCards as ConjureCards
import qualified Parun.Types.ConjureDestination as ConjureDestination
import qualified Parun.Types.ConjurePart as ConjurePart
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The @card@ parameter is instantiated at 'Text.Text': this codec reaches it
-- only through the supplied codec, so any type proves the shape.
codec :: Codec.Codec (Conjure.Conjure Text.Text)
codec = Conjure.codec Common.text

-- | CR 109.5's "you", the conjurer the codec elides.
you :: PlayerRef.PlayerRef
you = PlayerRef.Relative PlayerRelation.You

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Conjure" $ do
  -- The count elided at one, which is what "conjure a card named Ornithopter"
  -- prints.
  Spec.it s "MkConjure" $
    CommonSpec.assertCodec
      s
      codec
      ( Conjure.MkConjure
          { Conjure.quantity = Conjure.defaultQuantity,
            Conjure.cards = ConjureCards.Written (Text.pack "Ornithopter" :| []),
            Conjure.selection = Conjure.defaultSelection,
            Conjure.drafted = False,
            Conjure.destination = ConjureDestination.Hand,
            Conjure.slot = Nothing,
            Conjure.conjurer = you,
            Conjure.owner = Nothing,
            Conjure.also = []
          }
      )
      " {\"cards\":{\"type\":\"Written\",\"value\":[\"Ornithopter\"]},\"destination\":{\"type\":\"Hand\"}} "
  -- The other form: a stated count, which has to survive the elision guard, and
  -- the destination arm that is not the default-looking one.
  Spec.it s "MkConjure with a stated count" $
    CommonSpec.assertCodec
      s
      codec
      ( Conjure.MkConjure
          { Conjure.quantity = Quantity.Literal 4,
            Conjure.cards = ConjureCards.Written (Text.pack "Lightning Bolt" :| []),
            Conjure.selection = Conjure.defaultSelection,
            Conjure.drafted = False,
            Conjure.destination = ConjureDestination.Library Nothing,
            Conjure.slot = Nothing,
            Conjure.conjurer = you,
            Conjure.owner = Nothing,
            Conjure.also = []
          }
      )
      " {\"quantity\":{\"type\":\"Literal\",\"value\":4},\"cards\":{\"type\":\"Written\",\"value\":[\"Lightning Bolt\"]},\"destination\":{\"type\":\"Library\"}} "
  -- A printed spellbook: two candidates in the list, which is the only shape
  -- that tells this key from the singular one it replaced.
  Spec.it s "MkConjure over a printed spellbook" $
    CommonSpec.assertCodec
      s
      codec
      ( Conjure.MkConjure
          { Conjure.quantity = Conjure.defaultQuantity,
            Conjure.cards = ConjureCards.Written (Text.pack "Ponder" :| [Text.pack "Dark Ritual"]),
            Conjure.selection = Conjure.defaultSelection,
            Conjure.drafted = False,
            Conjure.destination = ConjureDestination.Hand,
            Conjure.slot = Nothing,
            Conjure.conjurer = you,
            Conjure.owner = Nothing,
            Conjure.also = []
          }
      )
      " {\"cards\":{\"type\":\"Written\",\"value\":[\"Ponder\",\"Dark Ritual\"]},\"destination\":{\"type\":\"Hand\"}} "
  -- The chosen half of the spellbook shape, and the only value of the selection
  -- key that survives the elision guard.
  Spec.it s "MkConjure over a spellbook picked by choice" $
    CommonSpec.assertCodec
      s
      codec
      ( Conjure.MkConjure
          { Conjure.quantity = Conjure.defaultQuantity,
            Conjure.cards = ConjureCards.Written (Text.pack "Ponder" :| [Text.pack "Dark Ritual"]),
            Conjure.selection = CardSelection.ByChoice,
            Conjure.drafted = False,
            Conjure.destination = ConjureDestination.Hand,
            Conjure.slot = Nothing,
            Conjure.conjurer = you,
            Conjure.owner = Nothing,
            Conjure.also = []
          }
      )
      " {\"cards\":{\"type\":\"Written\",\"value\":[\"Ponder\",\"Dark Ritual\"]},\"selection\":\"ByChoice\",\"destination\":{\"type\":\"Hand\"}} "
  -- Big Spender's draft: the drafted key survives the elision guard.
  Spec.it s "MkConjure drafted from a spellbook" $
    CommonSpec.assertCodec
      s
      codec
      ( Conjure.MkConjure
          { Conjure.quantity = Conjure.defaultQuantity,
            Conjure.cards = ConjureCards.Written (Text.pack "Ponder" :| [Text.pack "Dark Ritual"]),
            Conjure.selection = CardSelection.ByChoice,
            Conjure.drafted = True,
            Conjure.destination = ConjureDestination.Hand,
            Conjure.slot = Nothing,
            Conjure.conjurer = you,
            Conjure.owner = Nothing,
            Conjure.also = []
          }
      )
      " {\"cards\":{\"type\":\"Written\",\"value\":[\"Ponder\",\"Dark Ritual\"]},\"selection\":\"ByChoice\",\"drafted\":true,\"destination\":{\"type\":\"Hand\"}} "
  -- The other arm of the cards key: a duplicate names an object already in the
  -- game, so the card codec is never reached and the parameter goes unused.
  Spec.it s "MkConjure of a duplicate" $
    CommonSpec.assertCodec
      s
      codec
      ( Conjure.MkConjure
          { Conjure.quantity = Conjure.defaultQuantity,
            Conjure.cards = ConjureCards.Duplicate (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))),
            Conjure.selection = Conjure.defaultSelection,
            Conjure.drafted = False,
            Conjure.destination = ConjureDestination.Hand,
            Conjure.slot = Nothing,
            Conjure.conjurer = you,
            Conjure.owner = Nothing,
            Conjure.also = []
          }
      )
      " {\"cards\":{\"type\":\"Duplicate\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}},\"destination\":{\"type\":\"Hand\"}} "
  -- Kari Zev, Crew of Two's "that card": the slot a later clause names.
  Spec.it s "MkConjure bound to a slot" $
    CommonSpec.assertCodec
      s
      codec
      ( Conjure.MkConjure
          { Conjure.quantity = Conjure.defaultQuantity,
            Conjure.cards = ConjureCards.Written (Text.pack "Ragavan" :| []),
            Conjure.selection = Conjure.defaultSelection,
            Conjure.drafted = False,
            Conjure.destination = ConjureDestination.Hand,
            Conjure.slot = Just (SlotName.MkSlotName (Text.pack "conjured")),
            Conjure.conjurer = you,
            Conjure.owner = Nothing,
            Conjure.also = []
          }
      )
      " {\"cards\":{\"type\":\"Written\",\"value\":[\"Ragavan\"]},\"destination\":{\"type\":\"Hand\"},\"slot\":\"conjured\"} "
  -- Marwyn's Kindred: two kinds of card in one instruction.
  Spec.it s "MkConjure of two kinds of card" $
    CommonSpec.assertCodec
      s
      codec
      ( Conjure.MkConjure
          { Conjure.quantity = Conjure.defaultQuantity,
            Conjure.cards = ConjureCards.Written (Text.pack "Marwyn" :| []),
            Conjure.selection = Conjure.defaultSelection,
            Conjure.drafted = False,
            Conjure.destination = ConjureDestination.Hand,
            Conjure.slot = Nothing,
            Conjure.conjurer = you,
            Conjure.owner = Nothing,
            Conjure.also = [ConjurePart.MkConjurePart (Quantity.Literal 3) (ConjureCards.Written (Text.pack "Llanowar Elves" :| []))]
          }
      )
      " {\"cards\":{\"type\":\"Written\",\"value\":[\"Marwyn\"]},\"destination\":{\"type\":\"Hand\"},\"also\":[{\"quantity\":{\"type\":\"Literal\",\"value\":3},\"cards\":{\"type\":\"Written\",\"value\":[\"Llanowar Elves\"]}}]} "
  -- Thendar, the Overminer's "its controller conjures": the key a card writes
  -- only when the conjurer is not CR 109.5's "you".
  Spec.it s "MkConjure with a conjurer other than you" $
    CommonSpec.assertCodec
      s
      codec
      ( Conjure.MkConjure
          { Conjure.quantity = Conjure.defaultQuantity,
            Conjure.cards = ConjureCards.Written (Text.pack "Wastes" :| []),
            Conjure.selection = Conjure.defaultSelection,
            Conjure.drafted = False,
            Conjure.destination = ConjureDestination.Hand,
            Conjure.slot = Nothing,
            Conjure.conjurer = PlayerRef.HolderOfBound Holder.Controller Hop.Itself (SlotName.MkSlotName (Text.pack "land")),
            Conjure.owner = Nothing,
            Conjure.also = []
          }
      )
      " {\"cards\":{\"type\":\"Written\",\"value\":[\"Wastes\"]},\"destination\":{\"type\":\"Hand\"},\"conjurer\":{\"type\":\"HolderOfBound\",\"value\":{\"holder\":\"Controller\",\"hop\":\"Itself\",\"slot\":\"land\"}}} "
