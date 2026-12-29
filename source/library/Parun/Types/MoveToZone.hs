{-# LANGUAGE Safe #-}

module Parun.Types.MoveToZone where

import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.MoveDuration as MoveDuration
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Zone as Zone

-- | The payload of Parun.Types.Effect's MoveToZone arm.
--
-- The origin zone is what CR 113.6m's "out of a particular zone" reads, a
-- CLASSIFICATION of the effect (Parun.Engine.EffectZone), and the resolver
-- moves only what is in it.
--
-- The LibraryPlacement is the END a LIBRARY destination arrives at (CR 401.2),
-- either stated (Griptide), or left to each moved object's OWNER
-- (Aetherspouts), or stated with a random order in place of CR 401.4's
-- arrangement (Endurance). Inert for every other destination; a CardSpec lint
-- forbids EndChosenBy there, which would ask a player a question with no board
-- behind it.
--
-- The MoveDuration is CR 610.3's "until": the resolver declines the move
-- outright when the event has already happened (CR 610.3a, CR 610.3b) and
-- registers what did move in GameState.movedUntil, whose sweep performs rule
-- 610.3's second one-shot effect. Card data must not write the return as a
-- second triggered ability, which would use the stack and give players a window
-- to respond (see #2626). UntilLeavesTheBattlefield with no slot names the
-- SOURCE, so it belongs on a permanent's ability: on an instant's or sorcery's
-- effect every such move is declined, and nothing lints that.
data MoveToZone ability = MkMoveToZone
  { ref :: ObjectRef.ObjectRef,
    zone :: Zone.Zone,
    riders :: EntryRiders.EntryRiders Quantity.Quantity ability,
    slot :: Maybe SlotName.SlotName,
    origin :: Maybe Zone.Zone,
    placement :: LibraryPlacement.LibraryPlacement,
    duration :: Maybe MoveDuration.MoveDuration,
    -- | CR 700.3 / 701.24a: whether they are a pile. Never Shuffled into a library,
    -- where LibraryPlacement.RandomOrder says it; Parun.EffectLintSpec fences it.
    piling :: Piling.Piling
  }
  deriving (Eq, Ord, Show)
