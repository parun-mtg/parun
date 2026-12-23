{-# LANGUAGE Safe #-}

module Parun.Codec.CantBlockCreaturesSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CantBlockCreatures as CantBlockCreatures
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.CantBlockCreatures as CantBlockCreatures
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Operand as Operand

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CantBlockCreatures" $ do
  -- The two creature-naming keys differ on purpose, so a codec swapping them
  -- fails.
  Spec.it s "MkCantBlockCreatures, unless elided" $
    CommonSpec.assertCodec
      s
      CantBlockCreatures.codec
      ( CantBlockCreatures.MkCantBlockCreatures
          { CantBlockCreatures.affected = Affected.Matching (Filter.HasCardType CardType.Creature),
            CantBlockCreatures.attackers = Filter.Measures (Measures.MkMeasures Measure.Power Comparison.GreaterThan (Operand.OfSource Measure.Power)),
            CantBlockCreatures.unless = Nothing,
            CantBlockCreatures.name = Nothing
          }
      )
      " {\"affected\":{\"type\":\"Matching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"attackers\":{\"type\":\"Measures\",\"value\":{\"measure\":\"Power\",\"comparison\":\"GreaterThan\",\"operand\":{\"type\":\"OfSource\",\"value\":\"Power\"}}}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CantBlockCreatures.codec
