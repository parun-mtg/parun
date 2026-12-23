{-# LANGUAGE Safe #-}

module Parun.Codec.CastingRestrictionSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CastingRestriction as CastingRestriction
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastingRestriction as CastingRestriction
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.DuringPhase as DuringPhase
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.Hybrid as Hybrid
import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SpellTally as SpellTally
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.XConfinement as XConfinement
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CastingRestriction" $ do
  -- Rally the Troops' "only during the declare attackers step" (CR 500.1), cast
  -- by the DEFENDING player, so its scope is every turn.
  Spec.it s "DuringPhase, Rally the Troops' declare attackers step on any turn" $
    CommonSpec.assertCodec
      s
      CastingRestriction.codec
      ( CastingRestriction.DuringPhase
          DuringPhase.MkDuringPhase
            { DuringPhase.window = PhaseSelector.Step (Phase.Combat CombatStep.DeclareAttackers),
              DuringPhase.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)
            }
      )
      " {\"type\":\"DuringPhase\",\"value\":{\"window\":{\"type\":\"Step\",\"value\":{\"type\":\"Combat\",\"value\":\"DeclareAttackers\"}},\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}}}} "
  -- Necrologia's "only during your end step" (CR 512.1, CR 109.5): a different
  -- window AND a different scope, so neither key is defaulted past.
  Spec.it s "DuringPhase, Necrologia's own end step" $
    CommonSpec.assertCodec
      s
      CastingRestriction.codec
      ( CastingRestriction.DuringPhase
          DuringPhase.MkDuringPhase
            { DuringPhase.window = PhaseSelector.Step (Phase.Ending EndingStep.EndStep),
              DuringPhase.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)
            }
      )
      " {\"type\":\"DuringPhase\",\"value\":{\"window\":{\"type\":\"Step\",\"value\":{\"type\":\"Ending\",\"value\":\"EndStep\"}},\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}}}} "
  -- The third scope, and a whole-phase window: no card prints it on a CAST yet,
  -- so this is the codec's own coverage of the axis the arm gained.
  Spec.it s "DuringPhase, a whole-phase window on an opponent's turn" $
    CommonSpec.assertCodec
      s
      CastingRestriction.codec
      ( CastingRestriction.DuringPhase
          DuringPhase.MkDuringPhase
            { DuringPhase.window = PhaseSelector.CombatPhase,
              DuringPhase.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.Opponent)
            }
      )
      " {\"type\":\"DuringPhase\",\"value\":{\"window\":{\"type\":\"CombatPhase\"},\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"Opponent\"}}}} "
  -- Siren's Call's "during an opponent's turn" (CR 102.1).
  Spec.it s "DuringTurn" $
    CommonSpec.assertCodec
      s
      CastingRestriction.codec
      (CastingRestriction.DuringTurn (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.Opponent)))
      " {\"type\":\"DuringTurn\",\"value\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"Opponent\"}}} "
  -- Serra Avenger's "your first, second, or third turns of the game" (CR 601.3).
  Spec.it s "NotDuringFirstTurns" $
    CommonSpec.assertCodec
      s
      CastingRestriction.codec
      (CastingRestriction.NotDuringFirstTurns 3)
      " {\"type\":\"NotDuringFirstTurns\",\"value\":3} "
  Spec.it s "AttackedThisStep" $
    CommonSpec.assertCodec
      s
      CastingRestriction.codec
      CastingRestriction.AttackedThisStep
      " {\"type\":\"AttackedThisStep\"} "
  -- Curtain of Light's "only during combat after blockers are declared"
  -- (CR 506.8b).
  Spec.it s "AfterBlockersDeclared" $
    CommonSpec.assertCodec
      s
      CastingRestriction.codec
      CastingRestriction.AfterBlockersDeclared
      " {\"type\":\"AfterBlockersDeclared\"} "
  -- Jabari's Influence's "only after combat" (CR 506.8, 506.8d).
  Spec.it s "AfterCombat" $
    CommonSpec.assertCodec
      s
      CastingRestriction.codec
      CastingRestriction.AfterCombat
      " {\"type\":\"AfterCombat\"} "
  -- Blood Frenzy's "only before the combat damage step" (CR 506.8, 506.8d).
  Spec.it s "BeforeStep" $
    CommonSpec.assertCodec
      s
      CastingRestriction.codec
      (CastingRestriction.BeforeStep (Phase.Combat CombatStep.CombatDamage))
      " {\"type\":\"BeforeStep\",\"value\":{\"type\":\"Combat\",\"value\":\"CombatDamage\"}} "
  -- Panic's "during combat before blockers are declared" (CR 506.8b, 506.8c).
  Spec.it s "DuringCombatBefore" $
    CommonSpec.assertCodec
      s
      CastingRestriction.codec
      (CastingRestriction.DuringCombatBefore CombatStep.DeclareBlockers)
      " {\"type\":\"DuringCombatBefore\",\"value\":\"DeclareBlockers\"} "
  -- CR 601.3 over a fact about the game: Illusory Angel's "Cast this spell only
  -- if you've cast another spell this turn".
  Spec.it s "OnlyIf, Illusory Angel's another spell this turn" $
    CommonSpec.assertCodec
      s
      CastingRestriction.codec
      ( CastingRestriction.OnlyIf
          ( Condition.Compares
              Compares.MkCompares
                { Compares.measured = Quantity.SpellsCast SpellTally.MkSpellTally {SpellTally.player = PlayerRef.Relative PlayerRelation.You, SpellTally.turn = WhichTurn.ThisTurn},
                  Compares.comparison = Comparison.AtLeast,
                  Compares.threshold = Quantity.Literal 1
                }
          )
      )
      " {\"type\":\"OnlyIf\",\"value\":{\"type\":\"Compares\",\"value\":{\"comparison\":\"AtLeast\",\"measured\":{\"type\":\"SpellsCast\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}},\"threshold\":{\"type\":\"Literal\",\"value\":1}}}} "
  -- Haakon, Stromgald Scourge's "but not from anywhere else" (CR 113.6f).
  Spec.it s "OnlyFrom" $
    CommonSpec.assertCodec
      s
      CastingRestriction.codec
      (CastingRestriction.OnlyFrom Zone.Graveyard)
      " {\"type\":\"OnlyFrom\",\"value\":\"Graveyard\"} "
  -- Soul Burn's "Spend only black and/or red mana on X" (CR 601.2h).
  Spec.it s "SpendOnlyOnX" $
    CommonSpec.assertCodec
      s
      CastingRestriction.codec
      (CastingRestriction.SpendOnlyOnX (XConfinement.EachAs (ManaSymbol.Hybrid (Hybrid.MkHybrid (ManaType.Colored Color.Black) (ManaType.Colored Color.Red)))))
      " {\"type\":\"SpendOnlyOnX\",\"value\":{\"type\":\"EachAs\",\"value\":{\"type\":\"Hybrid\",\"value\":{\"left\":{\"type\":\"Colored\",\"value\":\"Black\"},\"right\":{\"type\":\"Colored\",\"value\":\"Red\"}}}}} "
  -- Emblazoned Golem's colored mana, at most one of each color (CR 601.2h).
  Spec.it s "SpendOnlyOnX OneOfEachColor" $
    CommonSpec.assertCodec
      s
      CastingRestriction.codec
      (CastingRestriction.SpendOnlyOnX XConfinement.OneOfEachColor)
      " {\"type\":\"SpendOnlyOnX\",\"value\":{\"type\":\"OneOfEachColor\"}} "
  -- Myr Superion's "Spend only mana produced by creatures to cast this spell"
  -- (CR 601.2h).
  Spec.it s "SpendOnly" $
    CommonSpec.assertCodec
      s
      CastingRestriction.codec
      (CastingRestriction.SpendOnly (ManaSpecification.ProducedBy (Set.singleton (ProductionTag.CardType CardType.Creature))))
      " {\"type\":\"SpendOnly\",\"value\":{\"type\":\"ProducedBy\",\"value\":[{\"CardType\":\"Creature\"}]}} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s CastingRestriction.codec
