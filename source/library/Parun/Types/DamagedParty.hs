{-# LANGUAGE Safe #-}

module Parun.Types.DamagedParty where

import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName

-- | CR 120.1: to whom the damage Filter.DealtDamageTo asks about was dealt.
data DamagedParty
  = -- | A player standing in this relation to CR 109.5's "you" -- Reciprocate's
    -- "dealt damage to you".
    Related PlayerRelation.PlayerRelation
  | -- | The evaluation's source -- Brine Hag's "dealt damage to it".
    Source
  | -- | An object this slot binds -- Hawkeye, Avenging Archer's "dealt damage to
    -- it", the creature a dies trigger names (CR 603.10a).
    InSlot SlotName.SlotName
  | -- | Any player or object at all -- Palladia-Mors, the Ruiner's "hasn't dealt
    -- damage yet".
    Anyone
  | -- | The candidate's controller or owner, as it is now -- Steel Hellkite's
    -- "whose controller was dealt combat damage".
    HolderOfCandidate Holder.Holder
  | -- | An object other than the dealer, of this card type as it was dealt the
    -- damage (CR 120.3) -- Wolverine, Best There Is's "another creature".
    Another CardType.CardType
  | -- | The candidate itself, player or object -- Diseased Vermin's "target
    -- opponent previously dealt damage by it", The Fallen's "planeswalker it has
    -- dealt damage to".
    Candidate
  deriving (Eq, Ord, Show)
