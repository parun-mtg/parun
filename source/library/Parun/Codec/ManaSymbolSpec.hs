{-# LANGUAGE Safe #-}

module Parun.Codec.ManaSymbolSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ManaSymbol as ManaSymbol
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Hybrid as Hybrid
import qualified Parun.Types.HybridPhyrexian as HybridPhyrexian
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.SourceQuality as SourceQuality

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaSymbol" $ do
  Spec.it s "Generic" $
    CommonSpec.assertCodec
      s
      ManaSymbol.codec
      (ManaSymbol.Generic 2)
      " {\"type\":\"Generic\",\"value\":2} "
  Spec.it s "OfType" $
    CommonSpec.assertCodec
      s
      ManaSymbol.codec
      (ManaSymbol.OfType (ManaType.Colored Color.Red))
      " {\"type\":\"OfType\",\"value\":{\"type\":\"Colored\",\"value\":\"Red\"}} "
  -- CR 107.4e's two-halves shape, e.g. {W/U}.
  Spec.it s "Hybrid" $
    CommonSpec.assertCodec
      s
      ManaSymbol.codec
      (ManaSymbol.Hybrid (Hybrid.MkHybrid (ManaType.Colored Color.White) (ManaType.Colored Color.Blue)))
      " {\"type\":\"Hybrid\",\"value\":{\"left\":{\"type\":\"Colored\",\"value\":\"White\"},\"right\":{\"type\":\"Colored\",\"value\":\"Blue\"}}} "
  -- CR 107.4e's {2/B} shape.
  Spec.it s "MonocoloredHybrid" $
    CommonSpec.assertCodec
      s
      ManaSymbol.codec
      (ManaSymbol.MonocoloredHybrid (ManaType.Colored Color.Black))
      " {\"type\":\"MonocoloredHybrid\",\"value\":{\"type\":\"Colored\",\"value\":\"Black\"}} "
  -- CR 107.4f: {G/P}, by a bare Color, and {C/P}, which has none.
  Spec.it s "Phyrexian" $ do
    CommonSpec.assertCodec
      s
      ManaSymbol.codec
      (ManaSymbol.Phyrexian (ManaType.Colored Color.Green))
      " {\"type\":\"Phyrexian\",\"value\":\"Green\"} "
    CommonSpec.assertCodec
      s
      ManaSymbol.codec
      (ManaSymbol.Phyrexian ManaType.Colorless)
      " {\"type\":\"ColorlessPhyrexian\"} "
  -- CR 107.4f's other half: {G/U/P}, a PAIR of bare Colors. Tamiyo, Compleated
  -- Sage's, and the discriminating leg is what separates it from the arm above
  -- -- a hybrid Phyrexian symbol and a plain one must not share an encoding.
  Spec.it s "HybridPhyrexian" $ do
    CommonSpec.assertCodec
      s
      ManaSymbol.codec
      (ManaSymbol.HybridPhyrexian (HybridPhyrexian.MkHybridPhyrexian Color.Green Color.Blue))
      " {\"type\":\"HybridPhyrexian\",\"value\":{\"left\":\"Green\",\"right\":\"Blue\"}} "
    Spec.assertBool
      s
      (Codec.encode ManaSymbol.codec (ManaSymbol.HybridPhyrexian (HybridPhyrexian.MkHybridPhyrexian Color.Green Color.Blue)) /= Codec.encode ManaSymbol.codec (ManaSymbol.Phyrexian (ManaType.Colored Color.Green)))
      "a hybrid Phyrexian symbol and a plain one encode differently"
    -- CR 107.4f names ten symbols, one per unordered pair, so {G/U/P} and
    -- {U/G/P} say the same thing -- but they are not the same printed text,
    -- which is what Parun.Types.HybridPhyrexian's ordered pair is for.
    Spec.assertBool
      s
      (Codec.encode ManaSymbol.codec (ManaSymbol.HybridPhyrexian (HybridPhyrexian.MkHybridPhyrexian Color.Green Color.Blue)) /= Codec.encode ManaSymbol.codec (ManaSymbol.HybridPhyrexian (HybridPhyrexian.MkHybridPhyrexian Color.Blue Color.Green)))
      "and the printed order survives the round trip"
  -- CR 107.4h's {S} and its kin: nullary, unlike every other payload-carrying arm above.
  Spec.it s "Snow" $
    CommonSpec.assertCodec
      s
      ManaSymbol.codec
      (ManaSymbol.FromSource SourceQuality.Snow)
      " {\"type\":\"Snow\"} "
  Spec.it s "Legendary" $
    CommonSpec.assertCodec
      s
      ManaSymbol.codec
      (ManaSymbol.FromSource SourceQuality.Legendary)
      " {\"type\":\"Legendary\"} "
  Spec.it s "Rainbow" $
    CommonSpec.assertCodec
      s
      ManaSymbol.codec
      (ManaSymbol.FromSource SourceQuality.Rainbow)
      " {\"type\":\"Rainbow\"} "
  Spec.it s "Variable" $
    CommonSpec.assertCodec
      s
      ManaSymbol.codec
      ManaSymbol.Variable
      " {\"type\":\"Variable\"} "
  Spec.it s "ConfinedX" $
    CommonSpec.assertCodec
      s
      ManaSymbol.codec
      (ManaSymbol.ConfinedX (Set.fromList [ManaType.Colored Color.Black, ManaType.Colored Color.Red]))
      " {\"type\":\"ConfinedX\",\"value\":[{\"type\":\"Colored\",\"value\":\"Black\"},{\"type\":\"Colored\",\"value\":\"Red\"}]} "
  Spec.it s "Endless" $
    CommonSpec.assertCodec
      s
      ManaSymbol.codec
      (ManaSymbol.Endless (ManaSymbol.Generic 1))
      " {\"type\":\"Endless\",\"value\":{\"type\":\"Generic\",\"value\":1}} "
