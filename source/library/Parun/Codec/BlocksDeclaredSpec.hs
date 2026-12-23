{-# LANGUAGE Safe #-}

module Parun.Codec.BlocksDeclaredSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.BlocksDeclared as BlocksDeclared
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BlocksDeclared as BlocksDeclared
import qualified Parun.Types.ObjectId as ObjectId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.BlocksDeclared" $ do
  -- CR 509.1i read the other way: the attackers one creature blocked.
  Spec.it s "MkBlocksDeclared, both keys" $
    CommonSpec.assertCodec
      s
      BlocksDeclared.codec
      (BlocksDeclared.MkBlocksDeclared {BlocksDeclared.blocker = ObjectId.MkObjectId 1, BlocksDeclared.blocked = Set.fromList [ObjectId.MkObjectId 2, ObjectId.MkObjectId 3]})
      " {\"blocker\":1,\"blocked\":[2,3]} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s BlocksDeclared.codec
