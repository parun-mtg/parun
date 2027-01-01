{-# LANGUAGE Safe #-}

module Parun.Codec.TargetRestrictionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Affected as Affected
import qualified Parun.Codec.TargetRestriction as TargetRestriction
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TargetRestriction as TargetRestriction
import qualified Parun.Types.TargetStance as TargetStance

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TargetRestriction" $ do
  -- Dense Foliage's "creatures can't be the targets of spells".
  Spec.it s "MkTargetRestriction" $
    CommonSpec.assertCodec
      s
      (TargetRestriction.codec Affected.codec)
      ( TargetRestriction.MkTargetRestriction
          { TargetRestriction.affected = Affected.Matching (Filter.HasCardType CardType.Creature),
            TargetRestriction.kind = StackObjectKind.Spell,
            TargetRestriction.aimers = Filter.And [],
            TargetRestriction.canTargetOnly = Nothing,
            TargetRestriction.stance = TargetStance.CantBeChosen
          }
      )
      " {\"affected\":{\"type\":\"Matching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"kind\":\"Spell\"} "
  -- Karplusan Strider's "this creature can't be the target of blue or black
  -- spells".
  Spec.it s "aimers" $
    CommonSpec.assertCodec
      s
      (TargetRestriction.codec Affected.codec)
      ( TargetRestriction.MkTargetRestriction
          { TargetRestriction.affected = Affected.Matching Filter.IsSource,
            TargetRestriction.kind = StackObjectKind.Spell,
            TargetRestriction.aimers = Filter.Or [Filter.HasColor Color.Blue, Filter.HasColor Color.Black],
            TargetRestriction.canTargetOnly = Nothing,
            TargetRestriction.stance = TargetStance.CantBeChosen
          }
      )
      " {\"affected\":{\"type\":\"Matching\",\"value\":{\"type\":\"IsSource\"}},\"aimers\":{\"type\":\"Or\",\"value\":[{\"type\":\"HasColor\",\"value\":\"Blue\"},{\"type\":\"HasColor\",\"value\":\"Black\"}]},\"kind\":\"Spell\"} "
  -- Standard Bearer's "that player must choose at least one Flagbearer on the
  -- battlefield if able", for spells.
  Spec.it s "stance" $
    CommonSpec.assertCodec
      s
      (TargetRestriction.codec Affected.codec)
      ( TargetRestriction.MkTargetRestriction
          { TargetRestriction.affected = Affected.Matching (Filter.HasSubtype (Subtype.Listed ListedSubtype.Flagbearer)),
            TargetRestriction.kind = StackObjectKind.Spell,
            TargetRestriction.aimers = Filter.And [],
            TargetRestriction.canTargetOnly = Nothing,
            TargetRestriction.stance = TargetStance.OneMustBeChosen
          }
      )
      " {\"affected\":{\"type\":\"Matching\",\"value\":{\"type\":\"HasSubtype\",\"value\":\"Flagbearer\"}},\"kind\":\"Spell\",\"stance\":\"OneMustBeChosen\"} "
  -- Wall of Shadows' "can't be the target of spells that can target only
  -- Walls".
  Spec.it s "canTargetOnly" $
    CommonSpec.assertCodec
      s
      (TargetRestriction.codec Affected.codec)
      ( TargetRestriction.MkTargetRestriction
          { TargetRestriction.affected = Affected.Matching Filter.IsSource,
            TargetRestriction.kind = StackObjectKind.Spell,
            TargetRestriction.aimers = Filter.And [],
            TargetRestriction.canTargetOnly = Just (Filter.HasSubtype (Subtype.Listed ListedSubtype.Wall)),
            TargetRestriction.stance = TargetStance.CantBeChosen
          }
      )
      " {\"affected\":{\"type\":\"Matching\",\"value\":{\"type\":\"IsSource\"}},\"canTargetOnly\":{\"type\":\"HasSubtype\",\"value\":\"Wall\"},\"kind\":\"Spell\"} "
