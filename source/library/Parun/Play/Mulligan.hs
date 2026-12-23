{-# LANGUAGE Safe #-}

-- | The search bot's mulligan policy (CR 103.5): whether to keep a hand, and
-- which of its cards to put on the bottom, read off the projected
-- characteristics of the hand and the land share of the deck.
module Parun.Play.Mulligan where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Ord as Ord
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Mana as Mana
import qualified Parun.Engine.ManaAbility as ManaAbility
import qualified Parun.Engine.ManaSymbolText as ManaSymbolText
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.Production as Production
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Subtype as Subtype
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.MulliganDecision as MulliganDecision
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Zone as Zone

-- | Whether to keep `hand` on `gs` once `owed` of its cards go to the bottom,
-- and which `owed` cards go: the highest mana values among the nonland cards
-- and the lands making fewest colours the kept ones need, leaving lands as
-- near the deck's share of the hand as there are ('landShare', 'keptLands'). Kept at five cards or fewer;
-- above that, kept when the hand left holds between 2 and its size less 2
-- lands, and a nonland card no dearer than the deck's 'cheap' ones whose
-- coloured symbols its lands can each pay ('castable').
policy :: GameState.GameState -> Natural.Natural -> [ObjectId.ObjectId] -> (MulliganDecision.MulliganDecision, [ObjectId.ObjectId])
policy gs owed hand =
  let cards = fmap (\oid -> (oid, Projection.project oid gs)) hand
      size = toInteger (Foldable.length hand) - toInteger owed
      (lands, spells) = List.partition (isLand . snd) cards
      landsKept = keptLands (landShare (deckOf gs hand)) size (List.genericLength lands) (List.genericLength spells)
      -- Stable: of two of one mana value, the later in hand is bottomed.
      (spellsKept, spellsBottomed) = List.genericSplitAt (size - landsKept) (List.sortOn (manaValueOf . snd) spells)
      needed = foldMap (Set.fromList . Foldable.concatMap ManaSymbolText.symbolColors . symbolsOf . snd) spellsKept
      makes = Map.fromList (fmap (\(oid, pc) -> (oid, producible gs oid pc)) lands)
      madeBy oid = Map.findWithDefault Set.empty oid makes
      -- The lands making the most colours a kept spell needs are kept first.
      (landsKeptIds, landsBottomed) = List.genericSplitAt landsKept (List.sortOn (Ord.Down . Set.size . Set.intersection needed . madeBy) (fmap fst lands))
      colours = foldMap madeBy landsKeptIds
      keeps =
        size <= 5
          || ( 2 <= landsKept
                 && landsKept <= size - 2
                 && Foldable.any (castable (cheap (deckOf gs hand)) colours . snd) spellsKept
             )
   in ( if keeps then MulliganDecision.Keep else MulliganDecision.Mulligan,
        fmap fst spellsBottomed <> landsBottomed
      )

-- | The cards of the library and `hand` of the hand's owner, who knows their
-- own deck list; none with no library.
deckOf :: GameState.GameState -> [ObjectId.ObjectId] -> [PC.ProjectedCharacteristics]
deckOf gs hand =
  let owners = Set.fromList (Maybe.mapMaybe (\oid -> Object.owner <$> Game.lookupObject oid gs) hand)
      library = foldMap (\pid -> Game.zoneMembers Zone.Library pid gs) owners
   in if Foldable.null library then [] else fmap (\oid -> Projection.project oid gs) (hand <> library)

-- | The lands among a deck's cards, and those cards; 2 in 5 of none.
landShare :: [PC.ProjectedCharacteristics] -> (Integer, Integer)
landShare deck = if Foldable.null deck then (2, 5) else (List.genericLength (filter isLand deck), List.genericLength deck)

-- | The highest mana value an opening hand counts on casting early: the
-- median of the deck's nonland cards', from 2 to 4; 3 of none.
cheap :: [PC.ProjectedCharacteristics] -> Integer
cheap deck =
  let values = List.sort (fmap manaValueOf (filter (not . isLand) deck))
   in maybe 3 (max 2 . min 4) (Maybe.listToMaybe (drop (div (Foldable.length values) 2) values))

-- | How many of `lands` lands a hand of `size` cards keeps beside `spells`
-- nonland cards: as close to the share of `size` as they allow, rounded up,
-- and to 2 at least.
keptLands :: (Integer, Integer) -> Integer -> Integer -> Integer -> Integer
keptLands (part, whole) size lands spells =
  let target = max 2 (div (part * size + whole - 1) whole)
   in max (max 0 (size - spells)) (min (min lands size) target)

-- | Whether a card is a land (CR 205.2a).
isLand :: PC.ProjectedCharacteristics -> Bool
isLand = Set.member CardType.Land . PC.cardTypes

-- | A card's mana value (CR 202.3), none read as 0.
manaValueOf :: PC.ProjectedCharacteristics -> Integer
manaValueOf = Maybe.fromMaybe 0 . PC.manaValue

-- | The symbols of a card's mana cost (CR 202.1).
symbolsOf :: PC.ProjectedCharacteristics -> [ManaSymbol.ManaSymbol]
symbolsOf = foldMap ManaCost.unwrap . PC.manaCost

-- | Whether a nonland card of mana value `most` or less has every coloured
-- symbol of its cost payable by one of `colours` (CR 107.4e's hybrid by either
-- half).
castable :: Integer -> Set.Set Color.Color -> PC.ProjectedCharacteristics -> Bool
castable most colours pc =
  manaValueOf pc <= most
    && Foldable.all (\symbol -> let wanted = ManaSymbolText.symbolColors symbol in Foldable.null wanted || Foldable.any (\x -> Set.member x colours) wanted) (symbolsOf pc)

-- | The colours the card `oid` on `gs` could add: its basic land types' (CR
-- 305.6) and its mana abilities' (CR 605.1a), each production read as
-- Parun.Engine.Production.produced reads it. A production that reads the board
-- adds what the board gives it now, and nothing where that is unknown.
producible :: GameState.GameState -> ObjectId.ObjectId -> PC.ProjectedCharacteristics -> Set.Set Color.Color
producible gs oid pc =
  let intrinsic = Subtype.intrinsicManaOf pc
      additions = Foldable.concatMap (Maybe.mapMaybe ManaAbility.manaProduced . Modal.allEffects . ActivatedAbility.modal) (filter ManaAbility.isManaAbility (PC.activatedAbilities pc))
      typesOf addition = case Production.produced Nothing Map.empty (Game.acquisitionOf oid gs) oid gs (ManaAddition.production addition) of
        Production.Settles types -> types
        Production.Offers _ types -> NonEmpty.toList types
        Production.PerSymbol symbols -> Foldable.concatMap (Foldable.concatMap snd . NonEmpty.toList . snd) symbols
   in Mana.colorsAmong (intrinsic <> Foldable.concatMap typesOf additions)
