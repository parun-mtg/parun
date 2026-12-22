{-# LANGUAGE Safe #-}

module Parun.Codec.NameSourceSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.NameSource as NameSource
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.NameSource as NameSource

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.NameSource" $ do
  Spec.it s "Printed (Witness Protection)" $
    Common.assertCodec s NameSource.codec (NameSource.Printed (CardName.MkCardName (Text.pack "Legitimate Businessperson"))) " {\"type\":\"Printed\",\"value\":\"Legitimate Businessperson\"} "
  Spec.it s "Chosen (Psychic Paper)" $
    Common.assertCodec s NameSource.codec NameSource.Chosen " {\"type\":\"Chosen\"} "
  Spec.it s "has a schema" $ Common.assertHasSchema s NameSource.codec
