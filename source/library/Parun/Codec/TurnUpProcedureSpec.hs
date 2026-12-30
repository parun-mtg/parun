{-# LANGUAGE Safe #-}

module Parun.Codec.TurnUpProcedureSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.TurnUpProcedure as TurnUpProcedure
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.TurnUpProcedure as TurnUpProcedure

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TurnUpProcedure" $ do
  -- The one procedure a row is ever conditional on today: CR 702.37b's megamorph
  -- counter, whose cost only CR 702.37e's procedure pays.
  Spec.it s "Morph (CR 702.37e)" $
    CommonSpec.assertCodec
      s
      TurnUpProcedure.codec
      TurnUpProcedure.Morph
      " \"Morph\" "
