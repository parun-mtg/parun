{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers: Parun.Types.ObjectRestriction's Sacrifice action, the set
-- Parun.Engine.ObjectRestriction answers, and the place that set is
-- subtracted for every offer (Parun.Engine.Replacement.sacrificeCandidates).
-- The owner atom and the prohibition's offers and instructions are the
-- scenarios under data/scenarios/object-restriction; what stays here is
-- Zurgo's gate on one step of one player's turn.
module Parun.ObjectRestrictionSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Keyword as Engine.Keyword
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.TurnRegisters as TurnRegisters

-- "a creature", the criterion Village Rites' additional cost and Diabolic Edict's
-- effect both carry.
anyCreature :: Filter.Filter Keyword.Keyword
anyCreature = Filter.HasCardType CardType.Creature

-- Which of alice's permanents she may sacrifice for "a creature" right now --
-- the offer Prompt.ChooseSacrifices is built from, and the count CR 118.3 reads.
offered :: GameState.GameState -> [ObjectId.ObjectId]
offered = Replacement.sacrificeCandidates (Just S.alice) Map.empty S.alice Nothing anyCreature

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "ObjectRestriction" $ zurgoSpec s registry

-- CR 613.11 / 613.1f: a rule ability a STATIC ability grants, gated to one step
-- of one player's turn (CR 500.1, CR 109.5). Zurgo, Thunder's Decree's "During
-- your end step, Warrior tokens you control have 'This token can't be
-- sacrificed.'" The scenario zurgo-end-step-spares-mobilized-warriors proves the
-- grant at gameplay level; this group proves the gate's two conjuncts, on three
-- boards differing only in the phase and the active player.
zurgoSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
zurgoSpec s registry =
  Spec.describe s "Zurgo" . Spec.it s "CR 500.1 / 109.5 whole card: Zurgo's Warrior token is spared only during alice's end step" $ do
    zurgo <- S.printingOf s registry "Zurgo, Thunder's Decree"
    let (_, g0) = S.addPermanent zurgo S.alice (Setup.emptyGame S.bothPlayers)
        (token, g1) = S.addToken Engine.Keyword.warriorToken S.alice g0
        at active phase =
          g1
            { GameState.turn =
                (GameState.turn g1)
                  { TurnRegisters.activePlayer = active,
                    TurnRegisters.phase = phase
                  }
            }
        endStep = Phase.Ending EndingStep.EndStep
    -- The control: the grant reaches the token where the gate holds.
    Spec.assertBool s (Foldable.notElem token (offered (at S.alice endStep))) "alice's end step: the token is not offered"
    Spec.assertBool s (Foldable.elem token (offered (at S.alice Phase.PostcombatMain))) "alice's main phase: the token is offered"
    Spec.assertBool s (Foldable.elem token (offered (at S.bob endStep))) "bob's end step: the token is offered"
