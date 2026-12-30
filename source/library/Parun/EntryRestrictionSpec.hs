{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers: CR 101.2 / CR 400.4a's ENTRY PROHIBITION --
-- Parun.Types.EntryRestriction, where Event.createTokens asks
-- Parun.Engine.EntryRestriction, gated apart from
-- Parun.Engine.Event.Core.changeZoneAttaching because a token takes no move (CR
-- 111.5). The moves, CR 608.3e's refused permanent spell and CR 701.40f's
-- refused manifest are scenarios under data/scenarios/entry-restriction.
module Parun.EntryRestrictionSpec where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Stack as Stack
import qualified Parun.PreventionSpec as PreventionSpec
import qualified Parun.Registry as Registry
import qualified Parun.ShieldCounterSpec as ShieldCounterSpec
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Response as Response

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry =
  Spec.describe s "Worms of the Earth" $ do
    replacedTokenCase s registry

-- The names of the permanents `after` has that `before` did not, sorted. CR 400.7
-- mints a fresh id at the destination, so an arrival can only be found this way.
arrivals :: GameState.GameState -> GameState.GameState -> [Maybe CardName.CardName]
arrivals before after =
  List.sort
    (fmap (\oid -> fmap S.nameOf (Game.cardOf oid after)) (Set.toList (Set.difference (GameState.battlefield after) (GameState.battlefield before))))

-- CR 614.17c: a token creation that can't happen offers no replacement, and CR
-- 111.5 refuses an appended token by itself. Both boards hold Worms of the
-- Earth, each against a paired board without it.
--
-- Cackling Counterpart copies Dryad Arbor, a land, so the creation can't
-- happen: Doubling Season and Queen Allenal of Ruadach otherwise both apply,
-- and two rows ask CR 616.1 for an order.
--
-- Involuntary Employment's Treasure brings Chatterfang's Squirrel, which
-- Maskwood Nexus and then Life and Limb make a Forest land, while the Treasure
-- is no land.
replacedTokenCase :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
replacedTokenCase s registry = do
  let named = CardName.MkCardName . Text.pack
      onBoard pid name = S.countOnBattlefieldByName (named name) pid
      place pid cards g = Foldable.foldr (\c g1 -> snd (S.addPermanent c pid g1)) g cards
      run :: (forall r. Prompt.Prompt r -> r) -> ObjectId.ObjectId -> GameState.GameState -> (GameState.GameState, [Response.Response])
      run answer spell gs =
        let ((_, after), responses) = Replay.record answer gs (S.cast S.alice spell >> Stack.resolveTop)
         in (after, responses)
      arbor worms = do
        island <- S.printingOf s registry "Island"
        counterpart <- S.printingOf s registry "Cackling Counterpart"
        dryad <- S.printingOf s registry "Dryad Arbor"
        season <- S.printingOf s registry "Doubling Season"
        queen <- S.printingOf s registry "Queen Allenal of Ruadach"
        let (dryadId, g1) = S.addPermanent dryad S.alice (S.landsInPlay island 3)
            (g2, spell) = S.handOne counterpart (place S.alice (season : queen : worms) g1)
        let (after, responses) = run (ShieldCounterSpec.aimingAtObject dryadId) spell g2
        pure (arrivals g2 after, after, responses)
      squirrel worms = do
        mountain <- S.printingOf s registry "Mountain"
        employment <- S.printingOf s registry "Involuntary Employment"
        piker <- S.printingOf s registry "Goblin Piker"
        chatterfang <- S.printingOf s registry "Chatterfang, Squirrel General"
        nexus <- S.printingOf s registry "Maskwood Nexus"
        limb <- S.printingOf s registry "Life and Limb"
        let (pikerId, g1) = S.addPermanent piker S.bob (S.landsInPlay mountain 4)
            (g2, spell) = S.handOne employment (place S.alice (chatterfang : nexus : limb : worms) g1)
        pure (fst (run (ShieldCounterSpec.aimingAtObject pikerId) spell g2))
  Spec.it s "CR 616.1 without Worms the Arbor's token copy is doubled and brings a Soldier" $ do
    (arrived, after, responses) <- arbor []
    Spec.assertEqWith s "the Soldier was created" (onBoard S.alice "Soldier Token" after > 0) True
    Spec.assertEqWith s "and the Arbor's copies beside it" (Foldable.length arrived > onBoard S.alice "Soldier Token" after) True
    Spec.assertBool s (PreventionSpec.wasAskedToReplace responses) "alice ordered the two replacements"
  Spec.it s "CR 614.1a without Worms the Treasure brings a Squirrel" $ do
    after <- squirrel []
    Spec.assertEqWith s "one Treasure" (onBoard S.alice "Treasure Token" after) 1
    Spec.assertEqWith s "and one Squirrel" (onBoard S.alice "Squirrel Token" after) 1
