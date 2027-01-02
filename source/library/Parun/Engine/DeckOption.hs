{-# LANGUAGE Safe #-}

-- | The options a player chooses for a card as they build their deck. Each
-- rewrites the printed card (Built Bear's rulings), so no rule but colour
-- identity's (Parun.Engine.Commander.colorIdentity) asks later what was chosen:
-- a copy, a colour or a mana value reads it off the card.
module Parun.Engine.DeckOption where

import qualified Control.Applicative as Applicative
import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Identity as Identity
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.RulesText as RulesText
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.DeckChoice as DeckChoice
import qualified Parun.Types.DeckOption as DeckOption
import qualified Parun.Types.DeckOptions as DeckOptions
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.OptionList as OptionList
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.Power as Power
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.TypeLine as TypeLine

-- | What a card offers as its deck is built, if anything.
offered :: Card.Card -> Maybe (DeckOptions.DeckOptions Card.Card)
offered = Maybe.listToMaybe . Maybe.mapMaybe Face.deckOptions . NonEmpty.toList . Card.faces

-- | What a card's player chooses for it, as their commander (CR 903.3) or not.
choicesFor :: Bool -> Card.Card -> [DeckChoice.DeckChoice Card.Card]
choicesFor asCommander card = Foldable.concatMap DeckOptions.choices (Monad.mfilter (\offer -> asCommander || not (DeckOptions.commanderOnly offer)) (offered card))

-- | The options of one choice, those of a list the rules give after its own.
optionsOf :: DeckChoice.DeckChoice Card.Card -> [DeckOption.DeckOption Card.Card]
optionsOf choice =
  DeckChoice.options choice <> case DeckChoice.every choice of
    Nothing -> []
    Just OptionList.CreatureTypes -> do
      subtype <- Subtype.everyListed
      Just word <- [Subtype.creatureTypeWord subtype]
      -- A word of its own, as a deck list writes an option.
      pure (plain (Text.replace (Text.singleton ' ') (Text.singleton '-') (Text.toLower word))) {DeckOption.subtypes = Set.singleton subtype}
    Just OptionList.NamedAbilities -> fmap (\(word, key) -> (plain word) {DeckOption.fills = [Filter.HasNamedAbility key]}) RulesText.everyNamed

-- | An option of this name adding nothing.
plain :: Text.Text -> DeckOption.DeckOption card
plain name =
  DeckOption.MkDeckOption
    { DeckOption.name = name,
      DeckOption.points = 0,
      DeckOption.mana = ManaCost.MkManaCost [],
      DeckOption.power = 0,
      DeckOption.toughness = 0,
      DeckOption.colorIndicator = Set.empty,
      DeckOption.identityColors = Set.empty,
      DeckOption.subtypes = Set.empty,
      DeckOption.keywords = Map.empty,
      DeckOption.activatedAbilities = [],
      DeckOption.playerAbilities = [],
      DeckOption.triggeredAbilities = [],
      DeckOption.fills = [],
      DeckOption.becomes = Nothing
    }

-- | Every option of these choices.
everyOption :: DeckOptions.DeckOptions Card.Card -> [DeckOption.DeckOption Card.Card]
everyOption = Foldable.concatMap optionsOf . DeckOptions.choices

-- | The options of these names.
named :: Set.Set Text.Text -> DeckOptions.DeckOptions Card.Card -> [DeckOption.DeckOption Card.Card]
named names offer = if Set.null names then [] else filter (\option -> Set.member (DeckOption.name option) names) (everyOption offer)

-- | The options chosen for a printing.
chosen :: Printing.Printing -> [DeckOption.DeckOption Card.Card]
chosen printing = foldMap (named (Printing.options printing)) (offered (Printing.card printing))

-- | Whether these are options a player may leave a card's deck-building with,
-- as their commander or not.
admits :: Bool -> Card.Card -> Set.Set Text.Text -> Bool
admits asCommander card names =
  let choices = choicesFor asCommander card
      pickedFrom choice = Natural.length (filter (\option -> Set.member (DeckOption.name option) names) (optionsOf choice))
      fits choice = pickedFrom choice >= DeckChoice.fewest choice && Foldable.all (pickedFrom choice <=) (DeckChoice.atMost choice)
   in Foldable.sum (fmap pickedFrom choices) == Natural.length names && Foldable.all fits choices

-- | A printing of a card nothing was chosen for yet, with these options chosen.
choose :: Set.Set Text.Text -> Printing.Printing -> Printing.Printing
choose names printing =
  let card = Printing.card printing
      picked = foldMap (named names) . Face.deckOptions
      written face = if Foldable.null (picked face) then face else writeOn (picked face) face
      become = Maybe.listToMaybe (Maybe.mapMaybe DeckOption.becomes (Foldable.concatMap picked (Card.faces card)))
      rewritten = maybe (card {Card.faces = fmap written (Card.faces card)}) (copying card) become
   in refiled printing {Printing.card = rewritten, Printing.options = names} printing

-- | A card that is a copy of another but for the supertypes it prints, still
-- offering what it offered.
copying :: Card.Card -> Card.Card -> Card.Card
copying card other =
  let printed = NonEmpty.head (Card.faces card)
      kept face =
        face
          { Face.deckOptions = Face.deckOptions printed,
            Face.typeLine = (Face.typeLine face) {TypeLine.supertypes = TypeLine.supertypes (Face.typeLine face) <> TypeLine.supertypes (Face.typeLine printed)}
          }
   in card {Card.layout = Card.layout other, Card.faces = fmap kept (Card.faces other)}

-- | A printing whose card offers a name of its own, given this one.
rename :: CardName.CardName -> Printing.Printing -> Printing.Printing
rename name printing =
  let card = Printing.card printing
      face :| others = Card.faces card
   in refiled printing {Printing.card = card {Card.faces = face {Face.name = name} :| others}} printing

-- | The name its player gave a printing, if they gave it one.
newName :: Printing.Printing -> Maybe CardName.CardName
newName printing = do
  offer <- offered (Printing.card printing)
  Monad.guard (DeckOptions.newName offer)
  Face.name (NonEmpty.head (Card.faces (Printing.card printing))) <$ Printing.filedAs printing

-- | A rewritten printing, remembering the name the one it was made from had.
refiled :: Printing.Printing -> Printing.Printing -> Printing.Printing
refiled written before =
  let nameOf = Face.name . NonEmpty.head . Card.faces . Printing.card
   in written {Printing.filedAs = Applicative.asum [Printing.filedAs before, nameOf before <$ Monad.guard (nameOf written /= nameOf before)]}

-- | A face with these options written on it. Two points add {1} to its mana
-- cost: one is free and the last of an even number is charged in full, as
-- Built Bear's rulings have it (2 or 3 points make {1}{G} {2}{G}).
writeOn :: [DeckOption.DeckOption Card.Card] -> Face.Face Card.Card -> Face.Face Card.Card
writeOn options face =
  let total f = Foldable.sum (fmap f options)
      mana = ManaSymbol.Generic (div (total DeckOption.points) 2) : foldMap (ManaCost.unwrap . DeckOption.mana) options
      filters = Foldable.concatMap DeckOption.fills options
   in face
        { Face.manaCost = if Foldable.all (== ManaSymbol.Generic 0) mana then Face.manaCost face else Just (addMana mana (Face.manaCost face)),
          Face.typeLine = (Face.typeLine face) {TypeLine.subtypes = TypeLine.subtypes (Face.typeLine face) <> foldMap (Set.toList . DeckOption.subtypes) options},
          Face.power = fmap (Power.MkPower . raise (total DeckOption.power) . Power.unwrap) (Face.power face),
          Face.toughness = fmap (Toughness.MkToughness . raise (total DeckOption.toughness) . Toughness.unwrap) (Face.toughness face),
          Face.colorIndicator = Face.colorIndicator face <> foldMap DeckOption.colorIndicator options,
          Face.keywords = Map.unionsWith (+) (Face.keywords face : fmap DeckOption.keywords options),
          Face.activatedAbilities = Face.activatedAbilities face <> Foldable.concatMap DeckOption.activatedAbilities options,
          Face.playerAbilities = fmap (filled (Children.playerStaticAbilityChildren (blanks filters))) (Face.playerAbilities face <> Foldable.concatMap DeckOption.playerAbilities options),
          Face.staticAbilities = fmap (filled (Children.staticAbilityChildren (blanks filters))) (Face.staticAbilities face),
          Face.triggeredAbilities = fmap (filled (Children.triggeredAbilityChildren (blanks filters))) (Face.triggeredAbilities face <> Foldable.concatMap DeckOption.triggeredAbilities options)
        }

-- | An ability with its blanks filled.
filled :: (ability -> Identity.Identity ability) -> ability -> ability
filled fillIn = Identity.runIdentity . fillIn

-- | These written into each blank of an ability's children, a Filter.Or of
-- nothing, which matches nothing until then: of a trigger condition, of what a
-- static ability affects, and of a player ability's effect.
blanks :: [Filter.Filter Keyword.Keyword] -> Children.AbilityChildren card ability effect Identity.Identity
blanks filters =
  let fill predicate = case predicate of
        Filter.Or [] -> pure (Filter.Or filters)
        _ -> Children.filterChildren (Children.descending fill) predicate
   in Children.abilityLeaves
        { Children.abilityTrigger = Children.triggerConditionChildren Children.triggerLeaves {Children.triggerFilter = fill},
          Children.abilityAffected = Children.affectedChildren Children.MkAffectedChildren {Children.affectedObjects = pure, Children.affectedFilter = fill, Children.affectedDuration = pure, Children.affectedOrdinal = pure, Children.affectedAmount = pure},
          Children.abilityPlayerEffect = Children.playerEffectChildren Children.playerEffectLeaves {Children.playerFilter = fill}
        }

-- | A mana cost with these symbols added, all its generic mana in the one
-- symbol a printed cost has for it.
addMana :: [ManaSymbol.ManaSymbol] -> Maybe ManaCost.ManaCost -> ManaCost.ManaCost
addMana more cost =
  let symbols = foldMap ManaCost.unwrap cost <> more
      generic symbol = case symbol of
        ManaSymbol.Generic n -> Just n
        _ -> Nothing
      total = Foldable.sum (Maybe.mapMaybe generic symbols)
   in ManaCost.MkManaCost (fmap ManaSymbol.Generic (filter (> 0) [total]) <> filter (Maybe.isNothing . generic) symbols)

-- | A printed number raised by this much.
raise :: Natural.Natural -> Quantity.Quantity -> Quantity.Quantity
raise more quantity = case quantity of
  Quantity.Literal n -> Quantity.Literal (n + toInteger more)
  _ | more == 0 -> quantity
  _ -> Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus quantity (Quantity.Literal (toInteger more))))
