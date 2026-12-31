{-# LANGUAGE Safe #-}

module Parun.Codec.ConjurePartSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ConjurePart as ConjurePart
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ConjureCards as ConjureCards
import qualified Parun.Types.ConjurePart as ConjurePart
import qualified Parun.Types.Quantity as Quantity

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ConjurePart" $ do
  Spec.it s "a count of one writes no key" $
    CommonSpec.assertCodec
      s
      (ConjurePart.codec Common.text)
      (ConjurePart.MkConjurePart (Quantity.Literal 1) (ConjureCards.Written (Text.pack "Darksteel Plate" :| [])))
      " {\"cards\":{\"type\":\"Written\",\"value\":[\"Darksteel Plate\"]}} "
  -- Marwyn's Kindred conjures several.
  Spec.it s "a stated count" $
    CommonSpec.assertCodec
      s
      (ConjurePart.codec Common.text)
      (ConjurePart.MkConjurePart (Quantity.Literal 3) (ConjureCards.Written (Text.pack "Llanowar Elves" :| [])))
      " {\"quantity\":{\"type\":\"Literal\",\"value\":3},\"cards\":{\"type\":\"Written\",\"value\":[\"Llanowar Elves\"]}} "
