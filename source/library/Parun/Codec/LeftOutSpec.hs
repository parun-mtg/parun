{-# LANGUAGE Safe #-}

module Parun.Codec.LeftOutSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.LeftOut as LeftOut
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CombatDeclaration as CombatDeclaration
import qualified Parun.Types.LeftOut as LeftOut
import qualified Parun.Types.ObjectId as ObjectId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LeftOut" $ do
  Spec.it s "MkLeftOut" $
    CommonSpec.assertCodec
      s
      LeftOut.codec
      (LeftOut.MkLeftOut {LeftOut.declaration = CombatDeclaration.Blockers, LeftOut.creatures = Set.singleton (ObjectId.MkObjectId 7)})
      " {\"creatures\":[7],\"declaration\":\"Blockers\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s LeftOut.codec
