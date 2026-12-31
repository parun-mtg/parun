{-# LANGUAGE Safe #-}

module Parun.Engine.Decide where

import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Types.ControlDuration as ControlDuration
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerControl as PlayerControl
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Status as Status

-- CR 724.5. A LOOKUP with no active-player guard: CR 724.2's control is held on
-- someone else's turn, so the row's own lifetime ends it.
--
-- A player who has left decides nothing: the next in turn order still in the
-- game does (CR 800.4h), a resolving object's own controller gone among them
-- (docs/decisions/who-chooses-for-a-resolving-objects-controller-who-has-left.md).
deciderFor :: PlayerId.PlayerId -> GameState.GameState -> Decider.Decider
deciderFor pid gs =
  let playing seat = fmap Player.status (Map.lookup seat (GameState.players gs)) == Just Status.Playing
      (before, from) = break (== pid) (Turn.turnOrder gs)
      answers = Maybe.fromMaybe pid (Foldable.find playing (pid : from <> before))
   in Decider.MkDecider (NonEmpty.last (controlChain answers gs))

-- | CR 724.5: a player, whoever controls them, whoever controls that player, and
-- so on.
--
-- It stops before a player it already named, so of two players controlling each
-- other each decides for the other:
-- docs/decisions/who-decides-when-two-players-control-each-other.md.
controlChain :: PlayerId.PlayerId -> GameState.GameState -> NonEmpty.NonEmpty PlayerId.PlayerId
controlChain pid gs =
  let controllerOf seat = Decider.unwrap . PlayerControl.decider <$> (Map.lookup seat (GameState.control gs) >>= effective)
      next seen seat = case controllerOf seat of
        Just controller | Set.notMember controller seen -> controller : next (Set.insert controller seen) controller
        _ -> []
   in pid NonEmpty.:| next (Set.singleton pid) pid

-- | CR 724.4.
privyTo :: PlayerId.PlayerId -> GameState.GameState -> Set.Set PlayerId.PlayerId
privyTo pid gs = Set.fromList (NonEmpty.toList (controlChain pid gs))

-- | CR 724.7.
landManaOnly :: PlayerId.PlayerId -> GameState.GameState -> Bool
landManaOnly pid gs = maybe False PlayerControl.manaFromLandsOnly (Map.lookup pid (GameState.control gs) >>= effective)

-- CR 724.1a: the latest PlayerControl.timestamp, not the latest pushed, since an
-- Opposition Agent's row is pushed when a search begins but was created when the
-- Agent entered. Rows of one timestamp keep push order.
--
-- Less the DORMANT rows, CR 724.2's control waiting for its spell to resolve
-- (Parun.Engine.Stack.beginResolutionControl).
effective :: NonEmpty.NonEmpty PlayerControl.PlayerControl -> Maybe PlayerControl.PlayerControl
effective =
  let awake row = case PlayerControl.duration row of
        ControlDuration.WhileResolving _ -> False
        ControlDuration.UntilTurnEnds -> True
        ControlDuration.UntilCombatEnds -> True
        ControlDuration.UntilResolutionEnds -> True
        ControlDuration.WhileSearching -> True
      later best row = case best of
        Just kept | PlayerControl.timestamp kept > PlayerControl.timestamp row -> best
        _ -> Just row
   in Foldable.foldl' later Nothing . NonEmpty.filter awake
