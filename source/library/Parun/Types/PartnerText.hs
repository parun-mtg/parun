{-# LANGUAGE Safe #-}

module Parun.Types.PartnerText where

-- | CR 702.124i: which "partner—[text]" ability a card has. The rule lists
-- exactly the first four, playtest cards print the rest, and two cards pair only
-- when they share one.
data PartnerText
  = -- | CR 702.124i: "partner—Character select".
    CharacterSelect
  | -- | CR 702.124i: "partner—Father & son".
    FatherAndSon
  | -- | CR 702.124i: "partner—Friends forever".
    FriendsForever
  | -- | CR 702.124i: "partner—Survivors".
    Survivors
  | -- | "Partner—King and Queen", as The King of Grixis prints it.
    KingAndQueen
  | -- | "Ready to run", as The Milling Runner prints it: CR 702.124i's ability under a name of its own.
    ReadyToRun
  deriving (Bounded, Enum, Eq, Ord, Show)
