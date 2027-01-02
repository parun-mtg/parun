{-# LANGUAGE Safe #-}

-- | How a bot turns a limited card pool into a deck: two colours, the best
-- cards of them and lands to match, by simple rules and no chance, so one pool
-- always makes one deck.
module Parun.Play.Limited where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Ord as Ord
import qualified Data.Ratio as Ratio
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural.Type
import qualified Parun.DeckList as DeckList
import qualified Parun.Engine.Card as EngineCard
import qualified Parun.Engine.Conspiracy as Conspiracy
import qualified Parun.Engine.DeckOption as DeckOption.Engine
import qualified Parun.Engine.ManaSymbolText as ManaSymbolText
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.RuleFamily as RuleFamily
import qualified Parun.Exceptions.InvalidCorpus as InvalidCorpus
import qualified Parun.Extra.Int as Int
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Play.CardColors as CardColors
import qualified Parun.Play.Rating as Rating
import qualified Parun.Registry as Registry
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.DeckChoice as DeckChoice
import qualified Parun.Types.DeckOption as DeckOption
import qualified Parun.Types.DeckOptions as DeckOptions
import qualified Parun.Types.DeckRule as DeckRule
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Format as Format
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingEntry as PrintingEntry
import qualified Parun.Types.PrintingIdentity as PrintingIdentity
import qualified Parun.Types.Rarity as Rarity

-- | A deck as the list a player enters with, its sideboard the rest of the
-- pool (CR 100.4b).
render :: Registry.Registry m -> Deck.Deck -> Text.Text
render registry = DeckList.render registry (Just (Text.pack "limited"))

-- | The card pool these printings make up, and those the registry has no card
-- for.
pool :: (Monad m) => Registry.Registry m -> [PrintingIdentity.PrintingIdentity] -> m (Either InvalidCorpus.InvalidCorpus (Map.Map Printing.Printing Natural.Type.Natural, [PrintingIdentity.PrintingIdentity]))
pool registry identities =
  let nameOf = fmap PrintingEntry.card . Registry.printingAt registry
      look identity = maybe (pure (Right Nothing)) (\name -> printed registry name (Just identity)) (nameOf identity)
      sorted looked =
        ( Map.fromListWith (+) (Maybe.mapMaybe (\(_, found) -> fmap (\printing -> (printing, 1)) found) looked),
          fmap fst (filter (Maybe.isNothing . snd) looked)
        )
   in fmap sorted . sequenceA <$> traverse (\identity -> fmap ((,) identity) <$> look identity) identities

-- | A basic land of each colour, as many of which as a limited player likes
-- may join the pool (CR 100.2b).
basics :: (Monad m) => Registry.Registry m -> m (Either InvalidCorpus.InvalidCorpus (Map.Map Color.Color Printing.Printing))
basics registry =
  let lands = Map.fromList (zip Color.five (fmap Text.pack ["Plains", "Island", "Swamp", "Mountain", "Forest"]))
   in fmap (Map.mapMaybe id) . sequenceA <$> traverse (\name -> printed registry name Nothing) lands

-- | A deck with the basic lands a limited player has outside the game without
-- drafting them, "as many as needed" (Sovereign's Realm's ruling of
-- 2016-08-23): more of each than a game plays. As it was in any other format.
stocked :: (Monad m) => Registry.Registry m -> Maybe Format.Format -> Deck.Deck -> m Deck.Deck
stocked registry format deck
  | maybe False (RuleFamily.drafted . Format.rules) format = do
      found <- basics registry
      let lands = either (const []) Map.elems found
      pure deck {Deck.sideboard = Map.unionWith (+) (Deck.sideboard deck) (Map.fromList (fmap (\land -> (land, 40)) lands))}
  | otherwise = pure deck

-- | The printing a deck list's line would name: the card of a name, at a set
-- code and collector number or else its first.
printed :: (Monad m) => Registry.Registry m -> Text.Text -> Maybe PrintingIdentity.PrintingIdentity -> m (Either InvalidCorpus.InvalidCorpus (Maybe Printing.Printing))
printed registry written identity =
  let name = CardName.MkCardName written
      at = fmap (\(PrintingIdentity.MkPrintingIdentity set number) -> (set, number)) identity
      printing = DeckList.printingOf registry 0 name at
      found card = either (const Nothing) Just (card >>= printing)
   in fmap found <$> DeckList.resolveAt registry 0 name at

-- | A printing's rarity (Registry.rarityAt), special for one the registry has
-- none of.
rarityIn :: Registry.Registry m -> Printing.Printing -> Rarity.Rarity
rarityIn registry printing = Maybe.fromMaybe Rarity.MkSpecial (Printing.identity printing >>= Registry.rarityAt registry)

-- | A deck of 40 or more (CR 100.2b) from a pool, given each printing's
-- rarity and a basic land of each colour: two colours ('strongest'), 23
-- spells of them ('chosen'), a third colour's where those run short, and
-- lands ('split'), beside its conspiracies ('conspires'). The rest of the pool
-- is its sideboard.
build :: (Printing.Printing -> Rarity.Rarity) -> Map.Map Color.Color Printing.Printing -> Map.Map Printing.Printing Natural.Type.Natural -> Deck.Deck
build rarityOf plenty pooled =
  let (conspiring, held) = Map.partitionWithKey (\printing _ -> conspires (Printing.card printing)) (Map.mapKeysWith (+) (optioned rarityOf) pooled)
      ordered = ranked rarityOf (Map.filterWithKey (\printing _ -> not (isConspiracy (Printing.card printing))) held)
      castable colors = filter (Foldable.any (const True) . CardColors.castableFaces colors . Printing.card . snd) ordered
      best n cards = (Foldable.sum (fmap fst (take n cards)), Foldable.length cards)
      main = strongest (best spells . castable) pairs
      ours = chosen spells (castable main)
      short = spells - Foldable.length ours
      offColor color = filter (\card -> Foldable.notElem card (castable main)) (castable (Set.insert color main))
      third = Maybe.fromMaybe [] $ do
        others <- NonEmpty.nonEmpty (Set.toList (Set.difference CardColors.every main))
        let color = strongest (best short . offColor) others
        pure (fmap ((,) color) (take short (offColor color)))
      deckSpells = ours <> fmap snd third
      splashed = fmap fst (take 1 third)
      count = 40 - Foldable.length deckSpells
      circled = circle main
      both = filter (Set.isSubsetOf main . CardColors.landColors) (fmap (circled . snd) ordered)
      duals = take (if Foldable.null splashed then count else count - 3) both
      sources color = Foldable.length (filter (Set.member color . CardColors.landColors) duals)
      symbols = symbolsIn (Set.union main (Set.fromList splashed)) (fmap (Printing.card . snd) deckSpells)
      least color = if Map.findWithDefault 0 color symbols == 0 then 0 else max 0 ((if Set.member color main then 6 else 3) - sources color)
      lands = split (count - Foldable.length duals) (Map.mapWithKey (\color n -> (n, least color)) symbols)
      fromPool = tally (fmap (circled . snd) deckSpells <> duals)
      added = Map.fromListWith (+) (Map.elems (Map.intersectionWith (,) plenty (Map.filter (> 0) lands)))
      left = Map.differenceWith (\n used -> let rest = Natural.minusSaturating n used in if rest == 0 then Nothing else Just rest) (Map.mapKeysWith (+) circled held) fromPool
   in (Deck.fromCards (Map.unionWith (+) fromPool added)) {Deck.sideboard = left, Deck.conspiracies = conspiring}

-- | Whether a card is a conspiracy, no part of a deck (CR 315.3).
isConspiracy :: Card.Card -> Bool
isConspiracy = Conspiracy.isConspiracyFace . EngineCard.combined

-- | Whether a bot starts the game with a card: a conspiracy that forbids its
-- deck and its player nothing (CR 315.2 has it as they like).
conspires :: Card.Card -> Bool
conspires card =
  let face = EngineCard.combined card
      forbids effect = case effect of
        PlayerEffect.CantCastMatching _ _ -> True
        _ -> False
      restricting rule = case rule of
        DeckRule.NoneMatching _ -> True
        _ -> False
   in isConspiracy card
        && not (Foldable.any restricting (Face.deckRules face))
        && not (Foldable.any (forbids . PlayerStaticAbility.effect) (Face.playerAbilities face))

-- | How many spells a deck has where its pool allows, beside 17 lands.
spells :: Int
spells = 23

-- | Every copy in a pool with its rating, the best first, and then by name and
-- printing.
ranked :: (Printing.Printing -> Rarity.Rarity) -> Map.Map Printing.Printing Natural.Type.Natural -> [(Integer, Printing.Printing)]
ranked rarityOf held =
  List.sortOn place (Foldable.concatMap (\(printing, count) -> replicate (Natural.toIntSaturating count) (rated rarityOf printing)) (Map.toList held))

-- | A printing with its rating, given each one's rarity.
rated :: (Printing.Printing -> Rarity.Rarity) -> Printing.Printing -> (Integer, Printing.Printing)
rated rarityOf printing = (Rating.rate (rarityOf printing) (Printing.card printing), printing)

-- | Where a rated card stands among others.
place :: (Integer, Printing.Printing) -> (Ord.Down Integer, CardName.CardName, Maybe PrintingIdentity.PrintingIdentity)
place (rating, printing) = (Ord.Down rating, Face.name (EngineCard.combined (Printing.card printing)), Printing.identity printing)

-- | The two colours a deck may be, those of an earlier pair winning a tie.
pairs :: NonEmpty (Set.Set Color.Color)
pairs =
  fmap (\(one, other) -> Set.fromList [one, other]) $
    (Color.White, Color.Blue)
      :| [ (Color.Blue, Color.Black),
           (Color.Black, Color.Red),
           (Color.Red, Color.Green),
           (Color.Green, Color.White),
           (Color.White, Color.Black),
           (Color.Blue, Color.Red),
           (Color.Black, Color.Green),
           (Color.Red, Color.White),
           (Color.Green, Color.Blue)
         ]

-- | The option worth the most, the first of equals.
strongest :: (Ord b) => (a -> b) -> NonEmpty a -> a
strongest worth = NonEmpty.head . NonEmpty.sortWith (Ord.Down . worth)

-- | This many of the cards given best first, or all of them where there are
-- fewer: at least 14 creatures and at most 5 cards of mana value 5 or more,
-- as far as the cards allow both.
chosen :: Int -> [(Integer, Printing.Printing)] -> [(Integer, Printing.Printing)]
chosen n cards =
  let card = Printing.card . snd
      dear = Foldable.all ((>= 5) . Quantity.manaValueOf) . EngineCard.combinedFaces . card
      (costly, cheap) = List.partition dear cards
      (creatures, others) = List.partition (EngineCard.isCreature . EngineCard.combined . card) (List.sortOn place (cheap <> take 5 costly))
      (wanted, spare) = List.splitAt 14 creatures
   in take n (wanted <> List.sortOn place (spare <> others) <> drop 5 costly)

-- | How many coloured mana symbols of each of these colours the cards' costs
-- have, a hybrid symbol counting for each of its colours among them.
symbolsIn :: Set.Set Color.Color -> [Card.Card] -> Map.Map Color.Color Int
symbolsIn colors cards =
  let costs = Foldable.concatMap (foldMap ManaCost.unwrap . Maybe.mapMaybe Face.manaCost . CardColors.castableFaces colors) cards
   in Map.fromSet (\color -> ManaSymbolText.symbolsOfColor color costs) colors

-- | This many basic lands among colours, each given its symbols and the fewest
-- it takes: one at a time to the colour with the most symbols a land.
split :: Int -> Map.Map Color.Color (Int, Int) -> Map.Map Color.Color Natural.Type.Natural
split count wanted =
  let give held = case NonEmpty.nonEmpty (Map.toList held) of
        Just some
          | Foldable.sum held < count ->
              let want (color, n) = (maybe 0 fst (Map.lookup color wanted) Ratio.% (n + 1), Ord.Down n)
               in give (Map.adjust (+ 1) (fst (strongest want some)) held)
        _ -> held
   in fmap Int.toNaturalSaturating (give (fmap snd wanted))

-- | How many of each.
tally :: [Printing.Printing] -> Map.Map Printing.Printing Natural.Type.Natural
tally = Map.fromListWith (+) . fmap (\printing -> (printing, 1))

-- | A printing with as many of a deck's two colours circled as its card says to
-- circle (CR 207.5).
circle :: Set.Set Color.Color -> Printing.Printing -> Printing.Printing
circle colors printing = case Face.circles (EngineCard.combined (Printing.card printing)) of
  0 -> printing
  count -> printing {Printing.circled = Set.take (Natural.toIntSaturating count) colors}

-- | A printing with the options chosen that rate it best, the first of equals,
-- as few as its card needs, and a name given it if it needs one; a card that
-- needs none is left as printed.
optioned :: (Printing.Printing -> Rarity.Rarity) -> Printing.Printing -> Printing.Printing
optioned rarityOf printing = Maybe.fromMaybe printing $ do
  offer <- DeckOption.Engine.offered (Printing.card printing)
  let needed choice = sized (DeckChoice.fewest choice) (DeckOption.Engine.optionsOf choice)
      written picked = if Foldable.null picked then printing else DeckOption.Engine.choose (Set.fromList (fmap DeckOption.name picked)) printing
      named = if DeckOptions.newName offer then DeckOption.Engine.rename (CardName.MkCardName (Text.pack "Parun's Pick")) else id
  some <- NonEmpty.nonEmpty (fmap (written . Foldable.concat) (traverse needed (DeckOption.Engine.choicesFor False (Printing.card printing))))
  pure (named (strongest (fst . rated rarityOf) some))

-- | Each way to take this many of some things, in order.
sized :: Natural.Type.Natural -> [a] -> [[a]]
sized count things
  | count == 0 = [[]]
  | otherwise = do
      thing : rest <- List.tails things
      fmap (thing :) (sized (count - 1) rest)
