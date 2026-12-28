{-# LANGUAGE Safe #-}

module Parun.Types.CombatRestriction where

import qualified Parun.Types.AffectedUnless as AffectedUnless
import qualified Parun.Types.AloneUnless as AloneUnless
import qualified Parun.Types.AttackLimitUnless as AttackLimitUnless
import qualified Parun.Types.CantAttackPlayer as CantAttackPlayer
import qualified Parun.Types.CantBeBlockedBy as CantBeBlockedBy
import qualified Parun.Types.CantBlockCreatures as CantBlockCreatures
import qualified Parun.Types.LimitUnless as LimitUnless

-- | CR 508.1c / CR 509.1b: one printed COMBAT RESTRICTION -- an effect saying a
-- creature can't attack, can't attack alone, or can't attack unless some
-- condition is met, and the sentence CR 509.1b writes with "block" in place of
-- "attack". Pacifism states two of those in one line, and prints one of each of
-- the first two arms below.
--
-- One type where the requirements are two (Parun.Types.BlockRequirement,
-- Parun.Types.AttackRequirement), since every arm names its subject. Not a
-- Modification: "can't attack" is no characteristic (CR 613.11).
--
-- Four shapes. CantAttack, CantBlock and CantBeAttacked are answered about one
-- creature, off CR 508.1a's and CR 509.1a's candidate lists. The two "alone" arms
-- (CR 506.5) and the two size bounds are facts about the finished DECLARATION, so
-- they subtract no candidate. CantBeBlockedBy, CantBlockCreatures and
-- CantAttackPlayer are about a PAIR.
--
-- A restriction a player may pay through (Ghostly Prison) is
-- Parun.Types.AttackCost instead: the taxed creature stays a legal candidate.
--
-- A restriction whose CONDITION is about the DEFENDING PLAYER (Armored Galleon,
-- Crown-Hunter Hireling) needs no arm of its own: the condition below says it,
-- through Parun.Types.Filter.ControlledByRole Defending, and
-- Parun.Engine.CombatRestriction.inForce is what supplies CR 508.5's answer.
--
-- Open-half card data, classified rather than identified:
-- Parun.Engine.CombatRestriction is the only module that may case on it. Casing
-- here is casing on which rulebook declaration a restriction forbids and in what
-- shape, not on an effect's identity.
--
-- Rule 702 mints some of these from keywords
-- (Parun.Engine.Keyword.mintedCombatRestrictionsFor).
--
-- Gathered LIVE on every read, from the battlefield and the command zone (CR
-- 114.4), and never captured, so nothing is unwound when the source leaves.
--
-- The LAST field of each arm is the gate, the condition the creature can't attack
-- (or block) UNLESS; Nothing is unconditional. On CantBeBlockedBy,
-- CantAttackPlayer and CantAttackMoreThan it gates the whole sentence.
--
-- The "you" inside the condition is CR 109.5's: the controller of the permanent
-- the restriction is printed on, which is not necessarily the controller of the
-- creature it restricts. Blind-Spot Giant is its own source and cannot tell them
-- apart; a conditional Aura would.
data CombatRestriction
  = -- | CR 508.1c: these creatures can't attack, unless the gate holds.
    CantAttack AffectedUnless.AffectedUnless
  | -- | CR 509.1b: these creatures can't block, unless the gate holds. Which
    -- attackers is CantBlockCreatures.
    CantBlock AffectedUnless.AffectedUnless
  | -- | CR 508.1b-c: these permanents can't be attacked, unless the gate holds.
    -- The Aetherspark.
    CantBeAttacked AffectedUnless.AffectedUnless
  | -- | CR 509.1b: these ATTACKING creatures can't be blocked by creatures
    -- matching the Filter, unless the gate holds. The Filter's context is the
    -- ATTACKER's, so OfSource reads the blocked creature's power and not the
    -- emblem's (CR 701.54c).
    CantBeBlockedBy CantBeBlockedBy.CantBeBlockedBy
  | -- | CR 509.1b: these BLOCKING creatures can't block attackers matching the
    -- Filter, unless the gate holds. Brassclaw Orcs' "can't block creatures with
    -- power 2 or greater"; CantBeBlockedBy's mirror, its Filter read in the
    -- BLOCKER's context (Spitfire Handler's "greater than this creature's
    -- power"). See Parun.Engine.CombatRestriction.cantBlockCreatures.
    CantBlockCreatures CantBlockCreatures.CantBlockCreatures
  | -- | CR 508.1c / 802.3a: these creatures can't attack the players the scope
    -- names, nor, where the kinds say so, what those players control (CR 506.3),
    -- unless the gate holds. Not a Condition: whom a creature is announced
    -- against is not game state at CR 508.1c time.
    CantAttackPlayer CantAttackPlayer.CantAttackPlayer
  | -- | CR 508.1c / 506.5: these creatures can't be declared as attackers unless
    -- the company AloneUnless.others demands is, unless the gate holds. Not a
    -- Condition: no predicate over game state can see an unfinished declaration.
    CantAttackAlone AloneUnless.AloneUnless
  | -- | CR 508.1c: no more than this many creatures may be declared as attackers
    -- (at the players `defenders` names, CR 802.3a), unless the gate holds. "Each
    -- combat" is per declaration (CR 506.1, 703.4i), so nothing is stored or
    -- reset.
    CantAttackMoreThan AttackLimitUnless.AttackLimitUnless
  | -- | CR 509.1b together with CR 506.5: CantAttackAlone on the other
    -- declaration. Mogg Flunkies' "can't attack or block alone" and Okk's "can't
    -- block unless a creature with greater power also blocks".
    CantBlockAlone AloneUnless.AloneUnless
  | -- | CR 509.1b: CantAttackMoreThan on the other declaration, optionally scoped
    -- to the attackers it counts against, and from below as well as above.
    CantBlockMoreThan LimitUnless.LimitUnless
  deriving (Eq, Ord, Show)
