{-# LANGUAGE Safe #-}

module Parun.Types.SpecialAction where

import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Performance as Performance

-- | CR 116.2: a special action a face's printed text grants. Named for the
-- operation and never for the card, so the engine cases on no identity.
data SpecialAction effect
  = -- | CR 116.2e: discard this card at any priority, whatever timing its text prints.
    DiscardThisAnyTime
  | -- | CR 116.2d: pay this cost to ignore the named static ability's effect until end of turn.
    --
    -- The name may reach several rows of the face, all covered by one payment.
    -- The cost never goes through CR 601.2f: this is neither a cast nor an
    -- activation.
    IgnoreThisUntilEndOfTurn AbilityName.AbilityName (Cost.Cost Keyword.Keyword)
  | -- | CR 116.2c: pay a cost to do these when its restrictions allow (Talon Gates, Marchesa's Surprise Party).
    Perform (Performance.Performance effect)
  deriving (Eq, Ord, Show)
