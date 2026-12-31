{-# LANGUAGE Safe #-}

module Parun.Codec.NameSourceSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.NameSource as NameSource
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.NameSource as NameSource

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.NameSource" $ do
  Spec.it s "Printed (Witness Protection)" $
    CommonSpec.assertCodec s NameSource.codec (NameSource.Printed (CardName.MkCardName (Text.pack "Legitimate Businessperson"))) " {\"type\":\"Printed\",\"value\":\"Legitimate Businessperson\"} "
  Spec.it s "Chosen (Psychic Paper)" $
    CommonSpec.assertCodec s NameSource.codec NameSource.Chosen " {\"type\":\"Chosen\"} "
  Spec.it s "Nameless" $
    CommonSpec.assertCodec s NameSource.codec NameSource.Nameless " {\"type\":\"Nameless\"} "
