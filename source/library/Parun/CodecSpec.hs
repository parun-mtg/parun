{-# LANGUAGE Safe #-}

-- Aggregates the codec layer's specs, apart from Parun.Test so that they
-- compile beside the engine rather than after it. A do block's typechecking
-- and code generation grow faster than its length, so the specs are split into
-- chunks by the first letter of the type (#11116).
module Parun.CodecSpec where

import qualified GHC.Stack as Stack
import qualified Parun.CodecSpec.AToB
import qualified Parun.CodecSpec.C
import qualified Parun.CodecSpec.DToE
import qualified Parun.CodecSpec.FToL
import qualified Parun.CodecSpec.MToO
import qualified Parun.CodecSpec.PToQ
import qualified Parun.CodecSpec.RToS
import qualified Parun.CodecSpec.TToZ
import qualified Parun.Spec as Spec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = do
  Parun.CodecSpec.AToB.spec s
  Parun.CodecSpec.C.spec s
  Parun.CodecSpec.DToE.spec s
  Parun.CodecSpec.FToL.spec s
  Parun.CodecSpec.MToO.spec s
  Parun.CodecSpec.PToQ.spec s
  Parun.CodecSpec.RToS.spec s
  Parun.CodecSpec.TToZ.spec s
