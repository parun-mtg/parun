{-# LANGUAGE Safe #-}

module Parun.Codec.BecomingSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Becoming as Becoming
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Becoming as Becoming
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.SetPowerToughness as SetPowerToughness
import qualified Parun.Types.Subtype as Subtype

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Becoming" $ do
  Spec.it s "MkBecoming" $
    CommonSpec.assertCodec
      s
      Becoming.codec
      (Becoming.MkBecoming (SetPowerToughness.MkSetPowerToughness 5 4) (Set.singleton Color.Black) (Subtype.Listed ListedSubtype.Demon))
      " {\"colors\":[\"Black\"],\"creatureType\":\"Demon\",\"size\":{\"power\":5,\"toughness\":4}} "
