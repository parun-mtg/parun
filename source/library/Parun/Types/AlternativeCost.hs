{-# LANGUAGE Safe #-}

module Parun.Types.AlternativeCost where

import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaSpecification as ManaSpecification

-- | CR 118.9: one alternative cost a face prints, which its controller may pay
-- rather than the spell's mana cost, and, when the card states one, the
-- condition rule 611.3a re-reads for that permission. An effect may grant one
-- too (Parun.Types.GrantedAbility.SelfAlternativeCost).
--
-- Nothing means unconditioned: Parun.Engine.Cost.costsFor offers it without
-- asking the board anything. Not a field on Parun.Types.Cost, which is also an
-- activated ability's activation cost (CR 602.1a), whose timing gate is CR
-- 602.5's (Parun.Types.ActivationRestriction).
--
-- Monomorphic in the keyword where Cost is parametric: a Condition reaches a
-- Parun.Types.Filter already fixed at Parun.Types.Keyword.
--
-- CR 604.7 forbids answering the condition from an object's last known
-- information.
data AlternativeCost = MkAlternativeCost
  { condition :: Maybe Condition.Condition,
    cost :: Cost.Cost Keyword.Keyword,
    -- | CR 601.2h: the only mana that may pay this cost -- Security Rhox's
    -- "Spend only mana produced by Treasures to cast it this way"; Nothing for any.
    spendOnly :: Maybe ManaSpecification.ManaSpecification
  }
  deriving (Eq, Ord, Show)
