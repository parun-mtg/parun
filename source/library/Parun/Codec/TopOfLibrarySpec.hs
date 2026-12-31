{-# LANGUAGE Safe #-}

module Parun.Codec.TopOfLibrarySpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.TopOfLibrary as TopOfLibrary
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TopOfLibrary as TopOfLibrary

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TopOfLibrary" $ do
  -- CR 401.2's ordered pile read from its head (CR 121.1). Act on Impulse's
  -- literal three.
  Spec.it s "MkTopOfLibrary, both keys" $
    CommonSpec.assertCodec
      s
      TopOfLibrary.codec
      ( TopOfLibrary.MkTopOfLibrary
          { TopOfLibrary.player = PlayerRef.Relative PlayerRelation.You,
            TopOfLibrary.count = Quantity.Literal 3,
            TopOfLibrary.deck = Nothing,
            TopOfLibrary.end = LibraryPosition.Top,
            TopOfLibrary.filter = Filter.And []
          }
      )
      " {\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"count\":{\"type\":\"Literal\",\"value\":3}} "
  -- CR 601.2b's announced X, which is what the depth being a full Quantity buys:
  -- Commune with Lava's "exile the top X cards of your library".
  Spec.it s "MkTopOfLibrary carries the announced X Commune with Lava needs" $
    CommonSpec.assertCodec
      s
      TopOfLibrary.codec
      ( TopOfLibrary.MkTopOfLibrary
          { TopOfLibrary.player = PlayerRef.Relative PlayerRelation.You,
            TopOfLibrary.count = Quantity.InSlot (SlotName.MkSlotName (Text.pack "X")),
            TopOfLibrary.deck = Nothing,
            TopOfLibrary.end = LibraryPosition.Top,
            TopOfLibrary.filter = Filter.And []
          }
      )
      " {\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"count\":{\"type\":\"InSlot\",\"value\":\"X\"}} "
  -- Pools of Becoming's "the top three cards of your planar deck" (CR 901.3).
  Spec.it s "MkTopOfLibrary, a side deck" $
    CommonSpec.assertCodec
      s
      TopOfLibrary.codec
      ( TopOfLibrary.MkTopOfLibrary
          { TopOfLibrary.player = PlayerRef.Relative PlayerRelation.You,
            TopOfLibrary.count = Quantity.Literal 3,
            TopOfLibrary.deck = Just SideDeck.Planar,
            TopOfLibrary.end = LibraryPosition.Top,
            TopOfLibrary.filter = Filter.And []
          }
      )
      " {\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"count\":{\"type\":\"Literal\",\"value\":3},\"deck\":\"Planar\"} "
  -- The Temporal Anchor's "that many cards from the bottom of your library".
  Spec.it s "MkTopOfLibrary, the bottom end" $
    CommonSpec.assertCodec
      s
      TopOfLibrary.codec
      ( TopOfLibrary.MkTopOfLibrary
          { TopOfLibrary.player = PlayerRef.Relative PlayerRelation.You,
            TopOfLibrary.count = Quantity.Literal 3,
            TopOfLibrary.deck = Nothing,
            TopOfLibrary.end = LibraryPosition.Bottom,
            TopOfLibrary.filter = Filter.And []
          }
      )
      " {\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"count\":{\"type\":\"Literal\",\"value\":3},\"end\":\"Bottom\"} "
  -- The bare number was the depth's whole spelling before the widening, so a card
  -- file written against it is a decode failure rather than a silent literal.
  Spec.it s "a bare number is rejected as a depth" $
    Spec.assertBool
      s
      (Either.isLeft (Common.parse (Text.pack " {\"player\":{\"type\":\"Relative\",\"value\":{\"type\":\"You\"}},\"count\":3} ") >>= Codec.decode TopOfLibrary.codec))
      "expected a decode failure"
  -- Bank Job's "the bottom creature card of your library".
  Spec.it s "MkTopOfLibrary, counting only what a filter admits" $
    CommonSpec.assertCodec
      s
      TopOfLibrary.codec
      ( TopOfLibrary.MkTopOfLibrary
          { TopOfLibrary.player = PlayerRef.Relative PlayerRelation.You,
            TopOfLibrary.count = Quantity.Literal 1,
            TopOfLibrary.deck = Nothing,
            TopOfLibrary.end = LibraryPosition.Bottom,
            TopOfLibrary.filter = Filter.HasCardType CardType.Creature
          }
      )
      " {\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"count\":{\"type\":\"Literal\",\"value\":1},\"end\":\"Bottom\",\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
