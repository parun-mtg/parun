{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- CR 702.158e's "same sector" (Filter.Shares Sector Source) read for a
-- creature in no sector while Space Beleren is on the battlefield, a state CR
-- 704.5u never leaves standing at a prompt, so no scenario can build it. The
-- rest of space sculptor is in data/scenarios/space-sculptor/.
module Parun.SpaceSculptorSpec where

import qualified Data.Functor.Identity as Identity
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.TurnRegisters as TurnRegisters

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "SpaceSculptor" $ do
  -- The +1, read through Combat.pairAllowed, CR 509.1c's "able to block", with
  -- creatures placed after it with no settle between, so CR 704.5u has not yet
  -- given them a sector: alice's as an attacker, bob's as a blocker. The rule's
  -- "creatures in each sector" leaves the first unrestricted; the second shares
  -- no sector with alice's alpha one.
  Spec.it s "CR 702.158e after Space Beleren's +1 a creature in no sector is unrestricted as an attacker and barred as a blocker" $ do
    (board0, beleren, bears) <- belerenBoard s registry 3
    let (mine, g1) = S.addPermanent bears S.alice board0
        (bobsAlpha, g2) = S.addPermanent bears S.bob g1
        (bobsBeta, board) = S.addPermanent bears S.bob g2
    withAbilities s registry $ \(plus1, _, _) -> do
      let picks = Map.fromList [(mine, Designation.AlphaSector), (bobsAlpha, Designation.AlphaSector), (bobsBeta, Designation.BetaSector)]
          sectored = run picks board Engine.settleForPriority
          restricted = run picks sectored (Activate.activateAbility S.alice beleren plus1 >> Stack.resolveTop >> Engine.settleForPriority)
          (loose, withLoose) = S.addPermanent bears S.alice restricted
          (bobsLoose, withBoth) = S.addPermanent bears S.bob withLoose
          ableAgainst attacker blocker = Combat.pairAllowed [bobsAlpha, bobsBeta, bobsLoose] [mine, loose] blocker attacker withBoth
      Spec.assertEqWith s "an attacker in no sector may still be blocked by any creature" (fmap (ableAgainst loose) [bobsAlpha, bobsBeta, bobsLoose]) [True, True, True]
      Spec.assertEqWith s "a creature in no sector may not block the alpha attacker" (ableAgainst mine bobsLoose) False

-- Answers every sector prompt from `picks` by the creature CR 704.5u assigns.
-- Everything else is S.identityAnswer.
sectoring :: Map.Map ObjectId.ObjectId Designation.Designation -> Prompt.Prompt r -> Identity.Identity r
sectoring picks p = case p of
  Prompt.ChooseDesignation _ _ oid offered -> pure (Maybe.fromMaybe (NonEmpty.head offered) (Map.lookup oid picks))
  _ -> pure (S.identityAnswer p)

run :: Map.Map ObjectId.ObjectId Designation.Designation -> GameState.GameState -> Game.Type.Game a -> GameState.GameState
run picks gs game = snd (Identity.runIdentity (Engine.runGame (sectoring picks) gs game))

-- A two-seat board in alice's main phase with her priority, holding only Space
-- Beleren with `loyalty` loyalty counters; the Grizzly Bears printing comes
-- back for the caller to place.
belerenBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Natural.Natural -> m (GameState.GameState, ObjectId.ObjectId, Printing.Printing)
belerenBoard s registry loyalty = do
  beleren <- S.printingOf s registry "Space Beleren"
  bears <- S.printingOf s registry "Grizzly Bears"
  let (belerenId, placed) = S.addPermanent beleren S.alice (S.landsInPlay bears 0)
  pure
    ( (withLoyalty loyalty belerenId placed)
        { GameState.turn =
            (GameState.turn (withLoyalty loyalty belerenId placed))
              { TurnRegisters.phase = Phase.PrecombatMain,
                TurnRegisters.activePlayer = S.alice,
                TurnRegisters.priority = Just S.alice
              }
        },
      belerenId,
      bears
    )

-- CR 306.5b's loyalty counters, which S.addPermanent's direct placement does
-- not give: without them CR 704.5i buries the Beleren on the first pass.
withLoyalty :: Natural.Natural -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
withLoyalty loyalty oid gs = gs {GameState.objects = Map.adjust (\o -> o {Object.counters = Map.singleton CounterKind.Loyalty loyalty}) oid (GameState.objects gs)}

-- Space Beleren's three loyalty abilities, in printed order.
withAbilities :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> ((Ability, Ability, Ability) -> m ()) -> m ()
withAbilities s registry k = do
  beleren <- S.printingOf s registry "Space Beleren"
  case Face.activatedAbilities (S.combinedFace beleren) of
    [plus1, minus1, minus5] -> k (plus1, minus1, minus5)
    _ -> Spec.assertFailure s "Space Beleren should print three loyalty abilities"

type Ability = ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)
