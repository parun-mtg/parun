{-# LANGUAGE Safe #-}

module Parun.Codec.CantBeBlockedBySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CantBeBlockedBy as CantBeBlockedBy
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.CantBeBlockedBy as CantBeBlockedBy
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.PairwiseFrame as PairwiseFrame
import qualified Parun.Types.Quantity as Quantity

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CantBeBlockedBy" $ do
  -- CR 509.1b's pairwise restriction. Both creature-naming keys carry a Filter,
  -- so the fixture makes them differ on purpose: only an asymmetric case catches
  -- a codec that barred the attackers from themselves.
  Spec.it s "MkCantBeBlockedBy, unless elided" $
    CommonSpec.assertCodec
      s
      CantBeBlockedBy.codec
      ( CantBeBlockedBy.MkCantBeBlockedBy
          { CantBeBlockedBy.affected = Affected.Matching (Filter.HasCardType CardType.Creature),
            CantBeBlockedBy.blockers = Filter.Measures (Measures.MkMeasures Measure.Power Comparison.GreaterThan (Operand.OfSource Measure.Power)),
            CantBeBlockedBy.frame = PairwiseFrame.Counterpart,
            CantBeBlockedBy.unless = Nothing,
            CantBeBlockedBy.name = Nothing,
            CantBeBlockedBy.amount = Nothing
          }
      )
      " {\"affected\":{\"type\":\"Matching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"blockers\":{\"type\":\"Measures\",\"value\":{\"measure\":\"Power\",\"comparison\":\"GreaterThan\",\"operand\":{\"type\":\"OfSource\",\"value\":\"Power\"}}}} "
  Spec.it s "MkCantBeBlockedBy, read from the source" $
    CommonSpec.assertCodec
      s
      CantBeBlockedBy.codec
      ( CantBeBlockedBy.MkCantBeBlockedBy
          { CantBeBlockedBy.affected = Affected.Matching (Filter.HasCardType CardType.Creature),
            CantBeBlockedBy.blockers = Filter.Measures (Measures.MkMeasures Measure.Power Comparison.LessThan (Operand.OfSource Measure.Power)),
            CantBeBlockedBy.frame = PairwiseFrame.Source,
            CantBeBlockedBy.unless = Nothing,
            CantBeBlockedBy.name = Nothing,
            CantBeBlockedBy.amount = Nothing
          }
      )
      " {\"affected\":{\"type\":\"Matching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"blockers\":{\"type\":\"Measures\",\"value\":{\"measure\":\"Power\",\"comparison\":\"LessThan\",\"operand\":{\"type\":\"OfSource\",\"value\":\"Power\"}}},\"frame\":\"Source\"} "
  Spec.it s "MkCantBeBlockedBy, with an amount" $
    CommonSpec.assertCodec
      s
      CantBeBlockedBy.codec
      ( CantBeBlockedBy.MkCantBeBlockedBy
          { CantBeBlockedBy.affected = Affected.Matching Filter.IsSource,
            CantBeBlockedBy.blockers = Filter.Measures (Measures.MkMeasures Measure.Power Comparison.LessThan Operand.EnclosingAmount),
            CantBeBlockedBy.frame = PairwiseFrame.Counterpart,
            CantBeBlockedBy.unless = Nothing,
            CantBeBlockedBy.name = Nothing,
            CantBeBlockedBy.amount = Just (Quantity.Literal 3)
          }
      )
      " {\"affected\":{\"type\":\"Matching\",\"value\":{\"type\":\"IsSource\"}},\"blockers\":{\"type\":\"Measures\",\"value\":{\"measure\":\"Power\",\"comparison\":\"LessThan\",\"operand\":{\"type\":\"EnclosingAmount\"}}},\"amount\":{\"type\":\"Literal\",\"value\":3}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CantBeBlockedBy.codec
