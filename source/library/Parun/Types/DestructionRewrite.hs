{-# LANGUAGE Safe #-}

module Parun.Types.DestructionRewrite where

import qualified Data.Sequence as Seq
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword

-- | CR 614.8 / 701.19: how a replacement rewrites a would-be-destroyed event.
-- Under every arm the destruction itself does not happen.
--
-- Only Regenerate is a regeneration, so CR 701.19c bars no other arm.
data DestructionRewrite effect
  = -- | CR 701.19a / 701.19b: regeneration, both forms; the effects run after it (CR 614.6).
    Regenerate (Seq.Seq effect)
  | -- | CR 122.1c: remove a shield counter instead. Engine-minted, never authored.
    RemoveShieldCounter
  | -- | CR 702.89a: umbra armor, engine-minted onto the Aura, which stays the row's source.
    UmbraArmor
  | -- | CR 614.1a / 701.69a: remove every counter of the kind given, then all damage, instead.
    Heal (Maybe (CounterKind.CounterKind Keyword.Keyword))
  | -- | CR 614.1a: "instead [do something]" (Crackling Emergence).
    RunEffects (Seq.Seq effect)
  deriving (Eq, Ord, Show)
