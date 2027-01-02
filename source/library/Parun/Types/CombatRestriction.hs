{-# LANGUAGE Safe #-}

module Parun.Types.CombatRestriction where

import qualified Parun.Types.AffectedUnless as AffectedUnless
import qualified Parun.Types.AloneUnless as AloneUnless
import qualified Parun.Types.AttackLimitUnless as AttackLimitUnless
import qualified Parun.Types.CantAttackPlayer as CantAttackPlayer
import qualified Parun.Types.CantBeBlockedBy as CantBeBlockedBy
import qualified Parun.Types.CantBlockCreatures as CantBlockCreatures
import qualified Parun.Types.LimitUnless as LimitUnless
import qualified Parun.Types.PlayerScope as PlayerScope

-- | CR 508.1c / CR 509.1b: an effect saying a creature can't attack or block,
-- alone or at all, or unless some condition is met. Not a Modification: "can't
-- attack" is no characteristic (CR 613.11).
--
-- A restriction a player may pay through is Parun.Types.AttackCost instead: the
-- taxed creature stays a legal candidate. A condition about the defending
-- player is Parun.Types.Filter.ControlledByRole Defending (CR 508.5).
--
-- Parun.Engine.CombatRestriction is the only rules module that may interpret
-- it. Gathered live on every read, from the battlefield and the command zone
-- (CR 114.4), so nothing is unwound when the source leaves.
--
-- Each arm's gate is the condition the creature can't attack (or block) UNLESS;
-- Nothing is unconditional. Its "you" is CR 109.5's: the controller of the
-- permanent the restriction is printed on, not of the creature it restricts.
data CombatRestriction
  = -- | CR 508.1c: these creatures can't attack, unless the gate holds.
    CantAttack AffectedUnless.AffectedUnless
  | -- | CR 509.1b: these creatures can't block, unless the gate holds.
    CantBlock AffectedUnless.AffectedUnless
  | -- | CR 508.1b-c: these permanents can't be attacked, unless the gate holds.
    CantBeAttacked AffectedUnless.AffectedUnless
  | -- | CR 509.1b: these attackers can't be blocked by matching creatures, unless the gate holds.
    --
    -- The Filter is read from the attacker unless `frame` says otherwise
    -- (CR 701.54c).
    CantBeBlockedBy CantBeBlockedBy.CantBeBlockedBy
  | -- | CR 509.1b: these blockers can't block matching attackers, unless the gate holds.
    --
    -- The Filter is read from the blocker
    -- (Parun.Engine.CombatRestriction.cantBlockCreatures).
    CantBlockCreatures CantBlockCreatures.CantBlockCreatures
  | -- | CR 508.1c / 802.3a: these creatures can't attack these players or, by kind, what's theirs.
    CantAttackPlayer CantAttackPlayer.CantAttackPlayer
  | -- | CR 508.1c / 506.5: these can't attack without the company demanded, unless the gate holds.
    CantAttackAlone AloneUnless.AloneUnless
  | -- | CR 508.1c: no more than this many may attack (those players, CR 802.3a), unless gated.
    CantAttackMoreThan AttackLimitUnless.AttackLimitUnless
  | -- | CR 508.1c: each of these players can't attack with an odd number of creatures.
    CantAttackOddly PlayerScope.PlayerScope
  | -- | CR 509.1b / 506.5: these can't block without the company demanded, unless the gate holds.
    CantBlockAlone AloneUnless.AloneUnless
  | -- | CR 509.1b: a bound, above or below, on the blockers of all or some attackers, unless gated.
    CantBlockMoreThan LimitUnless.LimitUnless
  deriving (Eq, Ord, Show)
