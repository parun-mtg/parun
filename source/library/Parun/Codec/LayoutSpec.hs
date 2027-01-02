{-# LANGUAGE Safe #-}

module Parun.Codec.LayoutSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Layout as Layout
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.RoomHalf as RoomHalf

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Layout" $ do
  Spec.it s "Normal" $
    CommonSpec.assertCodec
      s
      Layout.codec
      Layout.Normal
      " {\"type\":\"Normal\"} "
  -- CR 709.1.
  Spec.it s "Split" $
    CommonSpec.assertCodec
      s
      Layout.codec
      Layout.Split
      " {\"type\":\"Split\"} "
  -- CR 709.5.
  Spec.it s "Room" $
    CommonSpec.assertCodec
      s
      Layout.codec
      (Layout.Room Nothing)
      " {\"type\":\"Room\"} "
  -- CR 709.5b.
  Spec.it s "HalfRoom" $
    CommonSpec.assertCodec
      s
      Layout.codec
      (Layout.Room (Just RoomHalf.RightHalf))
      " {\"type\":\"HalfRoom\",\"value\":\"RightHalf\"} "
  -- CR 710.1.
  Spec.it s "Flip" $
    CommonSpec.assertCodec
      s
      Layout.codec
      Layout.Flip
      " {\"type\":\"Flip\"} "
  -- CR 716.1.
  Spec.it s "Adventure" $
    CommonSpec.assertCodec
      s
      Layout.codec
      Layout.Adventure
      " {\"type\":\"Adventure\"} "
  -- CR 721.1.
  Spec.it s "Omen" $
    CommonSpec.assertCodec
      s
      Layout.codec
      Layout.Omen
      " {\"type\":\"Omen\"} "
  -- CR 723.1.
  Spec.it s "Preparation" $
    CommonSpec.assertCodec
      s
      Layout.codec
      Layout.Preparation
      " {\"type\":\"Preparation\"} "
  -- CR 712.2.
  Spec.it s "Transforming" $
    CommonSpec.assertCodec
      s
      Layout.codec
      Layout.Transforming
      " {\"type\":\"Transforming\"} "
  -- CR 712.3.
  Spec.it s "ModalDoubleFaced" $
    CommonSpec.assertCodec
      s
      Layout.codec
      Layout.ModalDoubleFaced
      " {\"type\":\"ModalDoubleFaced\"} "
  -- CR 713.1.
  Spec.it s "Meld" $
    CommonSpec.assertCodec
      s
      Layout.codec
      (Layout.Meld (CardName.MkCardName (Text.pack "Graf Rats")))
      " {\"type\":\"Meld\",\"value\":\"Graf Rats\"} "
  -- CR 701.42b: the counterpart is what makes two meld cards a pair, so a meld
  -- card naming none must not load.
  Spec.it s "a Meld layout without its counterpart is rejected" $
    Spec.assertBool
      s
      (Either.isLeft (Common.parse (Text.pack " {\"type\":\"Meld\"} ") >>= Codec.decode Layout.codec))
      "expected a bare Meld tag to fail to decode"
  -- Card layouts name more frames than have landed. A file naming one must
  -- fail loudly rather than fall back to Normal. A plane card needs no layout:
  -- Deck.sideDecks' SideDeck.Planar entry is what puts it in the planar deck
  -- (CR 901.3).
  Spec.it s "a layout that has not landed is rejected" $
    Spec.assertBool
      s
      (Either.isLeft (Common.parse (Text.pack " \"Planar\" ") >>= Codec.decode Layout.codec))
      "expected an unknown layout tag to fail to decode"
