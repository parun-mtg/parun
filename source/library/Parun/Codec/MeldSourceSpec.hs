{-# LANGUAGE Safe #-}

module Parun.Codec.MeldSourceSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified GHC.Stack as Stack
import qualified Parun.Codec.MeldSource as MeldSource
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ComponentCard as ComponentCard
import qualified Parun.Types.MeldSource as MeldSource
import qualified Parun.Types.PrintingId as PrintingId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.MeldSource" $ do
  -- CR 701.42a: the resulting permanent, and the two cards that represent it.
  -- Every id DISTINCT, and the result's is not one of the components', so an
  -- encoder writing either key into the other would be caught.
  Spec.it s "a result and the cards representing it" $
    CommonSpec.assertCodec
      s
      MeldSource.codec
      MeldSource.MkMeldSource
        { MeldSource.result = PrintingId.MkPrintingId 8,
          MeldSource.components = ComponentCard.MkComponentCard (PrintingId.MkPrintingId 9) Nothing Nothing :| [ComponentCard.MkComponentCard (PrintingId.MkPrintingId 10) Nothing Nothing]
        }
      " {\"result\":8,\"components\":[{\"printing\":9},{\"printing\":10}]} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s MeldSource.codec
