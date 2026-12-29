{-# LANGUAGE Safe #-}

module Parun.Types.BlockPermission where

import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Quantity as Quantity

-- | CR 509.1a: one printed BLOCKING PERMISSION -- an effect saying a creature
-- can block more creatures than the rule's one. Foriysian Brigade prints it
-- about itself, High Ground about a whole team, Palace Guard with no number at
-- all. CR 613.11 puts it after the layer system.
--
-- NOT an arm of Parun.Types.CombatRestriction: CR 509.1b takes the TIGHTEST of
-- several bounds, where these ADD -- two High Grounds let each creature block
-- three attackers.
--
-- Gathered LIVE from the battlefield (and a vanguard's from the command zone,
-- CR 902.7) on every read. Parun.Engine.BlockPermission is the only module that
-- reads it, and it hands Parun.Engine.Combat a NUMBER per creature and never a
-- card.
data BlockPermission = MkBlockPermission
  { -- | Which creatures may block the extra creatures. An Affected for
    -- Parun.Types.BlockRequirement's reason: the pool already names the subject
    -- two ways -- a creature's own text is Affected.Matching Filter.IsSource
    -- (Foriysian Brigade), an Equipment's is Affected.Attached (Echo Circlet).
    affected :: Affected.Affected,
    -- | How many creatures BEYOND CR 509.1a's one this permission adds: a
    -- Quantity re-read on every look against the permission's SOURCE (Kemba's
    -- Legion's "for each Equipment attached to this creature").
    --
    -- NOTHING is "any number of creatures" (Palace Guard), no bound at all, as
    -- Parun.Engine.CombatRestriction.Bounds spells a Nothing `most`; it absorbs
    -- any other permission's.
    additional :: Maybe Quantity.Quantity,
    -- | An "as long as" clause (CR 611.3a) -- Entourage of Trest's "as long as
    -- you're the monarch". Nothing is the ungated permission (Foriysian
    -- Brigade).
    --
    -- The OPPOSITE polarity to Parun.Types.CombatRestriction's gate, which is an
    -- "unless": there a gate that HOLDS lifts the restriction, here one that
    -- holds is what grants the permission. Same type, same CR 611.3a re-reading
    -- on every look, and the "you" inside it is CR 109.5's -- the controller of
    -- the permanent printing the sentence.
    while :: Maybe Condition.Condition
  }
  deriving (Eq, Ord, Show)
