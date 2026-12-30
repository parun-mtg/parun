{-# LANGUAGE Safe #-}

module Parun.Types.BlockRequirement where

import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.RequiredBlockers as RequiredBlockers
import qualified Parun.Types.RequirementArity as RequirementArity

-- | CR 509.1c: one printed BLOCKING REQUIREMENT -- an effect saying a creature
-- must block, or must block if some condition is met.
--
-- Gathered LIVE from the battlefield on every read, after the layer system has
-- run (CR 613.11). Parun.Engine.BlockRequirement is the only rules module that
-- interprets it.
data BlockRequirement = MkBlockRequirement
  { -- | CR 509.1c: which creatures are required to block; Nothing is all creatures able to.
    subject :: Maybe Affected.Affected,
    -- | CR 509.1c: which attacking creature they must block; Nothing names none.
    --
    -- Nothing instantiates one pair per attacker the subject may legally block,
    -- and obeying ONE is the maximum (CR 509.1a). Never Affected.TheseObjects:
    -- neither axis is frozen (CR 611.2c, 613.11).
    attacker :: Maybe Affected.Affected,
    -- | CR 509.1c's condition as an "as long as" clause (CR 611.3a); Nothing is ungated.
    --
    -- A gate that HOLDS puts the requirement in force, the opposite of
    -- Parun.Types.CombatRestriction's "unless". Its "you" is the controller of
    -- the permanent printing it (CR 109.5).
    while :: Maybe Condition.Condition,
    -- | CR 509.1c: one requirement per creature named, or ONE per ATTACKER, any obeying it.
    arity :: RequirementArity.RequirementArity,
    -- | How many blockers obey each AnySubject group; read only under AnySubject.
    blockers :: RequiredBlockers.RequiredBlockers
  }
  deriving (Eq, Ord, Show)
