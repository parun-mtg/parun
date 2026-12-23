{-# LANGUAGE Safe #-}

module Parun.Codec.UndoingSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Undoing as Undoing
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CombatDeclaration as CombatDeclaration
import qualified Parun.Types.LeftOut as LeftOut
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Undoing as Undoing

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Undoing" $ do
  Spec.it s "UnpaidCost" $
    CommonSpec.assertCodec
      s
      Undoing.codec
      Undoing.UnpaidCost
      " {\"type\":\"UnpaidCost\"} "
  Spec.it s "IllegalDeclaration" $
    CommonSpec.assertCodec
      s
      Undoing.codec
      (Undoing.IllegalDeclaration (LeftOut.MkLeftOut {LeftOut.declaration = CombatDeclaration.Attackers, LeftOut.creatures = Set.singleton (ObjectId.MkObjectId 7)}))
      " {\"type\":\"IllegalDeclaration\",\"value\":{\"creatures\":[7],\"declaration\":\"Attackers\"}} "
  Spec.it s "round trips every constructor" $
    CommonSpec.assertValuesCodec s Undoing.codec [Undoing.IllegalProposal, Undoing.UnpaidCost, Undoing.IllegalDeclaration (LeftOut.MkLeftOut {LeftOut.declaration = CombatDeclaration.Blockers, LeftOut.creatures = Set.empty}), Undoing.RepeatedLoop]
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Undoing.codec
