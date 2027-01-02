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
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.Power as Power
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TypeLine as TypeLine

-- | What a card offers as its deck is built, if anything.
offered :: Card.Card -> Maybe (DeckOptions.DeckOptions Card.Card)
offered = Maybe.listToMaybe . Maybe.mapMaybe Face.deckOptions . NonEmpty.toList . Card.faces

-- | The options of one choice, each creature type (CR 205.3m) among them where
-- it offers those.
optionsOf :: DeckChoice.DeckChoice Card.Card -> [DeckOption.DeckOption Card.Card]
optionsOf choice =
  DeckChoice.options choice <> do
    Monad.guard (DeckChoice.creatureTypes choice)
    subtype <- Subtype.everyListed
    Just word <- [Subtype.creatureTypeWord subtype]
    -- A word of its own, as a deck list writes an option.
    pure (plain (Text.replace (Text.singleton ' ') (Text.singleton '-') (Text.toLower word))) {DeckOption.subtypes = Set.singleton subtype}

-- | An option of this name adding nothing.
plain :: Text.Text -> DeckOption.DeckOption card
plain name =
  DeckOption.MkDeckOption
    { DeckOption.name = name,
      DeckOption.points = 0,
      DeckOption.genericMana = 0,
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

-- | Whether these are options a player may leave a card's deck-building with.
admits :: Card.Card -> Set.Set Text.Text -> Bool
admits card names = case offered card of
  Nothing -> Set.null names
  Just offer ->
    let fits choice =
          let count = Natural.length (filter (\option -> Set.member (DeckOption.name option) names) (optionsOf choice))
           in count >= DeckChoice.fewest choice && Foldable.all (count <=) (DeckChoice.atMost choice)
     in Natural.length (named names offer) == Natural.length names && Foldable.all fits (DeckOptions.choices offer)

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
      mana = total DeckOption.genericMana + div (total DeckOption.points) 2
   in face
        { Face.manaCost = if mana == 0 then Face.manaCost face else Just (addGeneric mana (Face.manaCost face)),
          Face.typeLine = (Face.typeLine face) {TypeLine.subtypes = TypeLine.subtypes (Face.typeLine face) <> foldMap (Set.toList . DeckOption.subtypes) options},
          Face.power = fmap (Power.MkPower . raise (total DeckOption.power) . Power.unwrap) (Face.power face),
          Face.toughness = fmap (Toughness.MkToughness . raise (total DeckOption.toughness) . Toughness.unwrap) (Face.toughness face),
          Face.colorIndicator = Face.colorIndicator face <> foldMap DeckOption.colorIndicator options,
          Face.keywords = Map.unionsWith (+) (Face.keywords face : fmap DeckOption.keywords options),
          Face.activatedAbilities = Face.activatedAbilities face <> Foldable.concatMap DeckOption.activatedAbilities options,
          Face.playerAbilities = Face.playerAbilities face <> Foldable.concatMap DeckOption.playerAbilities options,
          Face.triggeredAbilities = fmap (fillIn (Foldable.concatMap DeckOption.fills options)) (Face.triggeredAbilities face) <> Foldable.concatMap DeckOption.triggeredAbilities options
        }

-- | A triggered ability with these written into each blank its condition
-- leaves, a Filter.Or of nothing, which matches nothing until then.
fillIn :: [Filter.Filter Keyword.Keyword] -> TriggeredAbility.TriggeredAbility card ability -> TriggeredAbility.TriggeredAbility card ability
fillIn filters ability =
  let fill predicate = case predicate of
        Filter.Or [] -> Filter.Or filters
        _ -> Identity.runIdentity (Children.filterChildren (Children.descending (Identity.Identity . fill)) predicate)
   in if Foldable.null filters
        then ability
        else ability {TriggeredAbility.condition = Identity.runIdentity (Children.triggerConditionChildren Children.triggerLeaves {Children.triggerFilter = Identity.Identity . fill} (TriggeredAbility.condition ability))}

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
