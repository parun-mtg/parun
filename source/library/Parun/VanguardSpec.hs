{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- The vanguard cases no scenario can express: a synthetic combat restriction
-- read through Parun.Engine.Combat's legality calls, and a departed vanguard's
-- last-known record, which no rule lets a game reach (CR 313.2). Every other
-- vanguard behaviour, game-start triggers and actions, restarts and subgames
-- included, is a scenario under data/scenarios/vanguard.
module Parun.VanguardSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Event.Leave as Event
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Vanguard as Vanguard
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Combat as Combat.Type
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- A deck of thirty Mountains, plus whichever vanguard card the case brings.
deckOf :: Printing.Printing -> Maybe Printing.Printing -> Deck.Deck
deckOf mountain vanguard =
  Deck.MkDeck
    { Deck.cards = Map.singleton mountain 30,
      Deck.commander = Map.empty,
      Deck.vanguard = vanguard,
      Deck.dungeons = Set.empty,
      Deck.sideboard = Map.empty,
      Deck.conspiracies = Map.empty,
      Deck.sideDecks = Map.empty,
      Deck.stickerSheets = Seq.empty,
      Deck.draftNotes = Map.empty,
      Deck.exiledBeforeGame = Map.empty
    }

-- Alice brings `vanguard`, bob brings none. Bob's deck is built too, so his
-- library is stocked for the opening draws (CR 104.3c would otherwise deck him)
-- and he is the in-board control for every per-player assertion.
built :: Printing.Printing -> Maybe Printing.Printing -> GameState.GameState
built mountain vanguard =
  S.runPure S.identityAnswer (Setup.emptyGame S.bothPlayers) $ do
    Setup.createDeck S.alice (deckOf mountain vanguard)
    Setup.createDeck S.bob (deckOf mountain Nothing)

-- `built`'s board moved into a declare-attackers step with alice active and bob
-- defending, which is Support.combatBoardOf's shape -- rebuilt here rather than
-- called, because that fixture starts from an empty game and this one has to keep
-- the command zone Setup.createDeck filled.
declaringAttackers :: GameState.GameState -> GameState.GameState
declaringAttackers gs =
  gs
    { GameState.turn =
        (GameState.turn gs)
          { TurnRegisters.activePlayer = S.alice,
            TurnRegisters.phase = Phase.Combat CombatStep.DeclareAttackers,
            TurnRegisters.combat = Combat.emptyCombat {Combat.Type.defenders = [S.bob]}
          }
    }

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Vanguard" $ do
  -- CR 902.7 / CR 313.4, fourth kind: a combat restriction. No printed vanguard
  -- states one -- every vanguard whose text names attacking or blocking either
  -- grants a keyword (Lyna's shadow, Two-Headed Giant of Foriys Avatar's menace),
  -- pumps (Goblin Warchief Avatar), or states a CR 509.1c REQUIREMENT rather than
  -- a restriction (Sisters of Stone Death Avatar's "must be blocked if able"),
  -- checked over Scryfall's whole `t:vanguard` list on 2026-09-01 -- so the
  -- producer is synthetic, which CR 313.4's "any number of static ... abilities"
  -- is what permits.
  Spec.it s "CR 902.7 a vanguard's combat restriction functions from the command zone" $ do
    mountain <- S.printingOf s registry "Mountain"
    piker <- S.printingOf s registry "Goblin Piker"
    avatar <- S.printingOf s registry "Synthetic Pacifist Avatar"
    let place vanguard =
          let (mine, placed) = S.addPermanent piker S.alice (built mountain vanguard)
           in (mine, declaringAttackers placed)
        (barred, board) = place (Just avatar)
        (free, control) = place Nothing
    Spec.assertBool s (not (Combat.legalAttackDeclaration S.alice [barred] board)) "CR 508.1c: her Piker may not be declared attacking"
    Spec.assertBool s (Combat.legalAttackDeclaration S.alice [free] control) "and may on the board that differs only in the vanguard"
    Spec.assertBool s (not (Combat.canAttack S.alice barred board)) "so it is not a CR 508.1a candidate either"
    Spec.assertEqWith s "where without the vanguard it is the one offered" (Combat.legalAttackers S.alice control) [free]

  -- CR 113.6p / 608.2h: an object's record keeps the home its unstated
  -- abilities functioned in, which Count.lastKnownView reads. No rule moves a
  -- vanguard out of the command zone (CR 313.2), so Event.forgetObject stands
  -- in for a plane's planeswalk away (Planechase.toBottom), which files the same
  -- record. The control is that record with only its home rewritten to CR
  -- 113.6's battlefield default.
  Spec.it s "CR 113.6p a departed vanguard's record keeps its as-long-as activated ability" $ do
    mountain <- S.printingOf s registry "Mountain"
    relic <- S.printingOf s registry "Darksteel Relic"
    avatar <- S.printingOf s registry "Synthetic Steward Avatar"
    let (_, placed) = S.addPermanent relic S.alice (built mountain (Just avatar))
    case Vanguard.vanguardOf S.alice placed of
      Nothing -> Spec.assertFailure s "alice has no vanguard"
      Just steward -> do
        let gone = Event.forgetObject placed steward
            control = gone {GameState.snapshots = (GameState.snapshots gone) {Snapshots.lastKnown = Map.adjust (\lk -> lk {LastKnown.home = Zone.Battlefield}) steward (Snapshots.lastKnown (GameState.snapshots gone))}}
            hasOne g = fmap (not . Foldable.null . Filter.activatedAbilityCosts) (Projection.viewWithLastKnownAnywhere g steward)
        Spec.assertBool s (hasOne gone == Just True) "CR 608.2h: the record's view has the activated ability"
        Spec.assertBool s (hasOne control == Just False) "and the same record with a battlefield home does not"
