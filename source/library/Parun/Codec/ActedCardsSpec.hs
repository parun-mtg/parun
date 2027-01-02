{-# LANGUAGE Safe #-}

module Parun.Codec.ActedCardsSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ActedCards as ActedCards
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ActedCards as ActedCards

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ActedCards" $ do
  Spec.it s "Any" $
    CommonSpec.assertCodec
      s
      ActedCards.codec
      ActedCards.Any
      " \"Any\" "
  Spec.it s "Others" $
    CommonSpec.assertCodec
      s
      ActedCards.codec
      ActedCards.Others
      " \"Others\" "
  Spec.it s "Itself" $
    CommonSpec.assertCodec
      s
      ActedCards.codec
      ActedCards.Itself
      " \"Itself\" "
