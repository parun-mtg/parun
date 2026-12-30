{-# LANGUAGE Safe #-}

module Parun.Types.DamageRecipient where

import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PlayerRef as PlayerRef

-- | CR 120.1: one recipient a damage trigger or look-back admits.
data DamageRecipient keyword
  = -- | A player the reference names: a relation to CR 109.5's "you", or a slot (CR 603.7).
    Player PlayerRef.PlayerRef
  | -- | A permanent of the card type, matching as it stood just after the damage (CR 603.10).
    Permanent CardType.CardType (Filter.Filter keyword)
  deriving (Eq, Ord, Show)
