{-# LANGUAGE Safe #-}

module Parun.Codec.ManaFilterSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ManaFilter as ManaFilter
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.Supertype as Supertype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaFilter" $ do
  -- Upwelling's "unspent mana", with no type named.
  Spec.it s "Any" $
    CommonSpec.assertCodec
      s
      ManaFilter.codec
      ManaFilter.Any
      " {\"type\":\"Any\"} "
  -- CR 106.1a / Omnath, Locus of Mana's "unspent green mana".
  Spec.it s "OfType, a colour" $
    CommonSpec.assertCodec
      s
      ManaFilter.codec
      (ManaFilter.OfType (ManaType.Colored Color.Green))
      " {\"type\":\"OfType\",\"value\":{\"type\":\"Colored\",\"value\":\"Green\"}} "
  -- CR 106.1b's sixth type, which is not a colour.
  Spec.it s "OfType, colorless" $
    CommonSpec.assertCodec
      s
      ManaFilter.codec
      (ManaFilter.OfType ManaType.Colorless)
      " {\"type\":\"OfType\",\"value\":{\"type\":\"Colorless\"}} "
  -- Celestial Dawn's "other mana", the complement of the type its first clause
  -- named.
  Spec.it s "NotOfType" $
    CommonSpec.assertCodec
      s
      ManaFilter.codec
      (ManaFilter.NotOfType (ManaType.Colored Color.White))
      " {\"type\":\"NotOfType\",\"value\":{\"type\":\"Colored\",\"value\":\"White\"}} "
  -- Draugr Necromancer's "mana from snow sources".
  Spec.it s "Produced" $
    CommonSpec.assertCodec
      s
      ManaFilter.codec
      (ManaFilter.Produced (ProductionTag.Supertype (Supertype.Listed ListedSupertype.Snow)))
      " {\"type\":\"Produced\",\"value\":{\"Supertype\":\"Snow\"}} "
