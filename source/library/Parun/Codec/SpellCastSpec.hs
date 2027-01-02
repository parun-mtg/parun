{-# LANGUAGE Safe #-}

module Parun.Codec.SpellCastSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.SpellCast as SpellCast
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Copies as Copies
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SpellCast" $ do
  -- Prowess's shape (Monastery Swiftspear): every turn.
  Spec.it s "MkSpellCast, an unscoped window" $
    CommonSpec.assertCodec
      s
      SpellCast.codec
      ( SpellCast.MkSpellCast
          { SpellCast.spell = ActingPermanent.Matching (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)),
            SpellCast.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer),
            SpellCast.zone = Nothing,
            SpellCast.ordinal = Nothing,
            SpellCast.comparison = Comparison.Exactly,
            SpellCast.phase = Nothing,
            SpellCast.copies = Copies.NoCopies,
            SpellCast.while = Nothing,
            SpellCast.thisWay = False,
            SpellCast.additionalCost = False
          }
      )
      " {\"spell\":{\"type\":\"Matching\",\"value\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}}},\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}}} "
  -- Brineborn Cutthroat's "during an opponent's turn". The scope is REQUIRED,
  -- for the reason Parun.Codec.StepBegins gives.
  Spec.it s "MkSpellCast, an opponent's-turn window" $
    CommonSpec.assertCodec
      s
      SpellCast.codec
      ( SpellCast.MkSpellCast
          { SpellCast.spell = ActingPermanent.Matching (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)),
            SpellCast.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.Opponent),
            SpellCast.zone = Nothing,
            SpellCast.ordinal = Nothing,
            SpellCast.comparison = Comparison.Exactly,
            SpellCast.phase = Nothing,
            SpellCast.copies = Copies.NoCopies,
            SpellCast.while = Nothing,
            SpellCast.thisWay = False,
            SpellCast.additionalCost = False
          }
      )
      " {\"spell\":{\"type\":\"Matching\",\"value\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}}},\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"Opponent\"}}} "
  -- Harness the Storm's "from your hand". The zone is ELIDED when absent, which
  -- the two cases above pin; here it is written, which is what pins the key.
  Spec.it s "MkSpellCast, a window naming the zone the cast came from" $
    CommonSpec.assertCodec
      s
      SpellCast.codec
      ( SpellCast.MkSpellCast
          { SpellCast.spell = ActingPermanent.Matching (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)),
            SpellCast.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer),
            SpellCast.zone = Just Zone.Hand,
            SpellCast.ordinal = Nothing,
            SpellCast.comparison = Comparison.Exactly,
            SpellCast.phase = Nothing,
            SpellCast.copies = Copies.NoCopies,
            SpellCast.while = Nothing,
            SpellCast.thisWay = False,
            SpellCast.additionalCost = False
          }
      )
      " {\"spell\":{\"type\":\"Matching\",\"value\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}}},\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}},\"zone\":\"Hand\"} "
  -- Clarion Spirit's "your second spell each turn". The ordinal is ELIDED when
  -- absent, which the three cases above pin; here it is written.
  Spec.it s "MkSpellCast, a window naming which cast of the turn" $
    CommonSpec.assertCodec
      s
      SpellCast.codec
      ( SpellCast.MkSpellCast
          { SpellCast.spell = ActingPermanent.Matching (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)),
            SpellCast.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer),
            SpellCast.zone = Nothing,
            SpellCast.ordinal = Just 2,
            SpellCast.comparison = Comparison.Exactly,
            SpellCast.phase = Nothing,
            SpellCast.copies = Copies.NoCopies,
            SpellCast.while = Nothing,
            SpellCast.thisWay = False,
            SpellCast.additionalCost = False
          }
      )
      " {\"spell\":{\"type\":\"Matching\",\"value\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}}},\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}},\"ordinal\":2} "
  -- Ichneumon Druid's "other than the first instant spell that player casts
  -- each turn": the comparison, elided when Exactly.
  Spec.it s "MkSpellCast, a window comparing which cast of the turn" $
    CommonSpec.assertCodec
      s
      SpellCast.codec
      ( SpellCast.MkSpellCast
          { SpellCast.spell = ActingPermanent.Matching (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)),
            SpellCast.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer),
            SpellCast.zone = Nothing,
            SpellCast.ordinal = Just 2,
            SpellCast.comparison = Comparison.AtLeast,
            SpellCast.phase = Nothing,
            SpellCast.copies = Copies.NoCopies,
            SpellCast.while = Nothing,
            SpellCast.thisWay = False,
            SpellCast.additionalCost = False
          }
      )
      " {\"spell\":{\"type\":\"Matching\",\"value\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"Opponent\"}}},\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}},\"ordinal\":2,\"comparison\":\"AtLeast\"} "
  Spec.it s "rejects a comparison with no ordinal" $
    Spec.assertBool
      s
      (Either.isLeft (Common.parse (Text.pack " {\"spell\":{\"type\":\"Self\"},\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}},\"comparison\":\"AtLeast\"} ") >>= Codec.decode SpellCast.codec))
      "expected a decode failure"
  Spec.it s "rejects an ordinal counting casts an additional cost was paid for" $
    Spec.assertBool
      s
      (Either.isLeft (Common.parse (Text.pack " {\"spell\":{\"type\":\"Self\"},\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}},\"ordinal\":2,\"additionalCost\":true} ") >>= Codec.decode SpellCast.codec))
      "expected a decode failure"
  -- Zuko, Firebending Master's "during combat", elided when absent like the
  -- ordinal.
  Spec.it s "MkSpellCast, a window naming the phase" $
    CommonSpec.assertCodec
      s
      SpellCast.codec
      ( SpellCast.MkSpellCast
          { SpellCast.spell = ActingPermanent.Matching (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)),
            SpellCast.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer),
            SpellCast.zone = Nothing,
            SpellCast.ordinal = Nothing,
            SpellCast.comparison = Comparison.Exactly,
            SpellCast.phase = Just PhaseSelector.CombatPhase,
            SpellCast.copies = Copies.NoCopies,
            SpellCast.while = Nothing,
            SpellCast.thisWay = False,
            SpellCast.additionalCost = False
          }
      )
      " {\"spell\":{\"type\":\"Matching\",\"value\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}}},\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}},\"phase\":{\"type\":\"CombatPhase\"}} "
  -- Magecraft's "or copy", elided when absent like the phase.
  Spec.it s "MkSpellCast, a window that copies fire too" $
    CommonSpec.assertCodec
      s
      SpellCast.codec
      ( SpellCast.MkSpellCast
          { SpellCast.spell = ActingPermanent.Matching (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)),
            SpellCast.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer),
            SpellCast.zone = Nothing,
            SpellCast.ordinal = Nothing,
            SpellCast.comparison = Comparison.Exactly,
            SpellCast.phase = Nothing,
            SpellCast.copies = Copies.AlsoCopies,
            SpellCast.while = Nothing,
            SpellCast.thisWay = False,
            SpellCast.additionalCost = False
          }
      )
      " {\"spell\":{\"type\":\"Matching\",\"value\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}}},\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}},\"copies\":\"AlsoCopies\"} "
  -- Social Snub's "while you control a creature", elided when absent.
  Spec.it s "MkSpellCast, a window holding a state" $
    CommonSpec.assertCodec
      s
      SpellCast.codec
      ( SpellCast.MkSpellCast
          { SpellCast.spell = ActingPermanent.Self,
            SpellCast.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer),
            SpellCast.zone = Nothing,
            SpellCast.ordinal = Nothing,
            SpellCast.comparison = Comparison.Exactly,
            SpellCast.phase = Nothing,
            SpellCast.copies = Copies.NoCopies,
            SpellCast.while = Just (Condition.Compares (Compares.MkCompares (Quantity.Literal 0) Comparison.Exactly (Quantity.Literal 0))),
            SpellCast.thisWay = False,
            SpellCast.additionalCost = False
          }
      )
      " {\"spell\":{\"type\":\"Self\"},\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}},\"while\":{\"type\":\"Compares\",\"value\":{\"measured\":{\"type\":\"Literal\",\"value\":0},\"comparison\":\"Exactly\",\"threshold\":{\"type\":\"Literal\",\"value\":0}}}} "
  -- The Fourth Doctor's "when you do" (CR 607.2h), elided when False.
  Spec.it s "MkSpellCast, a window on the bearer's own permission" $
    CommonSpec.assertCodec
      s
      SpellCast.codec
      (SpellCast.matching (Filter.And [])) {SpellCast.thisWay = True}
      " {\"spell\":{\"type\":\"Matching\",\"value\":{\"type\":\"And\",\"value\":[]}},\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}},\"thisWay\":true} "
  -- Spare Changeling's "pay an additional cost while casting a spell" (CR 118.8).
  Spec.it s "MkSpellCast, a window on an additional cost paid" $
    CommonSpec.assertCodec
      s
      SpellCast.codec
      (SpellCast.matching (Filter.And [])) {SpellCast.additionalCost = True}
      " {\"spell\":{\"type\":\"Matching\",\"value\":{\"type\":\"And\",\"value\":[]}},\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}},\"additionalCost\":true} "
