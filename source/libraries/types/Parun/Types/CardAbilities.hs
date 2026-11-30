{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.CardAbilities where

import qualified Data.Data as Data
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LentCards as LentCards
import qualified Parun.Types.LoyaltyKind as LoyaltyKind

-- | The payload of Parun.Types.Modification's GainCardAbilities arm: where to
-- walk, which cards there lend the object their activated abilities, whether
-- they lend their triggered ones too, which kinds of activated one, and the restrictions each activated one
-- gains.
data CardAbilities = MkCardAbilities
  { from :: LentCards.LentCards,
    -- | Matched against each card `from` walks, framed by the effect's source:
    -- a pile linked to it (Filter.IsExiledWithSource, Myr Welder) or any other
    -- quality of the card (Mairsil, the Pretender's "cards you own in exile
    -- with cage counters on them", Conspicuous Snoop's "a Goblin card").
    cards :: Filter.Filter Keyword.Keyword,
    -- | CR 603.1: whether each lends its triggered abilities as well (Koh, the
    -- Face Stealer's "all activated and triggered abilities").
    triggered :: Bool,
    -- | CR 605.1a: the one kind of activated ability each lends, or Nothing
    -- for both (Sharkey, Tyrant of the Shire's "except mana abilities").
    only :: Maybe AbilityKind.AbilityKind,
    -- | CR 606.2: the one loyalty kind of activated ability each lends, or
    -- Nothing for both (Scheming Fence's "except for loyalty abilities").
    loyalty :: Maybe LoyaltyKind.LoyaltyKind,
    restrictions :: [ActivationRestriction.ActivationRestriction]
  }
  deriving (Data.Data, Eq, Ord, Show)
