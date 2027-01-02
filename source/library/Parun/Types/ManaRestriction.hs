{-# LANGUAGE Safe #-}

module Parun.Types.ManaRestriction where

import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.ManaSymbolKind as ManaSymbolKind
import qualified Parun.Types.TurnUpProcedure as TurnUpProcedure

-- | CR 106.6: the payments this mana may be spent on. Unless `prohibits` is
-- set, Nothing on a field refuses that kind of payment outright, and @Just f@
-- permits it when the object being paid for matches @f@. With `prohibits` set,
-- the fields name the payments the mana may not pay for and leave every other
-- open.
--
-- Plotting (CR 116.2k) and combat's toll (CR 508.1j \/ 509.1f) have no field
-- here; `paysCostsContaining` reaches every kind.
--
-- Every field Nothing would be mana no payment may spend, which Parun.CardSpec
-- lints out of the pool.
data ManaRestriction = MkManaRestriction
  { -- | CR 601.2h: a spell being cast, the filter asked of the spell.
    casts :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 602.2b: an ability being activated, the filter asked of its source.
    activations :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 602.2b \/ 118.12: an ability this keyword indicates, activated or paying on resolution.
    keywordAbilities :: Maybe (KeywordDesignator.KeywordDesignator Keyword.Keyword),
    -- | CR 116.2m \/ 709.5e: unlocking a half, the filter asked of the permanent.
    unlocks :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 116.2b: turning a permanent face up, the filter asked of the permanent.
    turnsFaceUp :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 116.2b: turning a permanent face up by one of these procedures, whatever the permanent.
    turnUpProcedures :: Set.Set TurnUpProcedure.TurnUpProcedure,
    -- | CR 116.2h \/ 702.143a: foretelling a card, the filter asked of the card.
    foretells :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 106.6: the fields name what this mana can't be spent on, rather than all it can.
    prohibits :: Bool,
    -- | CR 106.6 / 107.4b: the mana may pay a cost's generic mana.
    paysGeneric :: Bool,
    -- | CR 106.6: the mana may also pay any cost containing one of these symbols.
    paysCostsContaining :: Set.Set ManaSymbolKind.ManaSymbolKind,
    -- | CR 601.2i: `casts` admits only the nth spell its caster casts in the turn, whatever the others.
    nthCast :: Maybe Natural.Natural,
    -- | CR 106.6 / 111.1: `casts` and `activations` admit only what could create a token.
    --
    -- (docs/decisions/which-spells-and-abilities-put-tokens-onto-the-battlefield.md)
    makesTokens :: Bool,
    -- | CR 118.12: a cost paid as a spell or ability resolves, the filter asked of its source.
    resolutions :: Maybe (Filter.Filter Keyword.Keyword)
  }
  deriving (Eq, Ord, Show)

-- | Every field Nothing. The one exhaustive construction site outside the
-- codec, so that -Werror names a field added later here.
none :: ManaRestriction
none =
  MkManaRestriction
    { casts = Nothing,
      activations = Nothing,
      keywordAbilities = Nothing,
      unlocks = Nothing,
      turnsFaceUp = Nothing,
      turnUpProcedures = Set.empty,
      foretells = Nothing,
      prohibits = False,
      paysGeneric = True,
      paysCostsContaining = Set.empty,
      nthCast = Nothing,
      makesTokens = False,
      resolutions = Nothing
    }

-- | CR 106.6: only casts that match this filter.
onlyCasts :: Filter.Filter Keyword.Keyword -> ManaRestriction
onlyCasts f = none {casts = Just f}
