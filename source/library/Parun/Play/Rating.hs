{-# LANGUAGE Safe #-}

-- | How good a card looks in a limited deck, by its characteristics and its
-- rarity: what a bot builds a deck and drafts by. It reads what a card is and
-- whether its spell targets a creature, never what an effect does, so removal
-- is rated below its worth.
module Parun.Play.Rating where

import qualified Data.Foldable as Foldable
import qualified Data.Set as Set
import qualified Parun.Engine.Card as EngineCard
import qualified Parun.Engine.Quantity as Quantity.Engine
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Power as Power
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Rarity as Rarity
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.TypeLine as TypeLine

-- | A card's rating: its best half's, for a split card.
rate :: Rarity.Rarity -> Card.Card -> Integer
rate rarity = Foldable.maximum . fmap (rateFace rarity) . EngineCard.combinedFaces

rateFace :: Rarity.Rarity -> Face.Face Card.Card -> Integer
rateFace rarity face
  | isBasic face = basicLand
  | EngineCard.isLand face = ofRarity rarity
  | otherwise =
      ofRarity rarity
        + (if EngineCard.isCreature face then 2 + body face + keywords face else 0)
        + (if isOf CardType.Planeswalker face then 3 else 0)
        + (if (EngineCard.isInstant face || EngineCard.isSorcery face || EngineCard.isAura face) && targetsCreature face then 1 else 0)
        - (if Quantity.Engine.manaValueOf face >= 6 then 1 else 0)

-- | A basic land's rating, below every other card's: the least of those is -1,
-- a common creature's with a poor body and a mana value of 6 or more.
basicLand :: Integer
basicLand = -2

ofRarity :: Rarity.Rarity -> Integer
ofRarity rarity = case rarity of
  Rarity.MkCommon -> 0
  Rarity.MkUncommon -> 1
  Rarity.MkRare -> 2
  Rarity.MkMythic -> 3
  Rarity.MkSpecial -> 2

-- | A creature's power and toughness against twice its mana value, between -2
-- and 2. A number not printed counts as 1.
body :: Face.Face Card.Card -> Integer
body face =
  let printed quantity = case quantity of
        Just (Quantity.Literal n) -> n
        _ -> 1
      size = printed (fmap Power.unwrap (Face.power face)) + printed (fmap Toughness.unwrap (Face.toughness face))
   in max (-2) (min 2 (size - 2 * Quantity.Engine.manaValueOf face))

-- | One for each keyword that makes a creature better in combat, at most two.
keywords :: Face.Face Card.Card -> Integer
keywords face =
  let good = Set.fromList [Keyword.Flying, Keyword.Menace, Keyword.Trample, Keyword.Deathtouch, Keyword.Lifelink, Keyword.FirstStrike, Keyword.DoubleStrike, Keyword.TripleStrike]
   in min 2 (toInteger (Set.size (Set.intersection good (Face.keywordSet face))))

isBasic :: Face.Face Card.Card -> Bool
isBasic face = EngineCard.isLand face && Set.member (Supertype.Listed ListedSupertype.Basic) (TypeLine.supertypes (Face.typeLine face))

isOf :: CardType.CardType -> Face.Face Card.Card -> Bool
isOf cardType = Set.member cardType . TypeLine.types . Face.typeLine

-- | Whether the spell, or the Aura's enchant ability, can target a creature on
-- the battlefield.
targetsCreature :: Face.Face Card.Card -> Bool
targetsCreature =
  let open slot = case TargetSlot.pool slot of
        Pool.Creatures -> True
        Pool.AnyTarget -> True
        Pool.Permanents -> narrowed slot
        Pool.PermanentsAnd _ -> narrowed slot
        Pool.SpellsAndPermanents -> narrowed slot
        Pool.CardsInGraveyardAnd _ _ -> False
        Pool.CardsInGraveyard _ -> False
        Pool.CardsInExile -> False
        Pool.CardsInAnte -> False
        Pool.CardsInHand -> False
        Pool.Players -> False
        Pool.PlayersAndPlaneswalkers -> False
        Pool.Spells -> False
        Pool.Abilities -> False
        Pool.SpellsAndAbilities -> False
      narrowed = maybe True (mayBeCreature True) . TargetSlot.filter
   in Foldable.any open . EngineCard.allTargetSlots

-- | Whether some creature, by its card types alone, has this answer from a
-- filter.
mayBeCreature :: Bool -> Filter.Filter keyword -> Bool
mayBeCreature answer matching = case matching of
  Filter.HasCardType cardType -> (cardType == CardType.Creature) == answer
  Filter.Not inner -> mayBeCreature (not answer) inner
  Filter.And every -> (if answer then Foldable.all else Foldable.any) (mayBeCreature answer) every
  Filter.Or some -> (if answer then Foldable.any else Foldable.all) (mayBeCreature answer) some
  _ -> True
