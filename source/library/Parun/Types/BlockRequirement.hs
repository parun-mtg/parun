{-# LANGUAGE Safe #-}

module Parun.Types.BlockRequirement where

import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.RequiredBlockers as RequiredBlockers
import qualified Parun.Types.RequirementArity as RequirementArity

-- | CR 509.1c: one printed BLOCKING REQUIREMENT -- an effect saying a creature
-- must block, or must block if some condition is met (Lure).
--
-- Its own carrier because neither printed static ability can hold it.
-- StaticAbility is Affected x Modification, and a requirement is not a
-- characteristic, so CR 613.1's layers have nothing to apply.
-- PlayerStaticAbility's PlayerScope names PLAYERS, and a blocking requirement
-- names an ATTACKING CREATURE. It applies after the layer system has run (CR
-- 613.11), and Parun.Engine.BlockRequirement is the only rules module that
-- interprets it.
--
-- WHICH creatures are required, and WHAT they must block, are each optional,
-- Nothing being "unrestricted on that axis": Lure prints the object alone,
-- Razorgrass Screen the subject alone.
--
-- Parun.Types.ActiveBlockRequirement is the RESOLUTION-created carrier (CR
-- 702.39a's provoke), whose sides are a frozen ObjectId or a stored class. This
-- one is gathered LIVE from the battlefield on every read.
data BlockRequirement = MkBlockRequirement
  { -- | CR 509.1c's SUBJECT axis: which creatures are required to block. Nothing
    -- is "all creatures able to", which is what Lure, Nemesis Mask, Alluring
    -- Scent and Prized Unicorn print. Just names a narrower set -- Razorgrass
    -- Screen's requirement is on ITSELF, Affected.Matching Filter.IsSource.
    subject :: Maybe Affected.Affected,
    -- | CR 509.1c's OBJECT axis: which attacking creature they must block.
    -- Nothing names no attacker: the requirement instantiates one pair per
    -- attacker the subject may legally block, and obeying ONE of them is the
    -- maximum, since a creature blocks one attacker (CR 509.1a).
    --
    -- An Affected, because an Aura's requirement names its attachment (Lure, CR
    -- 303.4m) and a creature's its own source (Prized Unicorn). Never
    -- Affected.TheseObjects: neither axis is frozen (CR 611.2c, 613.11).
    attacker :: Maybe Affected.Affected,
    -- | CR 509.1c's "or that it must block if some condition is met", an "as
    -- long as" clause (CR 611.3a; Seton's Desire). Nothing is the ungated
    -- requirement (Lure).
    --
    -- A gate that HOLDS puts the requirement in force, the opposite polarity of
    -- Parun.Types.CombatRestriction's "unless". Re-read on every look, and the
    -- "you" inside it is the controller of the permanent printing the sentence
    -- (CR 109.5).
    while :: Maybe Condition.Condition,
    -- | CR 509.1c counted: whether the sentence states one requirement per
    -- creature the subject names (Lure) or ONE over them all, obeyed by any
    -- single one of them (Gaea's Protector's "this creature must be blocked
    -- if able"). The group is per ATTACKER the object axis names, not per
    -- source, where Parun.Types.AttackRequirement's is per requirement.
    arity :: RequirementArity.RequirementArity,
    -- | How many blockers obey each AnySubject group: at least one is Gaea's
    -- Protector's "must be blocked", at least two Gorm the Great's "by two or
    -- more creatures", ExactlyOne Nacatl War-Pride's "by exactly one
    -- creature". Read only under AnySubject, the arity
    -- that states a group.
    blockers :: RequiredBlockers.RequiredBlockers
  }
  deriving (Eq, Ord, Show)
