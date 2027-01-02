{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

module Parun.LimitedSpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.IO.Class as MonadIO
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Boosters as Boosters
import qualified Parun.DeckList as DeckList
import qualified Parun.Legality as Legality
import qualified Parun.Play.Booster as Play.Booster
import qualified Parun.Play.CardColors as CardColors
import qualified Parun.Play.Draft as Draft
import qualified Parun.Play.Generator as Generator
import qualified Parun.Play.Limited as Limited
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Booster as Booster
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Format as Format
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.Key as Key
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingIdentity as PrintingIdentity
import qualified Parun.Types.Rarity as Rarity
import qualified Parun.Types.RuleFamily as RuleFamily

-- | A section's cards by name.
named :: Map.Map Printing.Printing Natural.Natural -> Map.Map String Natural.Natural
named = Map.mapKeysWith (+) (Text.unpack . CardName.unwrap . Face.name . NonEmpty.head . Card.faces . Printing.card)

spec :: (Stack.HasCallStack, MonadIO.MonadIO n) => Spec.Spec IO n -> DataRoot.DataRoot -> Registry.Registry IO -> n ()
spec s dataRoot registry = Spec.describe s "Limited" $ do
  let sound = (either (S.brokenCorpus s) pure Monad.=<<)
      -- The deck built from a pool of commons: its cards, and its sideboard.
      built counts = do
        cards <- Traversable.for counts $ \(name, count) -> fmap (\card -> (Printing.ofCard card, count)) (S.cardOf s registry name)
        plenty <- sound (Limited.basics registry)
        pure (Limited.build (const Rarity.MkCommon) plenty (Map.fromList cards))
      builds counts main side = do
        deck <- built counts
        Spec.assertEqWith s "main deck" (named (Deck.cards deck)) (Map.fromList main)
        Spec.assertEqWith s "sideboard" (named (Deck.sideboard deck)) (Map.fromList side)

  Spec.it s "CR 315.2 starts with its conspiracies, but one that forbids its deck or its spells" $ do
    deck <- built [("Grizzly Bears", 23), ("Sentinel Dispatch", 1), ("Sovereign's Realm", 1), ("Hymn of the Wilds", 1), ("Double Stroke", 1)]
    Spec.assertEqWith s "in the command zone" (named (Deck.conspiracies deck)) (Map.fromList [("Double Stroke", 1), ("Sentinel Dispatch", 1)])
    Spec.assertEqWith s "in the sideboard" (named (Deck.sideboard deck)) (Map.fromList [("Hymn of the Wilds", 1), ("Sovereign's Realm", 1)])

  Spec.it s "gives a limited player the basic lands they need outside the game, and no other player any" $ do
    forest <- S.printingOf s registry "Forest"
    let deck = (Deck.fromCards (Map.singleton forest 40)) {Deck.sideboard = Map.singleton forest 1}
        under family = Limited.stocked registry (Just (Format.MkFormat family Nothing Set.empty)) deck
    limited <- under RuleFamily.Limited
    Spec.assertEqWith s "limited" (named (Deck.sideboard limited)) (Map.fromList [("Forest", 41), ("Island", 40), ("Mountain", 40), ("Plains", 40), ("Swamp", 40)])
    constructed <- under RuleFamily.Constructed
    Spec.assertEqWith s "constructed" constructed deck

  Spec.it s "plays the two colours with the best cards, and the rest is the sideboard" $
    builds
      [("Grizzly Bears", 12), ("Savannah Lions", 12), ("Shock", 9), ("Unsummon", 9)]
      [("Grizzly Bears", 11), ("Savannah Lions", 12), ("Forest", 8), ("Plains", 9)]
      [("Grizzly Bears", 1), ("Shock", 9), ("Unsummon", 9)]

  Spec.it s "between pairs as good, plays the one with more cards, and then the earlier" $ do
    builds
      [("Glory Seeker", 12), ("Grizzly Bears", 12), ("Walking Corpse", 13)]
      [("Glory Seeker", 12), ("Walking Corpse", 11), ("Plains", 9), ("Swamp", 8)]
      [("Grizzly Bears", 12), ("Walking Corpse", 2)]
    builds
      [("Glory Seeker", 12), ("Grizzly Bears", 12), ("Walking Corpse", 12)]
      [("Glory Seeker", 12), ("Grizzly Bears", 11), ("Plains", 9), ("Forest", 8)]
      [("Grizzly Bears", 1), ("Walking Corpse", 12)]

  Spec.it s "plays hybrid and colourless cards in any colours that cast them" $
    builds
      [("Grizzly Bears", 10), ("Savannah Lions", 10), ("Kitchen Finks", 2), ("Ornithopter", 1), ("Shock", 9)]
      [("Grizzly Bears", 10), ("Savannah Lions", 10), ("Kitchen Finks", 2), ("Ornithopter", 1), ("Forest", 8), ("Plains", 9)]
      [("Shock", 9)]

  Spec.it s "plays 14 creatures ahead of better spells" $
    builds
      [("Elvish Visionary", 20), ("Giant Growth", 20)]
      [("Elvish Visionary", 14), ("Giant Growth", 9), ("Forest", 17)]
      [("Elvish Visionary", 6), ("Giant Growth", 11)]

  Spec.it s "plays 5 cards of mana value 5 or more, and more only for want of others" $ do
    builds
      [("Yargle, Glutton of Urborg", 10), ("Grizzly Bears", 20)]
      [("Yargle, Glutton of Urborg", 5), ("Grizzly Bears", 18), ("Swamp", 6), ("Forest", 11)]
      [("Yargle, Glutton of Urborg", 5), ("Grizzly Bears", 2)]
    builds
      [("Yargle, Glutton of Urborg", 10), ("Grizzly Bears", 15)]
      [("Yargle, Glutton of Urborg", 8), ("Grizzly Bears", 15), ("Swamp", 6), ("Forest", 11)]
      [("Yargle, Glutton of Urborg", 2)]

  Spec.it s "short of 23 spells, splashes the colour that gives the most, with 3 lands for it" $ do
    builds
      [("Grizzly Bears", 10), ("Savannah Lions", 8), ("Shock", 3), ("Unsummon", 1)]
      [("Grizzly Bears", 10), ("Savannah Lions", 8), ("Shock", 3), ("Forest", 9), ("Plains", 7), ("Mountain", 3)]
      [("Unsummon", 1)]
    builds
      [("Grizzly Bears", 11), ("Savannah Lions", 11), ("Shock", 1)]
      [("Grizzly Bears", 11), ("Savannah Lions", 11), ("Shock", 1), ("Forest", 7), ("Plains", 7), ("Mountain", 3)]
      []

  Spec.it s "a pool of next to nothing still makes 40 cards" $ do
    builds [("Shock", 1)] [("Shock", 1), ("Mountain", 39)] []
    empty <- built []
    Spec.assertEqWith s "no pool" (Foldable.sum (Deck.cards empty)) 40

  Spec.it s "splits the basic lands by the cards' mana symbols, at least 6 of each colour" $ do
    builds
      [("Grizzly Bears", 14), ("Savannah Lions", 9)]
      [("Grizzly Bears", 14), ("Savannah Lions", 9), ("Forest", 10), ("Plains", 7)]
      []
    builds
      [("Grizzly Bears", 20), ("Savannah Lions", 3)]
      [("Grizzly Bears", 20), ("Savannah Lions", 3), ("Forest", 11), ("Plains", 6)]
      []

  Spec.it s "plays the lands that make both its colours, and circles both on Cryptic Spires" $ do
    builds
      [("Grizzly Bears", 12), ("Savannah Lions", 11), ("Selesnya Guildgate", 2), ("Jungle Hollow", 1), ("Forest", 3)]
      [("Grizzly Bears", 12), ("Savannah Lions", 11), ("Selesnya Guildgate", 2), ("Forest", 8), ("Plains", 7)]
      [("Jungle Hollow", 1), ("Forest", 3)]
    deck <- built [("Grizzly Bears", 12), ("Savannah Lions", 11), ("Cryptic Spires", 1)]
    Spec.assertEqWith s "circled" (Set.delete Set.empty (Set.map Printing.circled (Map.keysSet (Deck.cards deck)))) (Set.singleton (Set.fromList [Color.White, Color.Green]))

  Spec.it s "chooses a number for every Common Curve Filler, in the deck or beside it" $ do
    deck <- built [("Common Curve Filler", 30)]
    let fillers = Map.filterWithKey (\printing _ -> S.printingName printing == CardName.MkCardName (Text.pack "Common Curve Filler"))
        counts held = Map.toList (Map.mapKeysWith (+) (Set.size . Printing.options) (fillers held))
    Spec.assertEqWith s "one each" (counts (Deck.cards deck), counts (Deck.sideboard deck)) ([(1, 23)], [(1, 7)])

  Spec.it s "chooses one word for an Inspirational Antelope, of as many as there are" $ do
    deck <- built [("Inspirational Antelope", 30)]
    Spec.assertEqWith s "one" (Set.map (Set.size . Printing.options) (Set.filter (\printing -> S.printingName printing == CardName.MkCardName (Text.pack "Inspirational Antelope")) (Map.keysSet (Deck.cards deck)))) (Set.singleton 1)

  Spec.it s "chooses all a Favorite Missing Character needs, a name among them" $ do
    deck <- built [("Your Favorite Missing Character", 30)]
    check <- Legality.named dataRoot (Text.pack "limited") >>= either (Spec.assertFailure s . Text.unpack) pure
    let characters = filter (Maybe.isJust . Printing.filedAs) (Map.keys (Deck.cards deck))
    Spec.assertEqWith s "two colours and an ability" (fmap (Set.size . Printing.options) characters) [3]
    Spec.assertEqWith s "legal" (check GameSettings.plain Nothing deck) []

  Spec.it s "a card is worth its printing's rarity: Lightning Bolt uncommon in A25, common in LEA" $ do
    let at set number = PrintingIdentity.MkPrintingIdentity (Text.pack set) (Text.pack number)
        (lea, a25) = (at "LEA" "161", at "A25" "141")
    known <- fmap (Map.map fst) (sound (Draft.known registry [lea, a25]))
    Spec.assertEqWith s "A25's over LEA's" (liftA2 (-) (Map.lookup a25 known) (Map.lookup lea known)) (Just 1)

  Spec.it s "a pool says which printings it has no card for" $ do
    let known = PrintingIdentity.MkPrintingIdentity (Text.pack "MIR") (Text.pack "1")
        unknown = PrintingIdentity.MkPrintingIdentity (Text.pack "MIR") (Text.pack "9999")
    (held, missing) <- sound (Limited.pool registry [known, unknown, known])
    Spec.assertEqWith s "held" (fmap (Bifunctor.first Printing.identity) (Map.toList held)) [(Just known, 2)]
    Spec.assertEqWith s "missing" missing [unknown]

  Spec.it s "six boosters of every set make a legal deck of 40 cards that reads back" $ do
    paths <- Boosters.listRoot (Boosters.rootIn dataRoot)
    plenty <- sound (Limited.basics registry)
    check <- Legality.named dataRoot (Text.pack "limited") >>= either (Spec.assertFailure s . Text.unpack) pure
    let key = Key.UnsafeKey (Seq.replicate 8 15454)
    Foldable.for_ (zip [0 ..] (Map.toList paths)) $ \(n, (code, path)) -> do
      booster <- Boosters.load path >>= either (Spec.assertFailure s . Text.unpack) pure
      (every, _) <- sound (Limited.pool registry (Foldable.concatMap (Map.keys . Play.Booster.printingsOf) (Booster.sheets booster)))
      let colours = Map.fromList (fmap (\printing -> (Printing.identity printing, CardColors.cardColors (Printing.card printing))) (Map.keys every))
          coloured identity = Map.findWithDefault Set.empty (Just identity) colours
          packs = State.evalState (Monad.replicateM 6 (Play.Booster.open coloured booster)) (Generator.fromKey (Generator.derive key n))
      (held, missing) <- sound (Limited.pool registry (Foldable.concat packs))
      let deck = Limited.build (Limited.rarityIn registry) plenty held
          about = (Text.unpack code <>)
      Spec.assertEqWith s (about "'s missing cards") missing []
      Spec.assertEqWith s (about "'s size") (Foldable.sum (Deck.cards deck)) 40
      Spec.assertEqWith s (about "'s violations") (check GameSettings.plain (Just (Legality.poolOf (Deck.fromCards held))) deck) []
      -- Every card of the pool is in the deck, its sideboard or the command
      -- zone, basic lands beside.
      let used = Map.unionsWith (+) (fmap named [Deck.cards deck, Deck.sideboard deck, Deck.conspiracies deck])
      Spec.assertEqWith s (about "'s lost cards") (Map.differenceWith (\count most -> if count > most then Just count else Nothing) (named held) used) Map.empty
      listed <- sound (DeckList.parse registry (Limited.render registry deck))
      Spec.assertEqWith s (about "'s bad lines") (DeckList.problems listed) []
      Spec.assertEqWith s (about "'s format") (fmap snd (DeckList.format listed)) (Just (Text.pack "limited"))
      Spec.assertEqWith s (about "'s list") (DeckList.deck listed) deck
