{-# LANGUAGE Safe #-}

module Parun.Types.DifferentIn where

-- | A characteristic no two members of a chosen group may share: cards a search
-- finds (CR 701.23a), targets of a slot, permanents a cost sacrifices, and the
-- like.
data DifferentIn
  = -- | Gifts Ungiven's "with different names" (CR 201.2b).
    Names
  | -- | Threats Undetected's "with different powers" (CR 208.1).
    Powers
  | -- | The Karst, Enchanted's "don't share a mana value" (CR 202.3).
    ManaValues
  | -- | The Karst, Enchanted's "don't share ... toughness" (CR 208.1).
    Toughnesses
  | -- | The Karst, Enchanted's "don't share ... card type" (CR 205.2a).
    CardTypes
  | -- | Rivals' Duel's "share no creature types" (CR 205.3m).
    CreatureTypes
  | -- | Cloud's Limit Break's "with different controllers" (CR 110.2).
    Controllers
  deriving (Bounded, Enum, Eq, Ord, Show)
