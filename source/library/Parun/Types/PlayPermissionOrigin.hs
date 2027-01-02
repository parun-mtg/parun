{-# LANGUAGE Safe #-}

module Parun.Types.PlayPermissionOrigin where

-- | Which RULE granted an ExilePlayPermission: CR 716.3d's own cannot cast the
-- card as an Adventure, and no other carries that exclusion. No consumer may
-- ask WHICH effect granted it.
data PlayPermissionOrigin
  = -- | CR 716.3d's own permission, or one an effect puts in its place (Adventurer Beguiler).
    Adventure
  | -- | A permission a card states, via Effect.GrantPlayFromExile (CR 601.3).
    Granted
  deriving (Bounded, Enum, Eq, Ord, Show)
