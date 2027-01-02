{-# LANGUAGE Safe #-}

module Parun.Types.DeckOption where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TriggeredAbility as TriggeredAbility

-- | One option a card's player may choose as they build their deck, and what it
-- adds to the printed card (Parun.Engine.DeckOption.choose).
data DeckOption card = MkDeckOption
  { -- | The lower-case word a deck list records it by.
    name :: Text.Text,
    -- | How many points it costs, every two of which add {1} to the mana cost (Built Bear's rulings).
    points :: Natural.Natural,
    -- | The mana it adds to the mana cost, which a card printing none then has.
    mana :: ManaCost.ManaCost,
    power :: Natural.Natural,
    toughness :: Natural.Natural,
    -- | CR 204: the colours it adds to the colour indicator.
    colorIndicator :: Set.Set Color.Color,
    -- | The colours it adds to the card's colour identity (CR 903.4) and nothing else.
    identityColors :: Set.Set Color.Color,
    subtypes :: Set.Set Subtype.Subtype,
    keywords :: Map.Map Keyword.Keyword Natural.Natural,
    activatedAbilities :: [ActivatedAbility.ActivatedAbility card (GrantedAbility.GrantedAbility card)],
    playerAbilities :: [PlayerStaticAbility.PlayerStaticAbility],
    triggeredAbilities :: [TriggeredAbility.TriggeredAbility card (GrantedAbility.GrantedAbility card)],
    -- | What it writes into each blank the card's abilities leave, a Filter.Or of nothing: of a
    -- trigger's condition, of what a static ability affects, or of a player ability's effect.
    fills :: [Filter.Filter Keyword.Keyword],
    -- | The card whose copy the whole card becomes, keeping its printed supertypes.
    --
    -- Parun.CardSpec's "a card an option makes of another is that card in the
    -- pool" holds it to the pool's.
    becomes :: Maybe card
  }
  deriving (Eq, Ord, Show)
