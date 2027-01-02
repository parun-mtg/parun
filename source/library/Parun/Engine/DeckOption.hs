{-# LANGUAGE Safe #-}

-- | The options a player chooses for a card as they build their deck. Each
-- rewrites the printed card (Built Bear's rulings), so no rule asks later what
-- was chosen: a copy, a colour or a mana value reads it off the card.
module Parun.Engine.DeckOption where

import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.Card as Card
import qualified Parun.Types.DeckOption as DeckOption
import qualified Parun.Types.DeckOptions as DeckOptions
import qualified Parun.Types.Face as Face
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.Power as Power
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Toughness as Toughness

-- | What a card offers as its deck is built, if anything.
offered :: Card.Card -> Maybe (DeckOptions.DeckOptions Card.Card)
offered = Maybe.listToMaybe . Maybe.mapMaybe Face.deckOptions . NonEmpty.toList . Card.faces

-- | Whether these are options a player may leave a card's deck-building with.
admits :: Card.Card -> Set.Set Text.Text -> Bool
admits card chosen = case offered card of
  Nothing -> Set.null chosen
  Just offer ->
    Set.isSubsetOf chosen (Set.fromList (fmap DeckOption.name (DeckOptions.options offer)))
      && (not (DeckOptions.exactlyOne offer) || Set.size chosen == 1)

-- | A printing of a card nothing was chosen for yet, with these options chosen.
choose :: Set.Set Text.Text -> Printing.Printing -> Printing.Printing
choose chosen printing =
  let card = Printing.card printing
      written face = maybe face (\offer -> writeOn (filter (\option -> Set.member (DeckOption.name option) chosen) (DeckOptions.options offer)) face) (Face.deckOptions face)
   in printing {Printing.card = card {Card.faces = fmap written (Card.faces card)}, Printing.options = chosen}

-- | A face with these options written on it. Two points add {1} to its mana
-- cost: one is free and the last of an even number is charged in full, as
-- Built Bear's rulings have it (2 or 3 points make {1}{G} {2}{G}).
writeOn :: [DeckOption.DeckOption Card.Card] -> Face.Face Card.Card -> Face.Face Card.Card
writeOn chosen face =
  let total f = Foldable.sum (fmap f chosen)
      mana = total DeckOption.genericMana + div (total DeckOption.points) 2
   in face
        { Face.manaCost = if mana == 0 then Face.manaCost face else Just (addGeneric mana (Face.manaCost face)),
          Face.power = fmap (Power.MkPower . raise (total DeckOption.power) . Power.unwrap) (Face.power face),
          Face.toughness = fmap (Toughness.MkToughness . raise (total DeckOption.toughness) . Toughness.unwrap) (Face.toughness face),
          Face.keywords = Map.unionsWith (+) (Face.keywords face : fmap DeckOption.keywords chosen),
          Face.activatedAbilities = Face.activatedAbilities face <> Foldable.concatMap DeckOption.activatedAbilities chosen,
          Face.triggeredAbilities = Face.triggeredAbilities face <> Foldable.concatMap DeckOption.triggeredAbilities chosen
        }

-- | A mana cost with this much more generic mana, in the one symbol a printed
-- cost has for it.
addGeneric :: Natural.Natural -> Maybe ManaCost.ManaCost -> ManaCost.ManaCost
addGeneric more cost =
  let symbols = foldMap ManaCost.unwrap cost
      generic symbol = case symbol of
        ManaSymbol.Generic n -> Just n
        _ -> Nothing
   in ManaCost.MkManaCost (ManaSymbol.Generic (more + Foldable.sum (Maybe.mapMaybe generic symbols)) : filter (Maybe.isNothing . generic) symbols)

-- | A printed number raised by this much.
raise :: Natural.Natural -> Quantity.Quantity -> Quantity.Quantity
raise more quantity = case quantity of
  Quantity.Literal n -> Quantity.Literal (n + toInteger more)
  _ | more == 0 -> quantity
  _ -> Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus quantity (Quantity.Literal (toInteger more))))
