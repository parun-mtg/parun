{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers CR 717.2a's reading of the "activate only if this Class is level N-1"
-- rider as a RESTRICTION and not ActivatedAbility.condition's grant gate, which
-- would make the bar absent below the level rather than present and prohibited
-- (CR 602.5 prohibits activating an ability the object still HAS). barsHadSpec
-- below is what tells the two readings apart, through a synthetic reader no
-- printing matches. The rest of CR 717 (the top section's tax, the level ladder,
-- the sorcery-speed rider, CR 717.2c's mana) is data/scenarios/class/.
module Parun.ClassSpec where

import qualified Data.Map.Strict as Map
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.ClassLevel as ClassLevel
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Printing as Printing

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Class" $ do
  barsHadSpec s registry

-- CR 717.2b's mark itself, which no characteristic reports. Nothing is a Class
-- that has never been levelled, which CR 717.2d then reads as level 1 -- the
-- default lives at Parun.Engine.Quantity's read and deliberately not here.
levelOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe ClassLevel.ClassLevel
levelOf oid gs = Game.lookupObject oid gs >>= Object.classLevel

-- CR 717.2b's designation, written straight onto the permanent.
atLevel :: ObjectId.ObjectId -> Natural.Natural -> GameState.GameState -> GameState.GameState
atLevel oid level gs =
  gs
    { GameState.objects =
        Map.adjust (\o -> o {Object.classLevel = Just (ClassLevel.MkClassLevel level)}) oid (GameState.objects gs)
    }

-- CR 717.2a's rider is "Activate only if this Class is level N-1", and CR 602.5
-- makes that a prohibition on activating an ability the object HAS. The other
-- reading -- ActivatedAbility.condition, which GRANTS the bar only at level N-1 --
-- refuses the same activations, so the two come apart only where a card reads the
-- abilities an object has rather than what it may do (CR 602.1).
--
-- Paladin Class at level THREE is where they differ most sharply: its ladder is
-- spent, so under the grant gate neither bar is among its abilities and the Class
-- has none, while rule 717.2a leaves both bars on it, prohibited.
--
-- Synthetic Ability Audit is the reader -- "Creatures get +1/+0 for each permanent
-- with an activated ability that isn't a mana ability", which is
-- Filter.HasActivatedAbility (Just NonManaAbility) over the battlefield. Synthetic because no
-- printing asks that question of an enchantment: Tsabo's Web and Ravager Wurm ask
-- it of LANDS, Magewright's Stone of a creature, and Zirda, the Dawnwaker of the
-- CARDS in a starting deck, which Parun.Engine.Projection.View.viewOfCard answers
-- off the printed face with no gate to apply, so both readings agree there. The
-- Enigma Jewel's craft, "four or more nonlands with activated abilities", asks
-- Filter.HasActivatedAbility Nothing of a permanent, and is the real card that can
-- replace this one.
--
-- bob owns the Piker so that Paladin Class's own level-2 section -- "Creatures you
-- control get +1/+1" -- cannot reach it, leaving the audit the only thing that
-- moves a number; and the audit moves POWER only, so a modification landing on
-- both axes could not pass for it. No land is on the board, so nothing but the
-- Class can carry an activated ability of any kind.
barsHadSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
barsHadSpec s registry = Spec.describe s "Bars the Class has" $ do
  Spec.it s "CR 717.2a / CR 602.1 a Class has its level bars at every level, activatable or not" $ do
    audit <- S.printingOf s registry "Synthetic Ability Audit"
    paladinClass <- S.printingOf s registry "Paladin Class"
    piker <- S.printingOf s registry "Goblin Piker"
    let (topClass, topPiker, topBoard) = auditBoard audit paladinClass piker (Just 3)
        (_, freshPiker, freshBoard) = auditBoard audit paladinClass piker (Just 1)
        (_, lonePiker, loneBoard) = auditBoard audit paladinClass piker Nothing
    Spec.assertEqWith
      s
      "CR 717.2a: bob's Piker is 3/1, the audit counting a level-3 Class whose bars are all prohibited"
      (S.powerToughnessOf topPiker topBoard)
      (Just (3, 1))
    Spec.assertEqWith
      s
      "CR 717.2a: a level-1 Class, whose first bar IS activatable, is counted the same"
      (S.powerToughnessOf freshPiker freshBoard)
      (Just (3, 1))
    Spec.assertEqWith
      s
      "the same board without the Class: the audit counts nothing and the Piker is its printed 2/1"
      (S.powerToughnessOf lonePiker loneBoard)
      (Just (2, 1))
    Spec.assertEqWith s "CR 717.2b: the first board's Class is at level 3" (fmap (\x -> levelOf x topBoard) topClass) (Just (Just (ClassLevel.MkClassLevel 3)))

-- alice's audit and bob's Piker, plus alice's Class at the given level when there
-- is one. The three boards differ in exactly one thing apiece: whether the Class
-- is there at all, and what level it is at. The level is WRITTEN rather than
-- climbed, there being no mana here to climb with, and the case asserts it.
auditBoard :: Printing.Printing -> Printing.Printing -> Printing.Printing -> Maybe Natural.Natural -> (Maybe ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
auditBoard audit paladinClass piker level =
  let (_, withAudit) = S.addPermanent audit S.alice (Setup.emptyGame S.bothPlayers)
      (pikerId, withPiker) = S.addPermanent piker S.bob withAudit
   in case level of
        Nothing -> (Nothing, pikerId, withPiker)
        Just n ->
          let (classId, withClass) = S.addPermanent paladinClass S.alice withPiker
           in (Just classId, pikerId, atLevel classId n withClass)
