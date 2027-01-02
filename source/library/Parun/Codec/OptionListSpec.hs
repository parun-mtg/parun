{-# LANGUAGE Safe #-}

module Parun.Codec.OptionListSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.OptionList as OptionList
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.OptionList as OptionList

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.OptionList" $ do
  Spec.it s "CreatureTypes" $
    CommonSpec.assertCodec
      s
      OptionList.codec
      OptionList.CreatureTypes
      " \"CreatureTypes\" "
  Spec.it s "NamedAbilities" $
    CommonSpec.assertCodec
      s
      OptionList.codec
      OptionList.NamedAbilities
      " \"NamedAbilities\" "
