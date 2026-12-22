{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Engine.Projection.replacementsAffecting over CR 113.6b: which zone a
-- card's PRINTED replacement row functions from, and what the walks past the
-- battlefield and the command zone gather. The CR 616.1 loop those rows are fed
-- to is Parun.ReplacementSpec. The command zone's own walk is
-- Parun.CommanderSpec.s, which is where a board with a commander on it is built.
module Parun.ZoneReplacementSpec where

import qualified Data.Foldable as Foldable
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Zone as Zone

-- The Nexus of Fate, Gravebane Zombie, Darkblast and The Necrobloom cases are
-- scenarios, data/scenarios/zone-replacement/.

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Replacement" $ do
  -- CR 113.6b's gate, as a pair of boards differing in
  -- one thing: Rest in Peace's row states NO zone, so CR 113.6's default leaves it
  -- functioning on the battlefield and nowhere else. The enchantment is bob's and
  -- the dying creature alice's, so one graveyard holds the card and the other the
  -- creature.
  Spec.it s "CR 113.6b a row stating no zone does not function from a graveyard" $ do
    restInPeace <- S.printingOf s registry "Rest in Peace"
    piker <- S.printingOf s registry "Goblin Piker"
    let (pikerId, base) = S.addPermanent piker S.alice (Setup.emptyGame S.bothPlayers)
        inGraveyard = snd (S.addGraveyardCard restInPeace S.bob base)
        onBattlefield = snd (S.addPermanent restInPeace S.bob base)
        binned st = S.runPure S.identityAnswer st (Event.changeZone Settle.none pikerId Zone.Graveyard)
    Spec.assertEqWith s "the CARD in a graveyard replaces nothing: the creature reaches its owner's graveyard" (Foldable.length (Game.zoneMembers Zone.Graveyard S.alice (binned inGraveyard))) 1
    Spec.assertEqWith s "and nothing was exiled" (Foldable.length (Game.zoneMembers Zone.Exile S.alice (binned inGraveyard))) 0
    Spec.assertEqWith s "CR 113.6's default: the same enchantment on the battlefield exiles it instead" (Foldable.length (Game.zoneMembers Zone.Exile S.alice (binned onBattlefield))) 1
    Spec.assertEqWith s "so that graveyard is empty" (Foldable.length (Game.zoneMembers Zone.Graveyard S.alice (binned onBattlefield))) 0
  -- The other half of that default, as a pair of boards differing in one thing:
  -- CR 113.6's first sentence reaches an INSTANT OR SORCERY spell, and a
  -- permanent spell's abilities are left functioning on the battlefield. Read off
  -- the card types, which is the classification Parun.Engine.Projection.fromSpell
  -- already reads for a static ability.
  --
  -- Anafenza, the Foremost ({W}{B}{G} Legendary Creature -- Human Soldier, "If a
  -- nontoken creature an opponent owns would die or a creature card not on the
  -- battlefield would be put into an opponent's graveyard, exile that card
  -- instead" -- checked against Scryfall, 2026-09-01) states no zone, so the
  -- board that gathers her row and the board that does not are the same card in
  -- two zones. bob's Piker is the victim on both, since her row is scoped to an
  -- opponent's graveyard.
  Spec.it s "CR 113.6 a creature spell's row stating no zone does not function from the stack" $ do
    anafenza <- S.printingOf s registry "Anafenza, the Foremost"
    piker <- S.printingOf s registry "Goblin Piker"
    let (pikerId, base) = S.addPermanent piker S.bob (Setup.emptyGame S.bothPlayers)
        onStack = snd (S.spellOnStack anafenza S.alice base)
        onBattlefield = snd (S.addPermanent anafenza S.alice base)
        binned st = S.runPure S.identityAnswer st (Event.changeZone Settle.none pikerId Zone.Graveyard)
    Spec.assertEqWith s "the SPELL replaces nothing: bob's creature reaches his graveyard" (Foldable.length (Game.zoneMembers Zone.Graveyard S.bob (binned onStack))) 1
    Spec.assertEqWith s "and nothing was exiled" (Foldable.length (Game.zoneMembers Zone.Exile S.bob (binned onStack))) 0
    Spec.assertEqWith s "CR 113.6's default: the same card on the battlefield exiles it instead" (Foldable.length (Game.zoneMembers Zone.Exile S.bob (binned onBattlefield))) 1
    Spec.assertEqWith s "so that graveyard is empty" (Foldable.length (Game.zoneMembers Zone.Graveyard S.bob (binned onBattlefield))) 0
