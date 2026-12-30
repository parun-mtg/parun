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

-- | Only what is in `origin` moves, the zone CR 113.6m's "out of a particular
-- zone" reads. `placement` is where in a library (CR 401.2) and is inert
-- elsewhere, where Parun.EffectLintSpec's "leaves the end to an owner off a
-- library" forbids EndChosenBy.
--
-- `duration` is CR 610.3's "until": the move is declined when the event has
-- already happened (CR 610.3a, CR 610.3b). Card data must not write the return
-- as a second triggered ability, which would use the stack.
-- UntilLeavesTheBattlefield with no slot names the source, so on an instant's
-- or sorcery's effect every such move is declined, and nothing lints that.
data MoveToZone ability = MkMoveToZone
  { ref :: ObjectRef.ObjectRef,
    zone :: Zone.Zone,
    riders :: EntryRiders.EntryRiders Quantity.Quantity ability,
    slot :: Maybe SlotName.SlotName,
    origin :: Maybe Zone.Zone,
    placement :: LibraryPlacement.LibraryPlacement,
    duration :: Maybe MoveDuration.MoveDuration,
    -- | CR 700.3 / 701.24a: whether they are a pile; Shuffled never into a library (RandomOrder).
    piling :: Piling.Piling
  }
  deriving (Eq, Ord, Show)
