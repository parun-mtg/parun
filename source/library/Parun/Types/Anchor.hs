{-# LANGUAGE Safe #-}

module Parun.Types.Anchor where

import qualified Parun.Types.AnchorPool as AnchorPool
import qualified Parun.Types.GroupQuantifier as GroupQuantifier
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.SelfInclusion as SelfInclusion
import qualified Parun.Types.SlotName as SlotName

-- | Which object, or what mana, a Parun.Types.Filter atom relates its candidate to. Parametric
-- in the filter, so the group arm can hold one without a module cycle.
data Anchor nested
  = -- | CR 608.2c: the object an earlier clause bound at this slot.
    --
    -- For IsAttachedTo, the slot's player (CR 303.4b); for Shares Color, the
    -- mana bound there too (CR 106.12a). Of a group, given a holder, only the
    -- members whose holder is the candidate's (CR 108.3 / 108.4).
    Bound (Maybe Holder.Holder) SlotName.SlotName
  | -- | CR 613.4c: the object the surrounding Quantity is evaluated against.
    --
    -- In a static grant's hexproof or protection quality, the receiver
    -- (CR 702.11d, 702.16a); in a damage pattern's recipient filter, the
    -- damage's source (CR 120.1).
    Evaluated
  | -- | CR 113.7: the source of the ability or effect the match is made for.
    Source
  | -- | CR 109.2 / 406.1: the pool's objects this filter admits, read in the outer match's context.
    AnyObject GroupQuantifier.GroupQuantifier AnchorPool.AnchorPool SelfInclusion.SelfInclusion nested
  | -- | CR 903.3e: the commanders of the player matched for, as they currently are in any zone.
    YourCommander
  | -- | CR 301.5 / 303.4b: the object the candidate is attached to.
    Host
  | -- | CR 702.47a / 608.2h: the cards spliced onto the spell bound at this slot.
    Spliced SlotName.SlotName
  | -- | CR 601.2h / 602.2b: the mana spent on the spell or ability matched for (CR 106.1a colours).
    SpentMana
  deriving (Eq, Ord, Show)
