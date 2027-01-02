{-# LANGUAGE Safe #-}

module Parun.Types.DeckOption where

import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.TriggeredAbility as TriggeredAbility

-- | One option a card's player may choose as they build their deck, and what it
-- adds to the printed card (Parun.Engine.DeckOption.choose).
data DeckOption card = MkDeckOption
  { -- | The lower-case word a deck list records it by.
    name :: Text.Text,
    -- | How many points it costs, every two of which add {1} to the mana cost (Built Bear's rulings).
    points :: Natural.Natural,
    -- | The generic mana it adds to the mana cost, which a card printing none then has.
    genericMana :: Natural.Natural,
    power :: Natural.Natural,
    toughness :: Natural.Natural,
    keywords :: Map.Map Keyword.Keyword Natural.Natural,
    activatedAbilities :: [ActivatedAbility.ActivatedAbility card (GrantedAbility.GrantedAbility card)],
    triggeredAbilities :: [TriggeredAbility.TriggeredAbility card (GrantedAbility.GrantedAbility card)]
  }
  deriving (Eq, Ord, Show)
