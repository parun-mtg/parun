{-# LANGUAGE Safe #-}

module Parun.Codec.RevealSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Reveal as Reveal
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RandomCard as RandomCard
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TopOfLibrary as TopOfLibrary

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Reveal" $ do
  -- CR 701.20a on its own, which is every printing but Wild Evocation: the slot
  -- key is absent rather than null.
  Spec.it s "MkReveal, slot elided" $
    CommonSpec.assertCodec
      s
      Reveal.codec
      ( Reveal.MkReveal
          { Reveal.ref = ObjectRef.RandomCard (RandomCard.MkRandomCard HiddenZone.Hand (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "thatPlayer"))) (Filter.And []) (Quantity.Literal 1)),
            Reveal.slot = Nothing,
            Reveal.revealer = Nothing
          }
      )
      " {\"ref\":{\"type\":\"RandomCard\",\"value\":{\"zone\":\"Hand\",\"player\":{\"type\":\"InSlot\",\"value\":\"thatPlayer\"}}}} "
  -- Wild Evocation's reveal, whose later clauses name what it showed.
  Spec.it s "MkReveal, slot written" $
    CommonSpec.assertCodec
      s
      Reveal.codec
      ( Reveal.MkReveal
          { Reveal.ref = ObjectRef.RandomCard (RandomCard.MkRandomCard HiddenZone.Hand (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "thatPlayer"))) (Filter.And []) (Quantity.Literal 1)),
            Reveal.slot = Just (SlotName.MkSlotName (Text.pack "revealed")),
            Reveal.revealer = Nothing
          }
      )
      " {\"ref\":{\"type\":\"RandomCard\",\"value\":{\"zone\":\"Hand\",\"player\":{\"type\":\"InSlot\",\"value\":\"thatPlayer\"}}},\"slot\":\"revealed\"} "
  -- Prophecy's reveal of an opponent's library, carried out by its controller.
  Spec.it s "MkReveal, revealer written" $
    CommonSpec.assertCodec
      s
      Reveal.codec
      ( Reveal.MkReveal
          { Reveal.ref = ObjectRef.TopOfLibrary (TopOfLibrary.MkTopOfLibrary (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) (Quantity.Literal 1) Nothing LibraryPosition.Top),
            Reveal.slot = Nothing,
            Reveal.revealer = Just (PlayerRef.Relative PlayerRelation.You)
          }
      )
      " {\"ref\":{\"type\":\"TopOfLibrary\",\"value\":{\"player\":{\"type\":\"InSlot\",\"value\":\"target\"},\"count\":{\"type\":\"Literal\",\"value\":1}}},\"revealer\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Reveal.codec
