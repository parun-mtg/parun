{-# LANGUAGE Safe #-}

module Parun.Codec.EntryDivisionSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.EntryDivision as EntryDivision
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.EntryDivision as EntryDivision
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EntryDivision" $ do
  Spec.it s "round-trips" $
    CommonSpec.assertCodec
      s
      EntryDivision.codec
      ( EntryDivision.MkEntryDivision
          { EntryDivision.putter = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "searcher")),
            EntryDivision.slot = SlotName.MkSlotName (Text.pack "given"),
            EntryDivision.under = PlayerRef.Relative PlayerRelation.You
          }
      )
      " {\"putter\":{\"type\":\"InSlot\",\"value\":\"searcher\"},\"slot\":\"given\",\"under\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s EntryDivision.codec
