{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.TapCause where

import qualified Data.Data as Data

-- | Why Parun.Engine.Event's tap funnel turns a permanent sideways (CR 701.26a),
-- as far as a prohibition (Parun.Types.Prohibition's TapExceptAttacking) or a
-- trigger (Verity Circle's "if it isn't being declared as an attacker") asks.
data TapCause
  = -- | Its declaration as an attacker taps it (CR 508.1f).
    DeclaredAsAttacker
  | -- | Anything else: a cost, an effect, regeneration (CR 701.19a).
    OtherTap
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
