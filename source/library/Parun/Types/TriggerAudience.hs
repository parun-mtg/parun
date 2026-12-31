{-# LANGUAGE Safe #-}

module Parun.Types.TriggerAudience where

import qualified Data.Set as Set
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.PlayerId as PlayerId

-- | Who is shown a triggered ability whose source was a hidden card as it
-- triggered, and what they know that card as. No CR rule hides it; Arena does
-- (docs/decisions/whether-a-trigger-from-a-hidden-zone-is-put-on-the-stack-in-the-open.md).
data TriggerAudience = MkTriggerAudience
  { -- | The ability's controller and the seats that saw its source.
    seats :: Set.Set PlayerId.PlayerId,
    -- | Its source's name as it triggered, which the zone keeps from the view; of several, one.
    name :: Maybe CardName.CardName
  }
  deriving (Eq, Ord, Show)
