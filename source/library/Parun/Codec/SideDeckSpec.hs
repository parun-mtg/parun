{-# LANGUAGE Safe #-}

module Parun.Codec.SideDeckSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.SideDeck as SideDeck
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.SideDeck as SideDeck

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SideDeck" $ do
  Spec.it s "Attraction" $
    CommonSpec.assertCodec s SideDeck.codec SideDeck.Attraction " \"Attraction\" "
  Spec.it s "Contraption" $
    CommonSpec.assertCodec s SideDeck.codec SideDeck.Contraption " \"Contraption\" "
  Spec.it s "Planar" $
    CommonSpec.assertCodec s SideDeck.codec SideDeck.Planar " \"Planar\" "
  Spec.it s "Scheme" $
    CommonSpec.assertCodec s SideDeck.codec SideDeck.Scheme " \"Scheme\" "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s SideDeck.codec
