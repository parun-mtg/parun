{-# LANGUAGE Safe #-}

module Parun.Codec.ManaAbilityResolvedSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ManaAbilityResolved as ManaAbilityResolved
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ManaAbilityResolved as ManaAbilityResolved
import qualified Parun.Types.ObjectId as ObjectId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaAbilityResolved" $ do
  -- One Llanowar Elves' worth: a single mana off the permanent that made it.
  Spec.it s "MkManaAbilityResolved, one mana" $
    CommonSpec.assertCodec
      s
      ManaAbilityResolved.codec
      (ManaAbilityResolved.MkManaAbilityResolved {ManaAbilityResolved.permanent = ObjectId.MkObjectId 9, ManaAbilityResolved.amount = 1})
      " {\"amount\":1,\"permanent\":9} "
  -- Sol Ring's "{T}: Add {C}{C}", where CR 106.12a's type set would answer one
  -- and this amount answers two.
  Spec.it s "MkManaAbilityResolved, two mana" $
    CommonSpec.assertCodec
      s
      ManaAbilityResolved.codec
      (ManaAbilityResolved.MkManaAbilityResolved {ManaAbilityResolved.permanent = ObjectId.MkObjectId 4, ManaAbilityResolved.amount = 2})
      " {\"amount\":2,\"permanent\":4} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ManaAbilityResolved.codec
