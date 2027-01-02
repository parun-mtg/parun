{-# LANGUAGE Safe #-}

module Parun.Codec.CountedLoyaltySpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CountedLoyalty as CountedLoyalty
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CountedLoyalty as CountedLoyalty
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.VanillaCreatureToken as VanillaCreatureToken

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s =
  Spec.describe s "Parun.Codec.CountedLoyalty"
    . Spec.it s "MkCountedLoyalty"
    $ CommonSpec.assertCodec
      s
      CountedLoyalty.codec
      CountedLoyalty.MkCountedLoyalty
        { CountedLoyalty.permanents = Filter.HasSubtype (Subtype.Listed ListedSubtype.Beeble),
          CountedLoyalty.token =
            VanillaCreatureToken.MkVanillaCreatureToken
              { VanillaCreatureToken.colors = Set.singleton Color.Blue,
                VanillaCreatureToken.subtypes = [Subtype.Listed ListedSubtype.Beeble],
                VanillaCreatureToken.power = 1,
                VanillaCreatureToken.toughness = 1
              }
        }
      " {\"permanents\":{\"type\":\"HasSubtype\",\"value\":\"Beeble\"},\"token\":{\"colors\":[\"Blue\"],\"subtypes\":[\"Beeble\"],\"power\":1,\"toughness\":1}} "
