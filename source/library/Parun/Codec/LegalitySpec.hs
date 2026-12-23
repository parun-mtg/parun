{-# LANGUAGE Safe #-}

module Parun.Codec.LegalitySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Legality as Legality
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Legality as Legality

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Legality" $ do
  -- MTGJSON's own spellings, so data/legalities.json copies them unchanged.
  Spec.it s "Legal" $
    CommonSpec.assertCodec s Legality.codec Legality.Legal " \"Legal\" "
  Spec.it s "Restricted" $
    CommonSpec.assertCodec s Legality.codec Legality.Restricted " \"Restricted\" "
  Spec.it s "Banned" $
    CommonSpec.assertCodec s Legality.codec Legality.Banned " \"Banned\" "
