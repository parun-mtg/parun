{-# LANGUAGE Safe #-}

module Parun.Types.Protection where

import qualified Parun.Types.Filter as Filter

-- | The payload of Parun.Types.Keyword's Protection arm: CR 702.16a's quality,
-- plus CR 702.16n's exception as one field on it.
--
-- PARAMETRIC in the keyword, Parun.Types.Cycling's shape and for its reason: the
-- fields name Filters, a Filter can name a Keyword, and Keyword names THIS.
-- Only @Protection Keyword.Keyword@ is ever written.
data Protection keyword = MkProtection
  { -- | CR 702.16a's "[quality]", which every protection ability states.
    quality :: Filter.Filter keyword,
    -- | CR 702.16n's "this effect doesn't remove [those]": the attached
    -- permanents this instance leaves standing (Spectra Ward's "Auras"). White
    -- Ward's "this Aura" is a bare Filter.IsSource, which
    -- Parun.Engine.Keyword.grantedBy bakes into the granter's id, and
    -- Benevolent Blessing's rule 702.16p spare is baked there too.
    --
    -- On the KEYWORD, because rule 702.16n's last sentence has another instance
    -- of protection from the same quality remove those permanents as normal,
    -- which needs the two instances to be distinct keys.
    --
    -- Read by the STANDING halves of CR 702.16c and CR 702.16d alone
    -- (Parun.Engine.AttachRestriction.removesGiven), not by the
    -- becoming-attached one, whose spare is rule 702.16p's.
    spares :: Maybe (Filter.Filter keyword)
  }
  deriving (Eq, Ord, Show)
