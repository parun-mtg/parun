{-# LANGUAGE Safe #-}

module Parun.Codec.VanillaCreatureTokenSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.VanillaCreatureToken as VanillaCreatureToken
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.VanillaCreatureToken as VanillaCreatureToken

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.VanillaCreatureToken" $ do
  -- Power and toughness differ, so the two cannot trade places.
  Spec.it s "MkVanillaCreatureToken" $
    CommonSpec.assertCodec
      s
      VanillaCreatureToken.codec
      VanillaCreatureToken.MkVanillaCreatureToken
        { VanillaCreatureToken.colors = Set.singleton Color.Green,
          VanillaCreatureToken.subtypes = [Subtype.Listed ListedSubtype.Plant],
          VanillaCreatureToken.power = 0,
          VanillaCreatureToken.toughness = 1
        }
      " {\"colors\":[\"Green\"],\"subtypes\":[\"Plant\"],\"power\":0,\"toughness\":1} "
  Spec.it s "a colorless token elides its colors" $
    CommonSpec.assertCodec
      s
      VanillaCreatureToken.codec
      VanillaCreatureToken.MkVanillaCreatureToken
        { VanillaCreatureToken.colors = Set.empty,
          VanillaCreatureToken.subtypes = [Subtype.Listed ListedSubtype.Thopter],
          VanillaCreatureToken.power = 1,
          VanillaCreatureToken.toughness = 1
        }
      " {\"subtypes\":[\"Thopter\"],\"power\":1,\"toughness\":1} "
