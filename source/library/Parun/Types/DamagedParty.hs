{-# LANGUAGE Safe #-}

module Parun.Types.DamagedParty where

import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName

-- | CR 120.1: to whom the damage Filter.DealtDamageTo asks about was dealt.
data DamagedParty
  = -- | A player standing in this relation to CR 109.5's "you".
    Related PlayerRelation.PlayerRelation
  | -- | The evaluation's source -- Brine Hag's "dealt damage to it".
    Source
  | -- | An object this slot binds.
    InSlot SlotName.SlotName
  | -- | Any player or object at all.
    Anyone
  | -- | The candidate's controller or owner, as it is now.
    HolderOfCandidate Holder.Holder
  | -- | An object other than the dealer, of this card type as the damage was dealt (CR 120.3).
    Another CardType.CardType
  | -- | The candidate itself, player or object.
    Candidate
  deriving (Eq, Ord, Show)
