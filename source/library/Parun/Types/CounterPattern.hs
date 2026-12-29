{-# LANGUAGE Safe #-}

module Parun.Types.CounterPattern where

import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterSubject as CounterSubject
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind

-- | CR 122.6 / 614.1: which counter placements a scaling replacement
-- intercepts. `whichKind = Nothing` means any kind, never "no kind" (Doubling
-- Season).
--
-- `subject` narrows by who is putting the counters (Vorinclex, Monstrous
-- Raider's "if you would put"), `whose` by whose permanent receives them. The
-- two players differ whenever one player's effect puts counters on another's
-- permanent.
data CounterPattern = MkCounterPattern
  { whichKind :: Maybe (CounterKind.CounterKind Keyword.Keyword),
    -- | CR 614.1: what the clause says its "would put" of: an effect, a player,
    -- or nothing at all. Parun.Engine.Replacement.matchesPutter answers it
    -- against the cause riding the event.
    --
    -- Not defaulted in the codec: a silently narrow default makes a card
    -- narrower than printed; see #1232.
    subject :: CounterSubject.CounterSubject,
    -- | CR 109.5: whose PERMANENT receives them.
    whose :: ControllerRelation.ControllerRelation,
    -- | Which permanents receive them.
    onWhat :: Filter.Filter Keyword.Keyword,
    -- | CR 122.1: which players receive them, or Nothing for a pattern that
    -- reaches permanents only (Doubling Season). Vorinclex's "or player" is
    -- Just Related AnyPlayer.
    --
    -- `whichKind` is the object kinds, disjoint from
    -- Parun.Types.PlayerCounterKind, so a pattern naming one reaches no player
    -- at all.
    onWho :: Maybe ControllerRelation.ControllerRelation,
    -- | CR 122.1: which kind of PLAYER counter the pattern reaches, Nothing for
    -- any -- Melira, the Living Cure's "poison counters". `whichKind`'s twin on
    -- the player domain; read only beside `onWho`.
    whichPlayerKind :: Maybe PlayerCounterKind.PlayerCounterKind
  }
  deriving (Eq, Ord, Show)
