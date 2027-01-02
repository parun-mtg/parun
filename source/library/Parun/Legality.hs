{-# LANGUAGE Safe #-}

-- Answering one question: does this deck obey its format's construction rules,
-- and if not, every way it does not?
--
-- Validation before a game, never part of one: Parun.Engine.Setup.newGame
-- takes any deck, and a caller that wants a legal one asks here first. Beside
-- Parun.DeckList because a deck list is the other half of what a player hands
-- over.
module Parun.Legality where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.ByteString as ByteString
import qualified Data.Char as Char
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Ord as Ord
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Codec.Format as Format.Codec
import qualified Parun.Codec.Legality as Legality.Codec
import qualified Parun.Codec.LegalityTable as LegalityTable.Codec
import qualified Parun.DeckList as DeckList
import qualified Parun.Engine.Ante as Ante
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Commander.Designation as Designation
import qualified Parun.Engine.Companion as Companion
import qualified Parun.Engine.Conspiracy as Conspiracy
import qualified Parun.Engine.DeckOption as DeckOption
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.PregameExile as PregameExile.Engine
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.RuleFamily as RuleFamily.Engine
import qualified Parun.Engine.Subtype as Subtype.Engine
import qualified Parun.Extra.Encoding as Encoding.Extra
import qualified Parun.Extra.Int as Int
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Registry.Bundle as Bundle
import qualified Parun.Trustworthy.Directory as Directory
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.DeckLimit as DeckLimit
import qualified Parun.Types.DeckOptions as DeckOptions
import qualified Parun.Types.DeckRule as DeckRule
import qualified Parun.Types.DraftBooster as DraftBooster
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Format as Format
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Legality as Legality
import qualified Parun.Types.LegalityTable as LegalityTable
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.PregameExile as PregameExile
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingFacts as PrintingFacts
import qualified Parun.Types.RuleFamily as RuleFamily
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.StickerSheet as StickerSheet
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Violation as Violation

-- | Every violation of the format's rules and pool, for a game played with the
-- settings given, from every rule: none stops at the first failure. A limited
-- format's deck is checked against the card pool given (see 'fromPool'), any
-- other format's ignores it.
check :: LegalityTable.LegalityTable -> GameSettings.GameSettings -> Format.Format -> Maybe CardPool -> Deck.Deck -> [Violation.Violation]
check table settings format cardPool deck = Foldable.concatMap ($ deck) (bannedCards : rules table settings format cardPool)

-- | CR 100.2b / 100.4b: a limited player's card pool, how many cards of each
-- English name it holds.
type CardPool = Map.Map CardName.CardName Natural.Natural

-- | The card pool a deck list holds, by name, counting the sections 'fromPool'
-- counts: a pool written as a list.
poolOf :: Deck.Deck -> CardPool
poolOf deck = Map.fromListWith (+) (fmap (Bifunctor.first Card.deckName) (Map.toList (fromPoolCards deck)))

-- | The construction rules a format imposes, each a predicate over a deck.
rules :: LegalityTable.LegalityTable -> GameSettings.GameSettings -> Format.Format -> Maybe CardPool -> [Deck.Deck -> [Violation.Violation]]
rules table settings format cardPool =
  let standing = fmap (poolStanding table) (Format.pool format)
      restricted printing = Foldable.any (\standingOf -> standingOf printing == Just (Just Legality.Restricted)) standing
      -- CR 903.5a / 903.12d: exactly so many cards, commanders included. CR
      -- 903.5b: one of each name but a basic land, unless a card's own
      -- deckLimit says otherwise (CR 101.1).
      --
      -- CR 903.13f: a Commander Draft deck has no maximum and no copy limit but
      -- a card's own or its card pool's (CR 903.13f(2)), and is limited play
      -- (CR 903.13a), so CR 315.1's and CR 123.2a's constructed rules stay out.
      commander family =
        let brawl = family == RuleFamily.Brawl
            draft = family == RuleFamily.CommanderDraft
            size = RuleFamily.Engine.minimumDeckSize family
         in [\deck -> atLeastReduced (ledMinimum size deck) withCommander deck, prohibitedBeside, releasedInChosenYear, conspiraciesInDeck]
              <> ( do
                     Monad.guard (not draft)
                     [commanderAtMost size]
                 )
              <> [copiesAtMost Nothing restricted (if draft then Nothing else Just 1) withCommander, noSideboard, commanders settings {GameSettings.brawl = brawl, GameSettings.format = Just format}, \deck -> inIdentity (ledMinimum size deck) brawl deck]
              <> foldMap (pure . inPool) standing
              <> ( do
                     Monad.guard draft
                     Just held <- [cardPool]
                     pure (\deck -> fromPool (addedCommanders (Format.boosters format) held deck) deck)
                 )
              <> [anteCards settings]
              <> (if draft then [] else [conspiracies, stickerSheets])
              <> [deckChoices table, supplementary family settings, vanguardCard, exiledBeforeGame (RuleFamily.Engine.drafted family)]
   in case Format.rules format of
        -- CR 100.2a / 100.4a.
        RuleFamily.Constructed -> [atLeast Nothing (RuleFamily.Engine.minimumDeckSize RuleFamily.Constructed) inDeck, prohibitedBeside, copiesAtMost Nothing restricted (Just 4) bothSections] <> foldMap (pure . sideboardAtMost) (RuleFamily.Engine.maximumSideboard RuleFamily.Constructed) <> foldMap (pure . inPool) standing <> [anteCards settings, conspiracies, stickerSheets, deckChoices table, supplementary RuleFamily.Constructed settings, vanguardCard, exiledBeforeGame (RuleFamily.Engine.drafted RuleFamily.Constructed)]
        -- CR 100.2b: no copy limit beyond the product's own, but a card's own
        -- "up to N" still caps the deck: Nazgûl's ruling of 2023-06-16 keeps a
        -- tenth in the sideboard.
        RuleFamily.Limited -> [atLeastReduced (RuleFamily.Engine.minimumDeckSize RuleFamily.Limited) inDeck, prohibitedBeside, conspiraciesInDeck, copiesAtMost Nothing restricted Nothing inDeck] <> foldMap (pure . inPool) standing <> foldMap (pure . fromPool) cardPool <> [anteCards settings, deckChoices table, supplementary RuleFamily.Limited settings, vanguardCard, exiledBeforeGame (RuleFamily.Engine.drafted RuleFamily.Limited)]
        -- CR 903.5.
        RuleFamily.Commander -> commander RuleFamily.Commander
        -- CR 903.12a: Commander's rules, with CR 903.12c's commander, CR
        -- 903.12d's size and CR 903.12e's basic lands.
        RuleFamily.Brawl -> commander RuleFamily.Brawl
        -- CR 903.13f.
        RuleFamily.CommanderDraft -> commander RuleFamily.CommanderDraft

-- Deck and sideboard together: CR 100.4a counts the sideboard, and a card
-- barred from the deck is barred from both (CR 407.3).
bothSections :: Deck.Deck -> Map.Map Printing.Printing Natural.Natural
bothSections = Map.unionWith (+) <$> inDeck <*> Deck.sideboard

-- The cards a deck's size is counted from: its banked ones too, which "still
-- count toward your deck minimum" (Memory Bank).
inDeck :: Deck.Deck -> Map.Map Printing.Printing Natural.Natural
inDeck = Map.unionWith (+) <$> Deck.cards <*> Deck.banked

-- CR 100.2a / 100.2b: a minimum deck size, counting the cards `counted`
-- picks: the deck and not the sideboard (CR 100.4), and its commanders where
-- CR 903.5a counts them, or the supplementary deck `pile` names.
atLeast :: Maybe SideDeck.SideDeck -> Natural.Natural -> (Deck.Deck -> Map.Map Printing.Printing Natural.Natural) -> Deck.Deck -> [Violation.Violation]
atLeast pile least counted deck =
  let size = Foldable.sum (counted deck)
   in (Monad.guard (size < least) *> [Violation.TooFewCards pile size least])

-- CR 100.2b / 315.5a: `atLeast` of the deck, the minimum less what the
-- conspiracies its player starts the game with take off it.
atLeastReduced :: Natural.Natural -> (Deck.Deck -> Map.Map Printing.Printing Natural.Natural) -> Deck.Deck -> [Violation.Violation]
atLeastReduced least counted deck =
  let conspiring = fmap (\(printing, count) -> (Card.combined (Printing.card printing), count)) (Map.toList (Deck.conspiracies deck))
   in atLeast Nothing (Conspiracy.reducedMinimum conspiring least) counted deck

-- CR 903.5e: the minimum deck size the deck's commander states, or else this
-- one. CR 903.5a's maximum stays the format's.
ledMinimum :: Natural.Natural -> Deck.Deck -> Natural.Natural
ledMinimum least deck = Conspiracy.statedMinimum (fmap (Card.frontFace . Printing.card) (Map.keys (Deck.commander deck))) least

-- CR 101.1 / 315.5a / 902.3 / 903.5e: no card in the starting deck that its
-- commander forbids there, or a conspiracy or the vanguard its player starts
-- the game with, by the card's printed characteristics and its printing.
prohibitedBeside :: Deck.Deck -> [Violation.Violation]
prohibitedBeside deck = Set.toList . Set.fromList $ do
  beside <-
    fmap (Card.combined . Printing.card) (Map.keys (Deck.conspiracies deck) <> Foldable.toList (Deck.vanguard deck))
      <> fmap (Card.frontFace . Printing.card) (Map.keys (Deck.commander deck))
  DeckRule.NoneMatching matching <- Set.toList (Face.deckRules beside)
  printing <- Map.keys (withCommander deck)
  Monad.guard (Filter.matches (Filter.contextFor Teams.none Nothing Nothing) (Projection.viewOfPrinting printing) matching)
  pure (Violation.ProhibitedCard (Card.deckName printing) (Face.name beside))

-- CR 101.1 / 903.5e: no card but one released in the year chosen for a
-- commander that asks for one, that commander aside, so none where no year was
-- chosen
-- (docs/decisions/whether-the-generational-historian-must-be-released-in-its-year.md).
releasedInChosenYear :: Deck.Deck -> [Violation.Violation]
releasedInChosenYear deck = Set.toList . Set.fromList $ do
  commander <- Map.keys (Deck.commander deck)
  let face = Card.frontFace (Printing.card commander)
  Monad.guard (Set.member DeckRule.ReleasedInChosenYear (Face.deckRules face))
  printing <- filter (/= commander) (Map.keys (withCommander deck))
  Monad.guard (Maybe.isNothing (Printing.chosenYear commander) || (Printing.facts printing >>= PrintingFacts.year) /= Printing.chosenYear commander)
  pure (Violation.ProhibitedCard (Card.deckName printing) (Face.name face))

-- CR 903.5a / 903.12d: a maximum deck size, counting as `atLeast` does.
atMost :: Natural.Natural -> (Deck.Deck -> Map.Map Printing.Printing Natural.Natural) -> Deck.Deck -> [Violation.Violation]
atMost most counted deck =
  let size = Foldable.sum (counted deck)
   in (Monad.guard (size > most) *> [Violation.TooManyCards size most])

-- CR 903.5a / 903.12d: atMost, unless a card the deck designates as its
-- commander lifts the maximum (CR 903.5e), legal commander or not, as
-- inIdentity reads them. Read off the front face, as
-- Parun.Engine.Commander.Designation.soleCommander reads CR 903.3a's ability.
commanderAtMost :: Natural.Natural -> Deck.Deck -> [Violation.Violation]
commanderAtMost most deck
  | Foldable.any (Set.member DeckRule.NoMaximumDeckSize . Face.deckRules . Card.frontFace . Printing.card) (Map.keys (Deck.commander deck)) = []
  | otherwise = atMost most withCommander deck

-- CR 100.2d: each supplementary deck brought holds only its kind of card, as
-- many as its rule asks, of as few names. A Commander or Brawl deck is built
-- ahead of time, so in constructed play (CR 100.2a), and a Commander Draft
-- deck in limited play (CR 903.13a); and a Brawl or Commander Draft game is a
-- Commander game (CR 903.12a, 903.13g), so CR 904.13a's option covers it.
supplementary :: RuleFamily.RuleFamily -> GameSettings.GameSettings -> Deck.Deck -> [Violation.Violation]
supplementary family settings deck =
  let limited = family == RuleFamily.Limited || family == RuleFamily.CommanderDraft
      commanderGame = family == RuleFamily.Commander || family == RuleFamily.Brawl || family == RuleFamily.CommanderDraft
      judge (pile, held) =
        let sized least limit = atLeast (Just pile) least (const held) deck <> copiesAtMost (Just pile) (const False) limit (const held) deck
            (belongs, rule) = case pile of
              -- CR 718.2b / 718.2a.
              SideDeck.Attraction -> (\card -> Game.sideDeckBackOf card == Just SideDeck.Attraction, if limited then sized 3 Nothing else sized 10 (Just 1))
              -- The Unstable FAQ's rulings of 2018-01-19 (Applied Aeronautics):
              -- in limited play any number, duplicates allowed; in constructed
              -- at least fifteen, no two of a name.
              SideDeck.Contraption -> (\card -> Game.sideDeckBackOf card == Just SideDeck.Contraption, if limited then [] else sized 15 (Just 1))
              -- CR 901.3. Under CR 901.15a's communal deck every seat's cards
              -- are one deck, so one seat's share is not sized alone: checkGame
              -- sizes the whole.
              SideDeck.Planar -> (\card -> hasType CardType.Plane card || hasType CardType.Phenomenon card, if GameSettings.singlePlanarDeck settings then [] else planarDeck 1 held)
              -- CR 904.13d / 904.3.
              SideDeck.Scheme -> (hasType CardType.Scheme, if commanderGame then sized 10 (Just 1) else sized 20 (Just 2))
         in ( do
                card <- Set.toList (Set.fromList (fmap Printing.card (Map.keys held)))
                Monad.guard (not (belongs card))
                pure (Violation.MisplacedCard pile (Face.name (Card.combined card)))
            )
              <> rule
   in foldMap judge (Map.toList (Map.filter (not . Map.null) (Deck.sideDecks deck)))

-- CR 902.3: the vanguard a deck brings is a vanguard card. Deck.vanguard holds
-- one, which is CR 902.1's limit.
vanguardCard :: Deck.Deck -> [Violation.Violation]
vanguardCard deck = do
  printing <- Maybe.maybeToList (Deck.vanguard deck)
  let face = Card.combined (Printing.card printing)
  Monad.guard (not (Set.member CardType.Vanguard (TypeLine.types (Face.typeLine face))))
  pure (Violation.NotVanguardCard (Face.name face))

-- | Every violation of the construction rules a game states of every
-- player's deck together, one deck a seat: CR 901.15a's communal planar deck
-- under the single planar deck option, and CR 902.3's vanguard card for each
-- player once any brings one. Parun.Legality.check judges each deck alone.
checkGame :: GameSettings.GameSettings -> [Deck.Deck] -> [Violation.Violation]
checkGame settings decks =
  let players = Natural.length decks
      pooled = Map.unionsWith (+) (fmap (Map.findWithDefault Map.empty SideDeck.Planar . Deck.sideDecks) decks)
      communal = if GameSettings.singlePlanarDeck settings && not (Map.null pooled) then planarDeck players pooled else []
      missing = Natural.length (filter (Maybe.isNothing . Deck.vanguard) decks)
      vanguards = Monad.guard ((missing > 0) && (missing < players)) *> [Violation.MissingVanguard missing players]
   in communal <> vanguards

-- CR 901.3 / 901.15a: a planar deck's size and names, and its phenomena, for
-- a deck shared by this many players: one for a player's own.
planarDeck :: Natural.Natural -> Map.Map Printing.Printing Natural.Natural -> [Violation.Violation]
planarDeck players held =
  let phenomena = Foldable.sum (Map.filterWithKey (\printing _ -> hasType CardType.Phenomenon (Printing.card printing)) held)
      most = 2 * players
      whole = Deck.fromCards held
   in atLeast (Just SideDeck.Planar) (min 40 (10 * players)) Deck.cards whole
        <> copiesAtMost (Just SideDeck.Planar) (const False) (Just 1) Deck.cards whole
        <> (Monad.guard (phenomena > most) *> [Violation.TooManyPhenomena phenomena most])

-- Whether a card's combined type line has the card type.
hasType :: CardType.CardType -> Card.Type.Card -> Bool
hasType cardType card = Set.member cardType (TypeLine.types (Face.typeLine (Card.combined card)))

-- Deck, sideboard and commanders together.
everySection :: Deck.Deck -> Map.Map Printing.Printing Natural.Natural
everySection deck = Map.unionWith (+) (bothSections deck) (Deck.commander deck)

-- CR 100.2b / 100.4b: the cards a limited deck draws from its card pool: deck,
-- sideboard and commanders (CR 903.13f(2)), the conspiracies taken from the
-- sideboard (CR 315.2), the cards exiled before the game (CR 607.2n), and the
-- Attraction (CR 718.2b) and Contraption (the Unstable FAQ) decks.
fromPoolCards :: Deck.Deck -> Map.Map Printing.Printing Natural.Natural
fromPoolCards deck = Map.unionsWith (+) ([everySection deck, Deck.conspiracies deck] <> Map.elems (Deck.exiledBeforeGame deck) <> fmap (\pile -> Map.findWithDefault Map.empty pile (Deck.sideDecks deck)) [SideDeck.Attraction, SideDeck.Contraption])

-- CR 100.2b: each card 'fromPoolCards' counts but a basic land card is one
-- the card pool holds, and no more of a name than the pool holds. Names are
-- compared as copiesAtMost compares them.
fromPool :: CardPool -> Deck.Deck -> [Violation.Violation]
fromPool held deck =
  let tallies =
        Map.fromListWith
          (+)
          ( do
              (printing, count) <- Map.toList (fromPoolCards deck)
              Monad.guard (not (basicLand (Printing.card printing)))
              pure (Card.deckName printing, count)
          )
      judge (written, count) = case Map.lookup written held of
        Nothing -> [Violation.NotInCardPool written]
        Just most -> Monad.guard (count > most) *> [Violation.TooManyCopies Nothing written count most]
   in foldMap judge (Map.toList tallies)

-- CR 903.13e: a Commander Draft card pool, with the cards named The Prismatic
-- Piper or Faceless One its boosters let the deck add, up to two of each,
-- counting only those the deck designates as its commanders.
addedCommanders :: Set.Set DraftBooster.DraftBooster -> CardPool -> Deck.Deck -> CardPool
addedCommanders boosters held deck =
  let designated = poolOf (Deck.fromCards (Deck.commander deck))
      added name from = do
        Monad.guard (Foldable.any (\x -> Set.member x boosters) from)
        let written = CardName.MkCardName (Text.pack name)
        Just count <- [Map.lookup written designated]
        pure (written, min 2 count)
   in Map.unionWith (+) held (Map.fromList (added "The Prismatic Piper" [DraftBooster.CommanderLegends, DraftBooster.CommanderMasters] <> added "Faceless One" [DraftBooster.BattleForBaldursGate]))

-- CR 903.5a: the deck with its commanders, which it counts among its cards.
withCommander :: Deck.Deck -> Map.Map Printing.Printing Natural.Natural
withCommander deck = Map.unionWith (+) (inDeck deck) (Deck.commander deck)

-- Partner with itself (Mothers Yamazaki): a Commander deck, whose limit is one,
-- may hold two. Every other format's limit is higher.
partnersWithItself :: Card.Type.Card -> Bool
partnersWithItself card =
  let face = Card.frontFace card
   in Set.member (Keyword.PartnerWith (Face.name face)) (Face.keywordSet face)

-- CR 100.2a / 100.4a: at most so many cards of one English name, among the
-- cards `counted` picks: one for a card the pool restricts, else any number where
-- a commander says so (anyNumberAllowed), else the card's own deckLimit where it
-- prints one, else the format's limit, and none for a basic land card; `pile`
-- names the supplementary deck counted, if one is.
-- Names are compared as Parun.Engine.Card.deckName has them;
-- no card in the pool has an interchangeable name (CR 201.3b), so equal names
-- are the whole of it.
copiesAtMost :: Maybe SideDeck.SideDeck -> (Printing.Printing -> Bool) -> Maybe Natural.Natural -> (Deck.Deck -> Map.Map Printing.Printing Natural.Natural) -> Deck.Deck -> [Violation.Violation]
copiesAtMost pile restricted limit counted deck =
  let freed = anyNumberAllowed deck
      limitOf printing card
        | restricted printing = Just 1
        | freed printing = Nothing
        | otherwise = case Face.deckLimit (Card.combined card) of
            Nothing -> if partnersWithItself card then fmap (max 2) limit else limit
            Just (DeckLimit.UpTo most) -> Just most
            Just DeckLimit.AnyNumber -> Nothing
            Just DeckLimit.NotInStartingDeck -> limit
      -- A card its own text keeps out of this deck altogether.
      barred own = case own of
        DeckLimit.UpTo _ -> False
        DeckLimit.AnyNumber -> False
        DeckLimit.NotInStartingDeck -> True
   in let tallies =
            Map.fromListWith
              (\(_, _, new) (printing, card, old) -> (printing, card, old + new))
              ( do
                  (printing, count) <- Map.toList (counted deck)
                  let card = Printing.card printing
                  Monad.guard (not (basicLand card))
                  pure (Card.deckName printing, (printing, card, count))
              )
       in ( do
              (written, (printing, card, count)) <- Map.toList tallies
              Just most <- [limitOf printing card]
              Monad.guard (count > most)
              pure (Violation.TooManyCopies pile written count most)
          )
            <> ( do
                   -- The deck alone, whatever `counted` adds (CR 103.2a).
                   (printing, count) <- Map.toList (Deck.cards deck)
                   Monad.guard (Foldable.any barred (Face.deckLimit (Card.combined (Printing.card printing))))
                   pure (Violation.TooManyCopies pile (Card.deckName printing) count 0)
               )

-- CR 101.1: does a commander of this deck let it hold any number of this card,
-- by the card's printed characteristics (Mister Cheddar, Cheese Sliver)?
--
-- Unprinted: a commander asking Filter.Printed, since copiesAtMost asks of one
-- printing for every copy of the name.
anyNumberAllowed :: Deck.Deck -> Printing.Printing -> Bool
anyNumberAllowed deck held = Foldable.any (Filter.matches (Filter.contextFor Teams.none Nothing Nothing) (Projection.viewOfPrinting held)) $ do
  printing <- Map.keys (Deck.commander deck)
  DeckRule.AnyNumberOf matching <- Set.toList (Face.deckRules (Card.frontFace (Printing.card printing)))
  pure matching

-- CR 100.4a: a maximum sideboard size.
sideboardAtMost :: Natural.Natural -> Deck.Deck -> [Violation.Violation]
sideboardAtMost most deck =
  let size = Foldable.sum (Deck.sideboard deck)
   in (Monad.guard (size > most) *> [Violation.SideboardTooLarge size most])

-- CR 903.5f: no sideboard, but for one card with companion, which CR
-- 702.139a reveals from outside the game and Parun.DeckList's Companion
-- section brings in the sideboard.
noSideboard :: Deck.Deck -> [Violation.Violation]
noSideboard deck =
  let companion = Foldable.any (Foldable.any isCompanion . Face.keywordSet . Card.combined . Printing.card) (Map.keys (Deck.sideboard deck))
      isCompanion keyword = case keyword of
        Keyword.Companion {} -> True
        _ -> False
   in sideboardAtMost (if companion then 1 else 0) deck

-- CR 903.3 / 903.12c / 702.124: a commander, designated as
-- Parun.Engine.Commander.Designation.designations allows; each card of a refused
-- designation is reported.
commanders :: GameSettings.GameSettings -> Deck.Deck -> [Violation.Violation]
commanders settings deck
  | Map.null (Deck.commander deck) = [Violation.NoCommander]
  | Map.null (Designation.designations settings deck) = fmap (Violation.IllegalCommander . Card.deckName) (Map.keys (Deck.commander deck))
  | otherwise = []

-- CR 903.5c / 903.5d: each card of the deck inside the combined colour identity
-- of the cards it designates (CR 702.124c), legal commanders or not. Nothing
-- without one, which CR 903.4f leaves undefined. Deck.cards alone, since a
-- companion is not in the deck.
--
-- CR 903.5e: a card the deck designates as its commander exempts the cards its
-- AnyColorIdentity filters match, read off its front face, each candidate
-- judged by its printed characteristics with nothing in play. So does a
-- companion saying it of its own deck (The Mystery Booster) whose condition
-- (CR 702.139a) the deck meets, being no companion otherwise.
--
-- CR 903.5e: a ChosenExtraColor filter admits the cards it matches whose
-- identity the commander's plus one colour covers, the same colour for all. A
-- deck list states no colour, so the one admitting the most cards stands in:
-- the deck is legal under some choice exactly when it is under that one.
--
-- CR 903.12e: under a Brawl commander with no colour, basic land cards of one
-- basic land type are exempt. The type the most basic land cards have stands in
-- likewise, which is sound because each has at most one.
inIdentity :: Natural.Natural -> Bool -> Deck.Deck -> [Violation.Violation]
inIdentity size brawl deck
  | Map.null (Deck.commander deck) = []
  | otherwise =
      let identity = foldMap Commander.colorIdentity (Map.keys (Deck.commander deck))
          basics =
            Map.fromListWith
              (+)
              ( do
                  (printing, count) <- Map.toList (Deck.cards deck)
                  Monad.guard (basicLand (Printing.card printing))
                  subtype <- Set.toList (landTypes printing)
                  pure (subtype, count)
              )
          chosen = if brawl && Set.null identity then fmap fst (Maybe.listToMaybe (List.sortOn (Ord.Down . snd) (Map.toList basics))) else Nothing
          exempt printing = basicLand (Printing.card printing) && Foldable.any (\x -> Set.member x (landTypes printing)) chosen
          widened = do
            printing <- Map.keys (Deck.commander deck) <> filter accompanies (Map.keys (Deck.sideboard deck))
            DeckRule.AnyColorIdentity matching <- Set.toList (Face.deckRules (Card.frontFace (Printing.card printing)))
            pure matching
          -- docs/decisions/whether-a-banked-card-cast-from-exile-stays-banked.md.
          accompanies = Foldable.any (Companion.met context size (Map.toList (withCommander deck {Deck.banked = Map.empty}))) . Companion.conditionOn . Printing.card
          context = Filter.contextFor Teams.none Nothing Nothing
          matches printing = Filter.matches context (Projection.viewOfPrinting printing)
          admitted printing = Foldable.any (matches printing) widened
          within extra printing = Set.isSubsetOf (deckColors printing) (foldMap Set.singleton extra <> identity)
          candidates = filter (\printing -> not (exempt printing) && not (admitted printing) && not (within Nothing printing)) (Map.keys (Deck.cards deck))
          admits matching color printing = matches printing matching && within (Just color) printing
          choose matching = admits matching (Foldable.maximumBy (Ord.comparing (\color -> (Foldable.length (filter (admits matching color) candidates), Ord.Down color))) Color.five)
          extraColors = do
            printing <- Map.keys (Deck.commander deck)
            DeckRule.ChosenExtraColor matching <- Set.toList (Face.deckRules (Card.frontFace (Printing.card printing)))
            pure (choose matching)
          extended printing = Foldable.any ($ printing) extraColors
          outside printing = not (exempt printing) && not (admitted printing) && not (within Nothing printing) && not (extended printing)
       in fmap Violation.OutsideColorIdentity (Set.toList (Set.fromList (fmap Card.deckName (filter outside (Map.keys (Deck.cards deck))))))

-- CR 903.5c / 903.5d: a card's colour identity, and the colours of mana its
-- basic land types make (CR 305.6), which a basic land's reminder text keeps
-- out of its identity (CR 903.4c).
deckColors :: Printing.Printing -> Set.Set Color.Color
deckColors printing =
  Commander.colorIdentity printing
    <> Set.fromList
      ( do
          Just (ManaType.Colored color) <- fmap Subtype.Engine.subtypeMana (Set.toList (landTypes printing))
          pure color
      )

-- CR 305.6: the basic land types on any of a card's faces.
landTypes :: Printing.Printing -> Set.Set Subtype.Subtype
landTypes printing = Set.filter (Maybe.isJust . Subtype.Engine.subtypeMana) (foldMap (Set.fromList . TypeLine.subtypes . Face.typeLine) (Card.Type.faces (Printing.card printing)))

-- A card's standing in one pool: Nothing for a card the table does not have,
-- and Just Nothing for one the pool does not have, which is not legal there.
poolStanding :: LegalityTable.LegalityTable -> Text.Text -> Printing.Printing -> Maybe (Maybe Legality.Legality)
poolStanding table pool printing = fmap (Map.lookup pool) (Map.lookup (Card.printingKey printing) (LegalityTable.cards table))

-- Each card of deck and sideboard the pool bans, does not have, or the table
-- cannot say of. A restricted card is copiesAtMost's.
inPool :: (Printing.Printing -> Maybe (Maybe Legality.Legality)) -> Deck.Deck -> [Violation.Violation]
inPool standing =
  let judge (written, printing) = case standing printing of
        Nothing -> [Violation.NoLegalityData written]
        Just Nothing -> [Violation.NotLegalCard written]
        Just (Just Legality.Banned) -> [Violation.BannedCard written]
        Just (Just Legality.Restricted) -> []
        Just (Just Legality.Legal) -> []
   in foldMap judge . cardsIn

-- CR 113.6n: each card of deck and sideboard that says it is banned, which
-- holds in every format.
bannedCards :: Deck.Deck -> [Violation.Violation]
bannedCards deck = do
  (written, printing) <- cardsIn deck
  Monad.guard (Foldable.any Face.banned (Card.Type.faces (Printing.card printing)))
  pure (Violation.BannedCard written)

-- CR 607.2n: the cards exiled before the game with cards of each name are ones
-- an ability of that name exiles, and as many as some number of the deck's
-- cards of that name, each revealed, exile between them (Arcane Savant's and
-- Volatile Chimera's rulings of 2016-08-23). Whether a card was drafted is the
-- deck's own statement in limited play and false in constructed
-- (docs/decisions/which-cards-a-player-drafted-that-arent-in-their-deck.md).
exiledBeforeGame :: Bool -> Deck.Deck -> [Violation.Violation]
exiledBeforeGame drafted deck =
  let context = Filter.contextFor Teams.none Nothing Nothing
      judge (written, exiled) =
        let revealable = do
              (printing, count) <- Map.toList (Deck.cards deck)
              let face = Card.combined (Printing.card printing)
              Monad.guard (Face.name face == written)
              Just exile <- [Face.pregameExile face]
              pure (exile, count)
            -- How many of them the deck could reveal; two printings of one name
            -- print one ability, so which one is read does not matter.
            copies = Foldable.sum (fmap snd revealable)
            exiling = fmap fst (Maybe.listToMaybe revealable)
            total = Foldable.sum exiled
            allowed exile = drafted && PregameExile.Engine.admits exile copies total
            matches exile printing = Filter.matches context (Projection.viewOfPrinting printing) (PregameExile.filter exile)
         in ( do
                Monad.guard (total > 0)
                Monad.guard (not (Foldable.any allowed exiling))
                [Violation.PregameExileCount written total]
            )
              <> do
                Just exile <- [exiling]
                printing <- Map.keys exiled
                Monad.guard (not (matches exile printing))
                pure (Violation.PregameExileMismatch (Card.deckName printing) written)
   in foldMap judge (Map.toList (Deck.exiledBeforeGame deck))

-- CR 407.3: no ante card in deck or sideboard of a game not played for ante,
-- with a pool or without one.
anteCards :: GameSettings.GameSettings -> Deck.Deck -> [Violation.Violation]
anteCards settings deck = fmap (\(written, _) -> Violation.AnteCard written) (filter (\(_, printing) -> Ante.barred settings (Card.combined (Printing.card printing))) (cardsIn deck))

-- CR 315.3: no conspiracy card in the deck itself.
conspiraciesInDeck :: Deck.Deck -> [Violation.Violation]
conspiraciesInDeck deck = Set.toList (Set.fromList (fmap Violation.ConspiracyInDeck (conspiracyNames (withCommander deck))))

-- CR 315.1: no conspiracy card in constructed play, sideboard included, or
-- brought to the command zone.
conspiracies :: Deck.Deck -> [Violation.Violation]
conspiracies deck = Set.toList (Set.fromList (fmap Violation.ConspiracyCard (conspiracyNames (Map.unionWith (+) (everySection deck) (Deck.conspiracies deck)))))

-- The names of the conspiracy cards among these.
conspiracyNames :: Map.Map Printing.Printing Natural.Natural -> [CardName.CardName]
conspiracyNames = fmap Face.name . filter Conspiracy.isConspiracyFace . fmap (Card.combined . Printing.card) . Map.keys

-- CR 207.5: the colours circled on each copy of a card that instructs it, in
-- deck, sideboard and commanders, and none on any other card; and likewise the
-- options chosen, and the name given, which is no card's the table has. Each
-- name and choice once.
deckChoices :: LegalityTable.LegalityTable -> Deck.Deck -> [Violation.Violation]
deckChoices table deck =
  Set.toList $
    Set.fromList
      ( do
          printing <- Map.keys (bothSections deck) <> Map.keys (Deck.commander deck)
          let face = Card.combined (Printing.card printing)
              name = Card.deckName printing
              circled = Int.toNaturalSaturating (Set.size (Printing.circled printing))
              instructed = Face.circles face
              chosen = Printing.options printing
              given = DeckOption.newName printing
              unnamed = Foldable.any DeckOptions.newName (Face.deckOptions face) && Maybe.isNothing given
          (Monad.guard (circled /= instructed) *> [Violation.MiscircledCard name circled instructed])
            <> (Monad.guard (not (DeckOption.admits (Printing.card printing) chosen)) *> [Violation.MischosenCard name chosen])
            <> (Monad.guard (unnamed || Foldable.any (isCardName table) given) *> [Violation.MisnamedCard name given])
      )

-- CR 201.1: whether a card the table has is so named, by any face, upper and
-- lower case alike.
isCardName :: LegalityTable.LegalityTable -> CardName.CardName -> Bool
isCardName table name =
  let folded = Text.toCaseFold . Text.strip
      wanted = folded (CardName.unwrap name)
      -- A key's faces, its variant's brackets off the last (Card.cardKey).
      names key = fmap folded (Foldable.concatMap (Text.Extra.splitOn ('/' :| "/")) [key, fst (Text.Extra.breakOn (Text.pack " (") key)])
   in Foldable.any (Foldable.elem wanted . names) (Map.keys (LegalityTable.cards table))

-- CR 123.2a: a constructed player who brings sticker sheets brings at least
-- ten, each unique; one who brings none plays without stickers. A Commander
-- deck is built ahead of time, so constructed play (CR 100.2a). Sheets are
-- told apart by name, as Parun.DeckList's Stickers section names them.
stickerSheets :: Deck.Deck -> [Violation.Violation]
stickerSheets deck =
  let brought = Deck.stickerSheets deck
      size = Natural.length brought
      tallies = Map.fromListWith (+) (fmap (\sheet -> (StickerSheet.name sheet, 1 :: Natural.Natural)) (Foldable.toList brought))
   in ( do
          Monad.guard (not (Foldable.null brought))
          Monad.guard (size < 10)
          [Violation.TooFewStickerSheets size 10]
      )
        <> fmap (uncurry Violation.DuplicateStickerSheet) (filter (\(_, count) -> count > 1) (Map.toList tallies))

-- A printing of each card of deck, sideboard and commanders once, with its name, which two
-- different cards can share (Card.variant).
cardsIn :: Deck.Deck -> [(CardName.CardName, Printing.Printing)]
cardsIn deck =
  Map.elems
    ( Map.fromList
        ( do
            printing <- Map.keys (everySection deck)
            let name = Card.deckName printing
            pure ((name, Card.printingKey printing), (name, printing))
        )
    )

-- CR 205.4c: the supertype makes a basic land, not the name or a basic land
-- type, so snow basics and Wastes are exempt and Dryad Arbor is not.
basicLand :: Card.Type.Card -> Bool
basicLand card =
  let typeLine = Face.typeLine (Card.combined card)
   in Set.member (Supertype.Listed ListedSupertype.Basic) (TypeLine.supertypes typeLine) && Set.member CardType.Land (TypeLine.types typeLine)

-- | Everything wrong with a deck list, as lines a person can read: its bad
-- lines, then its deck's violations of the format asked for or its header
-- names, against the card pool given, in a game with `settings`' options
-- (CR 800.2), such as ante (CR 407.3). Beside them, the format checked, found
-- by `lookUp` as 'assess' finds it.
report :: (Text.Text -> IO (Either Text.Text Checker)) -> GameSettings.GameSettings -> Maybe Text.Text -> Maybe CardPool -> DeckList.Listed -> IO (Maybe Text.Text, [Text.Text])
report lookUp settings asked cardPool listed = do
  (format, lines', violations) <- assess lookUp settings asked cardPool listed
  pure (format, lines' <> fmap explain violations)

-- | 'report' with its violations unexplained, each format's check found by
-- `lookUp` ('named', or 'namedIn' a table already loaded): the format
-- checked, the list's own problems and a format that would not load, then
-- the violations.
assess :: (Text.Text -> IO (Either Text.Text Checker)) -> GameSettings.GameSettings -> Maybe Text.Text -> Maybe CardPool -> DeckList.Listed -> IO (Maybe Text.Text, [Text.Text], [Violation.Violation])
assess lookUp settings asked cardPool listed = do
  let (format, disagreement) = DeckList.formatFor asked listed
      lines' = fmap (DeckList.explain (const Nothing)) (DeckList.problems listed <> disagreement)
  checked <- traverse lookUp format
  pure $ case checked of
    Nothing -> (format, lines', [])
    Just (Left problem) -> (format, lines' <> [problem], [])
    Just (Right known) -> (format, lines', known settings cardPool (DeckList.deck listed))

-- | The card a violation is about; none for one about the deck as a whole.
namedCard :: Violation.Violation -> Maybe CardName.CardName
namedCard violation = case violation of
  Violation.TooFewCards {} -> Nothing
  Violation.TooManyCards {} -> Nothing
  Violation.TooManyCopies _ written _ _ -> Just written
  Violation.SideboardTooLarge {} -> Nothing
  Violation.BannedCard written -> Just written
  Violation.NotLegalCard written -> Just written
  Violation.NoLegalityData written -> Just written
  Violation.AnteCard written -> Just written
  Violation.MiscircledCard written _ _ -> Just written
  Violation.MischosenCard written _ -> Just written
  Violation.MisnamedCard written _ -> Just written
  Violation.ConspiracyCard written -> Just written
  Violation.ConspiracyInDeck written -> Just written
  Violation.NoCommander -> Nothing
  Violation.IllegalCommander written -> Just written
  Violation.OutsideColorIdentity written -> Just written
  Violation.TooFewStickerSheets {} -> Nothing
  Violation.DuplicateStickerSheet {} -> Nothing
  Violation.TooManyPhenomena {} -> Nothing
  Violation.MisplacedCard _ written -> Just written
  Violation.NotInCardPool written -> Just written
  Violation.NotVanguardCard written -> Just written
  Violation.MissingVanguard {} -> Nothing
  Violation.PregameExileCount written _ -> Just written
  Violation.PregameExileMismatch exiled _ -> Just exiled
  Violation.ProhibitedCard written _ -> Just written

-- | The fewest cards a deck of the format a name means that the data
-- directory ships may hold (RuleFamily.Engine.minimumDeckSize), whether
-- its commander counts toward them (RuleFamily.Engine.designatesCommander),
-- and the most its sideboard may, if so limited
-- (RuleFamily.Engine.maximumSideboard); none for a name meaning none.
sizesFor :: DataRoot.DataRoot -> Text.Text -> IO (Maybe (Natural.Natural, Bool, Maybe Natural.Natural))
sizesFor dataRoot name = either (const Nothing) (\format -> Just (RuleFamily.Engine.minimumDeckSize (Format.rules format), RuleFamily.Engine.designatesCommander (Format.rules format), RuleFamily.Engine.maximumSideboard (Format.rules format))) <$> shipped dataRoot name

-- | A violation as a line a person can read.
explain :: Violation.Violation -> Text.Text
explain violation =
  let spelled = Text.unpack . CardName.unwrap
      pileName pile = case pile of
        Nothing -> "the deck"
        Just SideDeck.Attraction -> "the Attraction deck"
        Just SideDeck.Contraption -> "the Contraption deck"
        Just SideDeck.Planar -> "the planar deck"
        Just SideDeck.Scheme -> "the scheme deck"
   in Text.pack $ case violation of
        Violation.TooFewCards pile size least -> show size <> " cards in " <> pileName pile <> ", fewer than " <> show least
        Violation.TooManyCards size most -> show size <> " cards in the deck, more than " <> show most
        Violation.TooManyCopies pile written count limit -> show count <> " copies of " <> spelled written <> foldMap (\kind -> " in " <> pileName (Just kind)) pile <> ", more than " <> show limit
        Violation.SideboardTooLarge size most -> show size <> " cards in the sideboard, more than " <> show most
        Violation.BannedCard written -> spelled written <> " is banned"
        Violation.NotLegalCard written -> spelled written <> " is not legal"
        Violation.NoLegalityData written -> spelled written <> " has no legality data"
        Violation.AnteCard written -> spelled written <> " is an ante card in a game not for ante"
        Violation.ConspiracyCard written -> spelled written <> " is a conspiracy card in constructed play"
        Violation.ConspiracyInDeck written -> spelled written <> " is a conspiracy card, which no deck may hold"
        Violation.MiscircledCard written circled instructed -> spelled written <> " circles " <> show circled <> " colours, not " <> show instructed
        Violation.MischosenCard written chosen
          | Set.null chosen -> spelled written <> " has nothing chosen for it, and needs its options"
          | otherwise -> spelled written <> " does not let its player choose just " <> Text.unpack (Text.intercalate (Text.pack ", ") (Set.toList chosen))
        Violation.MisnamedCard written given -> spelled written <> maybe " needs a name of its own" (\name -> " can't be named " <> spelled name <> ", which is a card's name") given
        Violation.NoCommander -> "no commander"
        Violation.IllegalCommander written -> spelled written <> " cannot be this deck's commander"
        Violation.OutsideColorIdentity written -> spelled written <> " is outside the commander's colour identity"
        Violation.TooFewStickerSheets size least -> show size <> " sticker sheets, fewer than " <> show least
        Violation.DuplicateStickerSheet name count -> show count <> " copies of the sticker sheet " <> Text.unpack name <> ", more than 1"
        Violation.TooManyPhenomena count most -> show count <> " phenomena in the planar deck, more than " <> show most
        Violation.MisplacedCard pile written -> spelled written <> " does not belong in " <> pileName (Just pile)
        Violation.NotInCardPool written -> spelled written <> " is not in the card pool"
        Violation.NotVanguardCard written -> spelled written <> " is not a vanguard card"
        Violation.MissingVanguard missing players -> show missing <> " of " <> show players <> " players without a vanguard card"
        Violation.PregameExileCount written count -> show count <> " cards exiled with cards named " <> spelled written <> ", which the deck's do not allow"
        Violation.PregameExileMismatch exiled written -> spelled exiled <> " is not a card that cards named " <> spelled written <> " exile"
        Violation.ProhibitedCard written conspiring -> spelled written <> " cannot be in a deck beside " <> spelled conspiring

-- | The check of the format a name means that the data directory ships,
-- against its table: "constructed" and "limited" for the rules alone,
-- "vintage" and the like with a pool.
named :: DataRoot.DataRoot -> Text.Text -> IO (Either Text.Text Checker)
named dataRoot name = do
  found <- shipped dataRoot name
  case found of
    Left problem -> pure (Left problem)
    Right format -> do
      table <- loadTable (tablePath dataRoot)
      -- A format with no pool asks the table only whether a name given in deck
      -- building is a card's (isCardName), so it is left unparsed till then.
      pure (if Maybe.isNothing (Format.pool format) then Right (checkerOf (Either.fromRight LegalityTable.empty table) format) else fmap (\x -> checkerOf x format) table)

-- | 'named' against a legality table already loaded.
namedIn :: DataRoot.DataRoot -> LegalityTable.LegalityTable -> Text.Text -> IO (Either Text.Text Checker)
namedIn dataRoot table name = fmap (fmap (checkerOf table)) (shipped dataRoot name)

-- | A format's check against a table ('check').
checkerOf :: LegalityTable.LegalityTable -> Format.Format -> Checker
checkerOf table format settings = check table settings format

-- | A format's check of a deck, for a game played with the settings given,
-- against the card pool given.
type Checker = GameSettings.GameSettings -> Maybe CardPool -> Deck.Deck -> [Violation.Violation]

-- | The format a name means that the data directory ships, or why there is
-- none.
shipped :: DataRoot.DataRoot -> Text.Text -> IO (Either Text.Text Format.Format)
shipped dataRoot name = do
  found <- loadFormat (formatsRoot dataRoot) name
  pure $ case found of
    Nothing -> Left (Text.pack "not a format: " <> name)
    Just (Left problem) -> Left (name <> Text.pack ": " <> problem)
    Just (Right format) -> Right format

-- | Where a data directory's legality table is.
tablePath :: DataRoot.DataRoot -> FilePath
tablePath dataRoot = DataRoot.unwrap dataRoot <> "/legalities.json"

-- | The legality table a file holds.
loadTable :: FilePath -> IO (Either Text.Text LegalityTable.LegalityTable)
loadTable path = fmap (decodeWith LegalityTable.Codec.codec) (ByteString.readFile path)

-- | Where the web client's bundle of the table is.
bundlePath :: DataRoot.DataRoot -> FilePath
bundlePath dataRoot = DataRoot.unwrap dataRoot <> "/legalities.bundle"

-- | 'loadTable' from a bundle of each card's legalities, each decoded when a
-- check first asks for it. It holds no date.
loadBundle :: FilePath -> IO LegalityTable.LegalityTable
loadBundle path = fmap (\bytes -> LegalityTable.empty {LegalityTable.cards = Bundle.orEmpty (Bundle.table LegalityTable.Codec.poolsCodec bytes)}) (ByteString.readFile path)

-- | The directory a data directory's formats are in, one file each.
formatsRoot :: DataRoot.DataRoot -> FilePath
formatsRoot dataRoot = DataRoot.unwrap dataRoot <> "/formats"

-- | The name of every format the data directory ships, in order; none while
-- the formats are absent, as they are in the browser until they load.
shippedFormats :: DataRoot.DataRoot -> IO [Text.Text]
shippedFormats dataRoot = do
  let root = formatsRoot dataRoot
  present <- Directory.doesDirectoryExist root
  files <- if present then Directory.listDirectory root else pure []
  pure
    ( List.sort
        ( do
            file <- files
            Just name <- [Text.stripSuffix (Text.pack ".json") (Text.pack file)]
            pure name
        )
    )

-- | Each built format's check against this table, by its name, without any that
-- does not load.
builtChecks :: DataRoot.DataRoot -> LegalityTable.LegalityTable -> IO [(Text.Text, Checker)]
builtChecks dataRoot table = do
  names <- builtFormats dataRoot
  found <- traverse (namedIn dataRoot table) names
  pure
    ( do
        (name, Right checker) <- zip names found
        pure (name, checker)
    )

-- | CR 100.2a / 100.2b: every shipped format a deck is built for ahead of
-- time, in order: 'shippedFormats' but a drafted one's, whose deck comes from
-- its draft (RuleFamily.Engine.drafted), and one that does not load.
builtFormats :: DataRoot.DataRoot -> IO [Text.Text]
builtFormats dataRoot = do
  names <- shippedFormats dataRoot
  found <- traverse (shipped dataRoot) names
  pure
    ( do
        (name, Right format) <- zip names found
        Monad.guard (not (RuleFamily.Engine.drafted (Format.rules format)))
        pure name
    )

-- | The format a name means, the file of that name under a formats root:
-- Nothing when there is none.
loadFormat :: FilePath -> Text.Text -> IO (Maybe (Either Text.Text Format.Format))
loadFormat root name
  | Text.null name || Text.any (\c -> not (Char.isAsciiLower c || Char.isDigit c)) name = pure Nothing
  | otherwise = do
      let path = root <> "/" <> Text.unpack name <> ".json"
      exists <- Directory.doesFileExist path
      if exists
        then fmap (Just . decodeWith Format.Codec.codec) (ByteString.readFile path)
        else pure Nothing

decodeWith :: Codec.Codec a -> ByteString.ByteString -> Either Text.Text a
decodeWith codec bytes = do
  contents <- Encoding.Extra.decodeUtf8 bytes
  Common.parse contents >>= Codec.decode codec

-- | A table as data/legalities.json holds it: Parun.Codec.LegalityTable's
-- wire, one card a line so a ban announcement's diff names the cards.
renderTable :: LegalityTable.LegalityTable -> Text.Text
renderTable table =
  let quoted = Common.render . Codec.encode Common.text
      card (key, pools) = Text.pack "    " <> quoted key <> Text.pack ": " <> Common.render (Codec.encode (Common.textMap id Right Legality.Codec.codec) pools)
   in Text.unlines
        [ Text.pack "{",
          Text.pack "  \"date\": " <> quoted (LegalityTable.date table) <> Text.pack ",",
          Text.pack "  \"cards\": {",
          Text.intercalate (Text.pack ",\n") (fmap card (Map.toAscList (LegalityTable.cards table))),
          Text.pack "  }",
          Text.pack "}"
        ]
