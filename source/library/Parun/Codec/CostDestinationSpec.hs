{-# LANGUAGE Safe #-}

module Parun.Codec.CostDestinationSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CostDestination as CostDestination
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CostDestination as CostDestination

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CostDestination" $ do
  Spec.it s "LibraryBottom" $
    CommonSpec.assertCodec
      s
      CostDestination.codec
      CostDestination.LibraryBottom
      " \"LibraryBottom\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s CostDestination.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s CostDestination.codec
