{-# LANGUAGE Safe #-}

module Parun.Engine.Decide where

import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Types.ControlDuration as ControlDuration
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.PlayerControl as PlayerControl
import qualified Parun.Types.PlayerId as PlayerId

-- Who actually decides for a player (CR 724.5). A controlled player has their
-- decisions made by the controller; everyone else decides for themselves.
--
-- A LOOKUP and nothing else. There is no active-player guard, because CR 724.3's
-- "a player who's being controlled during their turn is still the active player"
-- says only that control leaves the active player alone -- not that the
-- controlled player is the active one. CR 724.2's control is held on someone
-- else's turn, see #881, so the row's own lifetime ends it: rule 724.1's at
-- Parun.Engine.Engine's turn handoff, rule 724.2's at Parun.Engine.Stack's end of
-- resolution.
deciderFor :: PlayerId.PlayerId -> GameState.GameState -> Decider.Decider
deciderFor pid gs = maybe (Decider.MkDecider pid) PlayerControl.decider (Map.lookup pid (GameState.control gs) >>= effective)

-- | CR 724.4: who sees what a player privately sees -- the player and whoever
-- makes their decisions.
privyTo :: PlayerId.PlayerId -> GameState.GameState -> Set.Set PlayerId.PlayerId
privyTo pid gs = Set.fromList [pid, Decider.unwrap (deciderFor pid gs)]

-- | CR 724.7: whether `pid` may activate mana abilities only of lands they
-- control, and only for mana the play under way spends (Word of Command).
landManaOnly :: PlayerId.PlayerId -> GameState.GameState -> Bool
landManaOnly pid gs = maybe False PlayerControl.manaFromLandsOnly (Map.lookup pid (GameState.control gs) >>= effective)

-- CR 724.1a: "the last one to be created is the one that works" -- the latest
-- PlayerControl.timestamp, not the latest pushed, since an Opposition Agent's
-- row is pushed when a search begins but was created when the Agent entered.
-- Rows of one timestamp keep push order. The row that WORKS,
-- which is also the row whose CR 724.7 restriction applies
-- (`landManaOnly`).
--
-- Less the DORMANT rows, CR 724.2's control waiting for its spell to resolve
-- (Parun.Engine.Stack.beginResolutionControl), which does not work yet.
effective :: NonEmpty.NonEmpty PlayerControl.PlayerControl -> Maybe PlayerControl.PlayerControl
effective =
  let awake row = case PlayerControl.duration row of
        ControlDuration.WhileResolving _ -> False
        ControlDuration.UntilTurnEnds -> True
        ControlDuration.UntilCombatEnds -> True
        ControlDuration.UntilResolutionEnds -> True
        ControlDuration.WhileSearching -> True
      -- The later of two rows of one stamp is the one pushed later.
      later best row = case best of
        Just kept | PlayerControl.timestamp kept > PlayerControl.timestamp row -> best
        _ -> Just row
   in Foldable.foldl' later Nothing . NonEmpty.filter awake
