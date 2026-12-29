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
  = -- | CR 608.2c: the object an earlier clause bound at this slot, or for IsAttachedTo its player (CR 303.4b); of a group, given a holder, only the members whose holder is the candidate's (CR 108.3 / 108.4); for Shares Color, the mana bound there too (CR 106.12a).
    Bound (Maybe Holder.Holder) SlotName.SlotName
  | -- | CR 613.4c: the object the surrounding Quantity is evaluated against; in a static grant's hexproof or protection quality, the receiver (CR 702.11d, 702.16a); in a damage pattern's recipient filter, the damage's source (CR 120.1).
    Evaluated
  | -- | CR 113.7: the source of the ability or effect the match is made for.
    Source
  | -- | CR 109.2 / 406.1: the objects of the pool this filter admits, any one or each, read against the outer match's context.
    AnyObject GroupQuantifier.GroupQuantifier AnchorPool.AnchorPool SelfInclusion.SelfInclusion nested
  | -- | CR 903.3e: the commanders of the player the match is made for, at their current characteristics in any zone.
    YourCommander
  | -- | CR 301.5 / 303.4b: the object the candidate is attached to.
    Host
  | -- | CR 702.47a / 608.2h: the cards spliced onto the spell an earlier clause bound at this slot.
    Spliced SlotName.SlotName
  | -- | CR 601.2h / 602.2b: the mana spent to cast or activate the spell or ability the match is made for, of colours CR 106.1a's.
    SpentMana
  deriving (Eq, Ord, Show)
