{-# LANGUAGE Safe #-}

module Parun.Codec.EachCardInLibrarySpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.EachCardInLibrary as EachCardInLibrary
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.EachCardInLibrary as EachCardInLibrary
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.ZoneScope as ZoneScope

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EachCardInLibrary" $ do
  -- Caldera Breaker's "all Mountain cards from your library".
  Spec.it s "MkEachCardInLibrary, your library and a filter" $
    Common.assertCodec
      s
      EachCardInLibrary.codec
      ( EachCardInLibrary.MkEachCardInLibrary
          { EachCardInLibrary.libraries = ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You),
            EachCardInLibrary.filter = Just (Filter.HasSubtype Subtype.Mountain)
          }
      )
      " {\"libraries\":{\"type\":\"Scoped\",\"value\":{\"type\":\"You\"}},\"filter\":{\"type\":\"HasSubtype\",\"value\":\"Mountain\"}} "
  -- Mindblaze's "target player reveals their library": the whole of it, so the
  -- key is omitted.
  Spec.it s "MkEachCardInLibrary, a slot-named library, no filter" $
    Common.assertCodec
      s
      EachCardInLibrary.codec
      ( EachCardInLibrary.MkEachCardInLibrary
          { EachCardInLibrary.libraries = ZoneScope.InSlot (SlotName.MkSlotName (Text.pack "target")),
            EachCardInLibrary.filter = Nothing
          }
      )
      " {\"libraries\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
  Spec.it s "has a schema" $ Common.assertHasSchema s EachCardInLibrary.codec
