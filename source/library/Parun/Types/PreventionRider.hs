{-# LANGUAGE Safe #-}

module Parun.Types.PreventionRider where

import qualified Data.Map as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RiderObligation as RiderObligation
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StackObjectKind as StackObjectKind

-- | CR 615.5: a prevention effect's ADDITIONAL EFFECT, waiting on the shield
-- that carries it (Test of Faith).
--
-- A program plus the environment it must resolve in, which cannot be
-- re-derived when the rider finally runs: CR 400.7 has put the installing
-- spell in its owner's graveyard as a new object.
--
-- `targets` is the installing resolution's legal map, snapshotted. A PRINTED
-- ability chose no targets (CR 115.10a) and carries CR 113.7's reserved self
-- slot there instead (Parun.Engine.Replacement.printedRider). The damaged
-- recipient ("that creature", Vigor) is not here: it varies by application,
-- and runPreventionRider binds it per run. `controller` is who performs the
-- rider: the shield's controller and not the damage's source.
--
-- `source` is CR 113.7's source of the effect that created the prevention: the
-- resolving spell or ability for a floating shield, a dead object by now, and
-- the permanent itself for a static prevention ability. The executor needs an
-- ObjectId and the shielded recipient may be a PLAYER, which has none.
--
-- `kind` is what the installing object resolved as (CR 112.1 / 113.3), Nothing
-- for a static ability's: what the rider does is caused by that spell or
-- ability though it left the stack (CR 615.5, 609.1).
--
-- The damage's amount is NOT here: it is a property of the APPLICATION
-- (Parun.Types.Prevention), published through
-- Parun.Types.Scratch.ambientAmounts because a shielded player has no object
-- to bind it to.
data PreventionRider = MkPreventionRider
  { effects :: Seq.Seq (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)),
    targets :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient),
    controller :: PlayerId.PlayerId,
    source :: ObjectId.ObjectId,
    kind :: Maybe StackObjectKind.StackObjectKind,
    -- | Parun.Types.PreventAllDamage.riderObligation, asked of `controller`
    -- once per run (Parun.Engine.Resolve.Effect.runPreventionRider).
    obligation :: RiderObligation.RiderObligation,
    -- | Parun.Types.DamageR.eachSource, False for a floating shield's.
    eachSource :: Bool
  }
  deriving (Eq, Ord, Show)
