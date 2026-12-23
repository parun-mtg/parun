{-# LANGUAGE Safe #-}

module Parun.Codec.AttackCompanySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AttackCompany as AttackCompany
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AloneAmong as AloneAmong
import qualified Parun.Types.AttackCompany as AttackCompany
import qualified Parun.Types.Filter as Filter

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AttackCompany" $ do
  Spec.it s "AnyCompany" $
    CommonSpec.assertCodec s AttackCompany.codec AttackCompany.AnyCompany " {\"type\":\"AnyCompany\"} "
  Spec.it s "Alone" $
    CommonSpec.assertCodec s AttackCompany.codec (AttackCompany.Alone AloneAmong.EveryAttacker) " {\"type\":\"Alone\"} "
  Spec.it s "Alone, attacking a player" $
    CommonSpec.assertCodec s AttackCompany.codec (AttackCompany.Alone AloneAmong.AttackersOfItsPlayer) " {\"type\":\"Alone\",\"value\":\"AttackersOfItsPlayer\"} "
  Spec.it s "WithAnother" $
    CommonSpec.assertCodec s AttackCompany.codec (AttackCompany.WithAnother Filter.IsToken) " {\"type\":\"WithAnother\",\"value\":{\"type\":\"IsToken\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s AttackCompany.codec
