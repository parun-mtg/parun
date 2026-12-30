{-# LANGUAGE Safe #-}

module Parun.Types.CardAbilities where

import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LentCards as LentCards
import qualified Parun.Types.LoyaltyKind as LoyaltyKind

-- | The payload of Parun.Types.Modification's GainCardAbilities arm: where to
-- walk, which cards there lend the object their abilities, which abilities, and
-- the restrictions each activated one gains.
data CardAbilities = MkCardAbilities
  { from :: LentCards.LentCards,
    -- | Matched against each card `from` walks, framed by the effect's source.
    cards :: Filter.Filter Keyword.Keyword,
    -- | CR 603.1: whether each lends its triggered abilities as well.
    triggered :: Bool,
    -- | CR 605.1a: the one kind of activated ability each lends; Nothing for both.
    only :: Maybe AbilityKind.AbilityKind,
    -- | CR 606.2: the one loyalty kind of activated ability each lends; Nothing for both.
    loyalty :: Maybe LoyaltyKind.LoyaltyKind,
    restrictions :: [ActivationRestriction.ActivationRestriction]
  }
  deriving (Eq, Ord, Show)
