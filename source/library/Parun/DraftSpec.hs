{-# LANGUAGE Safe #-}

-- Covers Parun.Play.Draft, over the card pool where its bots pick.
module Parun.DraftSpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.IO.Class as MonadIO
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified GHC.Stack as Stack
import qualified Parun.Boosters as Boosters
import qualified Parun.Extra.Int as Int
import qualified Parun.Extra.Natural as Natural
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Legality as Legality
import qualified Parun.Play.CardColors as CardColors
import qualified Parun.Play.Draft as Draft
import qualified Parun.Play.DraftSpec as DraftSpec
import qualified Parun.Play.Limited as Limited
import qualified Parun.Play.Sealed as Sealed
import qualified Parun.Play.Tournament as Tournament
import qualified Parun.Registry as Registry
import qualified Parun.SealedSpec as SealedSpec
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.Difficulty as Difficulty
import qualified Parun.Types.DraftNote as DraftNote
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.Key as Key
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Persona as Persona
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Web.Builder as Builder
import qualified Parun.Web.Drafting as Drafting
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Packs as Packs
import qualified Parun.Web.Tournament as Web.Tournament

-- | How many of a deck's spells its best two colours do not cast.
splash :: Deck.Deck -> Int
splash deck =
  let cards = Foldable.concatMap (\(printing, n) -> replicate (Natural.toIntSaturating n) (Printing.card printing)) (Map.toList (Deck.cards deck))
      spells = filter (not . Foldable.null . CardColors.castableFaces CardColors.every) cards
      off pair = Foldable.length (filter (Foldable.null . CardColors.castableFaces pair) spells)
   in Foldable.minimum (fmap off Limited.pairs)

spec :: (Stack.HasCallStack, MonadIO.MonadIO n) => Spec.Spec IO n -> DataRoot.DataRoot -> Registry.Registry IO -> n ()
spec s dataRoot registry = Spec.describe s "Draft" $ do
  let sound = (either (S.brokenCorpus s) pure Monad.=<<)
      loaded path = Boosters.load path >>= either (Spec.assertFailure s . Text.unpack) pure
      -- A draft of a set at a fixed seed, and its cards.
      drafted booster = do
        coloured <- sound (Sealed.colouring registry booster)
        let packs = fmap (Sealed.opened Draft.count coloured booster (Key.UnsafeKey (Seq.replicate 8 15456))) [0 .. 7]
        cards <- sound (Draft.known registry (Foldable.concat (Foldable.concat packs)))
        pure (cards, packs, DraftSpec.played cards (Draft.new packs))
      -- These commons, as rated so, by number.
      table cards = fmap Map.fromList . Traversable.for (zip [1 :: Int ..] cards) $ \(n, (rating, name)) -> do
        card <- S.cardOf s registry name
        let identity = DraftSpec.marked (show n)
        pure (identity, (rating, (Printing.ofCard card) {Printing.identity = Just identity}))

  Spec.it s "CR 905.1c a bot picks by its pack and its own picks alone" $ do
    path <- Boosters.listRoot (Boosters.rootIn dataRoot) >>= maybe (Spec.assertFailure s "no such set") pure . Map.lookup (Text.pack "FDN")
    (cards, _, states) <- loaded path >>= drafted
    let mid = Maybe.listToMaybe (drop 20 states)
        bot = 3 :: Int
        others change draft = draft {Draft.seats = zipWith (\i seat -> if i == bot then seat {Draft.unopened = []} else change seat) [0 ..] (Draft.seats draft)}
        -- Every other seat's cards turned about, the first of each pack still
        -- there to pick.
        changed = others (\seat -> seat {Draft.pack = take 1 (Draft.pack seat) <> reverse (Draft.picks seat), Draft.picks = drop 1 (Draft.pack seat), Draft.unopened = []})
        pickOf draft = do
          mine <- Maybe.listToMaybe (Draft.seats draft) >>= Maybe.listToMaybe . Draft.pack
          seat <- Maybe.listToMaybe (drop bot (Draft.seats (Draft.picking cards mine draft)))
          Maybe.listToMaybe (reverse (Draft.picks seat))
    Spec.assertBool s (fmap changed mid /= mid) "another draft"
    Spec.assertBool s (Maybe.isJust (mid >>= pickOf)) "picks"
    Spec.assertEqWith s "the same pick" (mid >>= pickOf . changed) (mid >>= pickOf)

  Spec.it s "deep in two colours takes their card over a slightly better one, but not at pick 2" $ do
    cards <- table [(3, "Grizzly Bears"), (3, "Savannah Lions"), (2, "Llanowar Elves"), (4, "Shock"), (3, "Ornithopter"), (7, "Unsummon")]
    let front = fmap (DraftSpec.marked . show) [3, 4 :: Int]
        held n = take n (cycle (fmap (DraftSpec.marked . show) [1, 2 :: Int]))
        after n = Draft.choice cards front (held n)
    Spec.assertEqWith s "its colours" (Draft.colors cards (held 9)) (Set.fromList [Color.White, Color.Green])
    Spec.assertEqWith s "pick 2" (after 1) (Just (DraftSpec.marked "4"))
    Spec.assertEqWith s "pick 4" (after 3) (Just (DraftSpec.marked "4"))
    Spec.assertEqWith s "pick 10" (after 9) (Just (DraftSpec.marked "3"))
    Spec.assertEqWith s "far better" (Draft.choice cards (DraftSpec.marked "6" : front) (held 9)) (Just (DraftSpec.marked "6"))
    let share card = fmap (\c -> Draft.worth 15 (Draft.colors cards (held 14)) c - toRational (fst c)) (Map.lookup (DraftSpec.marked card) cards)
    Spec.assertEqWith s "on colour, off colour and colourless" (fmap share ["3", "4", "5"]) [Just 4, Just 0, Just 2]
    Spec.assertEqWith s "the bonus" (fmap Draft.bonus [1, 4, 5, 10, 15, 45]) [0, 0, 1, 2.5, 4, 4]

  Spec.it s "breaks ties by rating, then name, then number, and picks an unknown card last" $ do
    cards <- table [(0, "Shock"), (0, "Unsummon"), (0, "Giant Growth"), (0, "Giant Growth")]
    let order front = Draft.choice cards (fmap DraftSpec.marked front) []
    Spec.assertEq s (fmap order [["1", "2", "3"], ["2", "1"], ["4", "3"], ["9", "2"], ["9"], []]) [Just (DraftSpec.marked "3"), Just (DraftSpec.marked "1"), Just (DraftSpec.marked "3"), Just (DraftSpec.marked "2"), Just (DraftSpec.marked "9"), Nothing]

  -- A case for each round played, the whole event being too slow for one.
  Foldable.for_ [1 .. Int.toNaturalSaturating Tournament.length'] $ \only -> Spec.it s ("plays round " <> show only <> " of a whole draft event at a fixed seed, from first pick to final standings") $ do
    path <- Boosters.listRoot (Boosters.rootIn dataRoot) >>= maybe (Spec.assertFailure s "no such set") pure . Map.lookup (Text.pack "FDN")
    booster <- loaded path
    (cards, packs, _) <- drafted booster
    let entrant (i, opened) = Tournament.MkEntrant (Text.pack ("Bot " <> show i) <$ Monad.guard (i > (0 :: Int))) (Text.pack "Foundations draft") Text.empty opened Map.empty
        start = Tournament.new (SealedSpec.keyed 3) (Tournament.MkDraft (Text.pack "FDN")) (Difficulty.MkEasy, Persona.MkAggro) (fmap entrant (zip [0 ..] packs))
        builds = sound . Sealed.built registry Map.empty
        -- A pick by two taps on the screen, the page left and opened again
        -- after it.
        step event _ = do
          now <- maybe (Spec.assertFailure s "no draft") (pure . Drafting.new (Text.pack "Foundations draft") [] Map.empty cards) (Tournament.draft event)
          let (front, held) = Drafting.yours (Drafting.draft now)
          card <- maybe (Spec.assertFailure s "no pick") pure (Draft.choice cards front held)
          let tap = Drafting.update (Drafting.MkTap (Maybe.fromMaybe 0 (List.elemIndex card front)))
              after = Tournament.drafted (Drafting.draft (tap (tap now))) event
          kept <- either (Spec.assertFailure s . Text.unpack) pure (Web.Tournament.decode (Web.Tournament.encode after))
          Spec.assertEqWith s "kept" kept after
          pure (kept, card)
        -- The event after so many picks, and what they were.
        picking (event, taken) n = fmap (fmap (\card -> taken <> [card])) (step event n)
    (over, mine) <- Foldable.foldlM picking (start, []) [1 .. Foldable.length (Foldable.concat (Foldable.concat (take 1 packs)))]
    Spec.assertEqWith s "on to building" (Maybe.isJust (Tournament.draft over), Tournament.building over) (False, True)
    Spec.assertEqWith s "your pool is your picks" (Tournament.packs <$> Tournament.entrantAt over 0) (Just [mine])
    (held, _) <- sound (Limited.pool registry mine)
    let pools = fmap Tournament.packs (Tournament.entrants over)
        builder = Builder.forEvent (Text.pack "Foundations draft") Map.empty (Sealed.unbegun registry Map.empty held) (Builder.new [])
        named = Map.mapKeysWith (+) (Packs.nameOf . Printing.card) held
    Spec.assertEqWith s "the builder's pool" (Builder.held builder) named
    Spec.assertEqWith s "every card in one pool" (List.sort (Foldable.concat (Foldable.concat pools))) (List.sort (Foldable.concat (Foldable.concat packs)))
    list <- builds [mine]
    final <- SealedSpec.playing s registry only (foldMap Tournament.packs . Tournament.entrantAt over) builds (Tournament.entered (Tournament.rebuilt list over))
    Spec.assertEqWith s "over" (Tournament.finished final, Foldable.length (Tournament.rounds final)) (True, 3)
    Spec.assertEqWith s "each pool as picked" (fmap Tournament.packs (Tournament.entrants final)) pools
    Spec.assertEqWith s "standings" (fmap (\x -> (Tournament.place x, Tournament.won x + Tournament.lost x)) (Tournament.standings final)) (fmap (\n -> (n, 3)) [1 .. 8])

  Spec.it s "shows the pack as cards, and the picks by colour over their curve" $ do
    cards <- table [(3, "Grizzly Bears"), (3, "Savannah Lions"), (2, "Llanowar Elves"), (4, "Shock"), (3, "Ornithopter"), (0, "Forest")]
    let seat = (Draft.seated []) {Draft.pack = fmap DraftSpec.marked ["4"], Draft.picks = fmap DraftSpec.marked ["1", "2", "3", "1", "5", "6"]}
        page = Html.toText (Drafting.view (Drafting.new (Text.pack "Test draft") [] Map.empty cards (Draft.new []) {Draft.seats = [seat]}))
        shows' t = Text.isInfixOf (Text.pack t) page
        at t = Text.length (fst (Text.breakOn (Text.pack t) page))
        headings = ["White \xb7 1", "Green \xb7 3", "Colorless \xb7 1", "Lands \xb7 1"]
    Spec.assertBool s (Foldable.all shows' ["Shock", "Instant", "Shock deals 2 damage to any target.", "Your picks \xb7 6", "2 at mana value 2"]) "the card, and the curve"
    Spec.assertEqWith s "the groups in order" (List.sort (fmap at headings), Foldable.all shows' headings) (fmap at headings, True)
    Spec.assertBool s (not (shows' "Red \xb7")) "none for the pack's own card"
    Spec.assertBool s (at "Llanowar Elves" < at "Grizzly Bears") "by mana value"

  -- One round among three seats, a pack of these cards in front of each, the
  -- player's first; a bot likes a card the better the sooner its pack lists it.
  -- What each name is, the cards, and the draft.
  let dealt packs = do
        cards <- table (foldMap (zip [20, 19 ..]) packs)
        let named = Map.fromList (zip (Foldable.concat packs) (fmap (DraftSpec.marked . show) [1 :: Int ..]))
            card name = Map.findWithDefault (DraftSpec.marked name) name named
        pure (card, cards, Draft.new (fmap (pure . fmap card) packs))
      -- The draft after these answers, each of which must be offered.
      answering cards = Foldable.foldlM $ \draft option -> do
        asking <- maybe (Spec.assertFailure s ("over before " <> show option)) pure (Draft.asked cards draft)
        place <- maybe (Spec.assertFailure s (show option <> " is not among " <> show (Draft.question asking, Draft.options asking))) pure (List.elemIndex option (Draft.options asking))
        CommonSpec.assertValuesCodec s Draft.codec [draft]
        pure (Draft.answered cards place draft)
      asks cards = fmap Draft.question . Draft.asked cards
      offers cards = foldMap Draft.options . Draft.asked cards
      seatOf i draft = Maybe.fromMaybe (Draft.seated []) (Maybe.listToMaybe (drop i (Draft.seats draft)))
      notedBy i name = Map.findWithDefault Seq.empty (CardName.MkCardName (Text.pack name)) . Draft.notes . seatOf i
      bears = ["Grizzly Bears", "Runeclaw Bear", "Hill Giant", "Gray Ogre"]
      birds = ["Storm Crow", "Shock", "Unsummon", "Scryb Sprites"]
      pick = Draft.MkCard

  Spec.it s "Cogwork Librarian drafts an additional card and goes into the pack for it" $ do
    (card, cards, start) <- dealt [["Cogwork Librarian", "Ornithopter", "Memnite", "Forest"], bears, birds]
    one <- answering cards start [pick (card "Cogwork Librarian")]
    Spec.assertEqWith s "face up" (fmap fst (Draft.faceUp (seatOf 0 one))) [card "Cogwork Librarian"]
    two <- answering cards one [pick (card "Shock")]
    Spec.assertEqWith s "asked" (asks cards two, offers cards two) (Just Draft.MkAnother, [Draft.MkUse (card "Cogwork Librarian"), Draft.MkGoOn])
    three <- answering cards two [Draft.MkUse (card "Cogwork Librarian"), pick (card "Unsummon")]
    Spec.assertEqWith s "both drafted" (Draft.picks (seatOf 0 three)) [card "Shock", card "Unsummon"]
    Spec.assertEqWith s "passed on with it" (Set.fromList (Draft.pack (seatOf 1 three))) (Set.fromList [card "Scryb Sprites", card "Cogwork Librarian"])
    declined <- answering cards two [Draft.MkGoOn]
    Spec.assertEqWith s "declined" (Draft.picks (seatOf 0 declined)) [card "Cogwork Librarian", card "Shock"]

  Spec.it s "Leovold's Operative drafts an additional card, turns face down and passes the next pack" $ do
    (card, cards, start) <- dealt [["Leovold's Operative", "Ornithopter", "Memnite", "Forest"], bears, birds]
    used <- answering cards start [pick (card "Leovold's Operative"), pick (card "Shock"), Draft.MkUse (card "Leovold's Operative"), pick (card "Unsummon")]
    Spec.assertEqWith s "face down" (Draft.faceUp (seatOf 0 used)) []
    Spec.assertEqWith s "the next pack only looked at" (asks cards used, offers cards used) (Just Draft.MkPassing, [Draft.MkGoOn])
    after <- answering cards used [Draft.MkGoOn]
    Spec.assertEqWith s "nothing drafted from it" (Draft.picks (seatOf 0 after)) (fmap card ["Leovold's Operative", "Shock", "Unsummon"])
    Spec.assertEqWith s "then drafting again" (asks cards after) (Just Draft.MkPick)

  Spec.it s "Agent of Acquisitions drafts a whole pack, and nothing else that round" $ do
    (card, cards, start) <- dealt [["Agent of Acquisitions", "Ornithopter", "Memnite", "Forest"], bears, birds]
    whole <- answering cards start [pick (card "Agent of Acquisitions"), Draft.MkUse (card "Agent of Acquisitions"), pick (card "Unsummon"), pick (card "Shock"), pick (card "Scryb Sprites")]
    Spec.assertEqWith s "in the order chosen" (Draft.picks (seatOf 0 whole)) (fmap card ["Agent of Acquisitions", "Unsummon", "Shock", "Scryb Sprites"])
    Spec.assertEqWith s "the rest passed" (asks cards whole) (Just Draft.MkPassing)
    over <- answering cards whole [Draft.MkGoOn, Draft.MkGoOn]
    Spec.assertEqWith s "to the end" (Draft.over over, Foldable.length (Draft.picks (seatOf 0 over))) (True, 4)

  Spec.it s "Archdemon of Paliano drafts three cards at random, unseen, then turns face down" $ do
    (card, cards, start) <- dealt [["Archdemon of Paliano", "Ornithopter", "Memnite", "Forest", "Swamp"], bears <> ["Trained Armodon"], birds <> ["Raging Goblin"]]
    one <- answering cards start [pick (card "Archdemon of Paliano")]
    Spec.assertEqWith s "only at random" (offers cards one) [Draft.MkRandom]
    three <- answering cards one [Draft.MkRandom, Draft.MkRandom, Draft.MkRandom]
    Spec.assertEqWith s "three drafted" (Foldable.length (Draft.picks (seatOf 0 three))) 4
    Spec.assertEqWith s "face down" (Draft.faceUp (seatOf 0 three)) []
    Spec.assertBool s (Foldable.notElem Draft.MkRandom (offers cards three)) "as normal"

  Spec.it s "Canal Dredger's drafter is passed the last card of every pack" $ do
    (card, cards, start) <- dealt [["Canal Dredger", "Ornithopter", "Memnite"], take 3 bears, take 3 birds]
    let first draft = maybe draft (\_ -> Draft.answered cards 0 draft) (Draft.asked cards draft)
        done = Maybe.fromMaybe start (Foldable.find Draft.over (take 20 (iterate first start)))
    Spec.assertBool s (Foldable.elem (card "Canal Dredger") (Draft.picks (seatOf 0 done))) "drafted"
    Spec.assertEqWith s "the last cards" (fmap (Foldable.length . Draft.picks) (Draft.seats done)) [5, 2, 2]

  Spec.it s "Cogwork Spy shows the next card drafted from its pack" $ do
    (card, cards, start) <- dealt [["Cogwork Spy", "Ornithopter", "Memnite", "Forest"], bears, birds]
    seen <- answering cards start [pick (card "Cogwork Spy"), pick (card "Shock")]
    Spec.assertEqWith s "seen" (asks cards seen) (Just (Draft.MkSeen (card "Cogwork Spy") (Just 1) [card "Ornithopter"]))

  Spec.it s "CR 905.2b Spire Phantasm notes a right guess, and no wrong one" $ do
    (card, cards, start) <- dealt [["Spire Phantasm", "Ornithopter", "Memnite", "Forest"], bears, birds]
    asked <- answering cards start [pick (card "Spire Phantasm"), pick (card "Shock")]
    Spec.assertEqWith s "asked" (asks cards asked, offers cards asked) (Just (Draft.MkGuess 1), fmap (pick . card) ["Ornithopter", "Memnite", "Forest"])
    right <- answering cards asked [pick (card "Ornithopter")]
    wrong <- answering cards asked [pick (card "Memnite")]
    Spec.assertEqWith s "right" (notedBy 0 "Spire Phantasm" right) (Seq.singleton (DraftNote.Number 1))
    Spec.assertEqWith s "wrong" (notedBy 0 "Spire Phantasm" wrong) Seq.empty

  Spec.it s "CR 905.2b Regicide's three colors come from the right, the drafter and the left, each another" $ do
    (card, cards, start) <- dealt [["Regicide", "Ornithopter", "Memnite", "Forest"], ["Paliano, the High City", "Hill Giant"], birds]
    chosen <- answering cards start [pick (card "Regicide")]
    Spec.assertEqWith s "the player is asked of the four left" (asks cards chosen, Foldable.length (offers cards chosen)) (Just (Draft.MkColorFor (card "Regicide") 0), 4)
    after <- answering cards chosen (take 1 (offers cards chosen))
    Spec.assertEqWith s "three noted" (fmap (Set.size . Set.fromList . Foldable.toList . notedBy 0 "Regicide" . Draft.during) (Draft.asked cards after)) (Just 3)
    Spec.assertEqWith s "asked for a neighbour's, right of them" (asks cards after) (Just (Draft.MkColorFor (card "Paliano, the High City") 1))

  Spec.it s "CR 905.2b notes the count, the passer and the next card" $ do
    (card, cards, start) <- dealt [["Aether Searcher", "Ornithopter", "Memnite"], ["Hill Giant", "Gray Ogre", "Lurking Automaton"], ["Shock", "Cogwork Tracker", "Unsummon"]]
    done <- answering cards start [pick (card "Aether Searcher"), pick (card "Cogwork Tracker"), pick (card "Lurking Automaton")]
    Spec.assertEqWith s "the next card" (notedBy 0 "Aether Searcher" done) (Seq.singleton (DraftNote.Name (CardName.MkCardName (Text.pack "Cogwork Tracker"))))
    Spec.assertEqWith s "who passed it" (notedBy 0 "Cogwork Tracker" done) (Seq.singleton (DraftNote.Player (PlayerId.MkPlayerId 2)))
    Spec.assertEqWith s "how many" (notedBy 0 "Lurking Automaton" done) (Seq.singleton (DraftNote.Number 3))

  Spec.it s "CR 905.2c a card drafted face up notes a later one and turns face down" $ do
    (card, cards, start) <- dealt [["Smuggler Captain", "Noble Banneret", "Paliano Vanguard", "Forest"], ["Hill Giant", "Gray Ogre", "Runeclaw Bear", "Storm Crow"], ["Shock", "Scryb Sprites", "Unsummon", "Memnite"]]
    captain <- answering cards start [pick (card "Smuggler Captain"), pick (card "Unsummon")]
    Spec.assertEqWith s "asked" (asks cards captain) (Just (Draft.MkNote (card "Unsummon")))
    noted <- answering cards captain [Draft.MkUse (card "Smuggler Captain")]
    Spec.assertEqWith s "the name" (notedBy 0 "Smuggler Captain" noted, Draft.faceUp (seatOf 0 noted)) (Seq.singleton (DraftNote.Name (CardName.MkCardName (Text.pack "Unsummon"))), [])
    (card2, cards2, start2) <- dealt [["Paliano Vanguard", "Forest"], ["Hill Giant", "Gray Ogre"], ["Shock", "Scryb Sprites"]]
    vanguard <- answering cards2 start2 [pick (card2 "Paliano Vanguard"), pick (card2 "Scryb Sprites"), Draft.MkUse (card2 "Paliano Vanguard")]
    Spec.assertEqWith s "the creature types" (notedBy 0 "Paliano Vanguard" vanguard) (Seq.singleton (DraftNote.CreatureType (Subtype.Listed ListedSubtype.Faerie)))

  Spec.it s "removes a card with Animus of Predation, face up, or Cogwork Grinder, face down" $ do
    let removedBy remover = do
          (card, cards, start) <- dealt [[remover, "Ornithopter"], ["Hill Giant", "Gray Ogre"], ["Shock", "Storm Crow"]]
          gone <- answering cards start [pick (card remover), pick (card "Storm Crow"), Draft.MkUse (card remover)]
          Spec.assertEqWith s "in no pool" (Draft.picks (seatOf 0 gone), Draft.removed (seatOf 0 gone)) ([card remover], [card "Storm Crow"])
          pure (notedBy 0 remover gone)
    shown <- removedBy "Animus of Predation"
    Spec.assertEqWith s "the card and its keywords" shown (Seq.singleton (DraftNote.Removed (CardName.MkCardName (Text.pack "Storm Crow")) (Set.singleton Keyword.Flying)))
    hidden <- removedBy "Cogwork Grinder"
    Spec.assertEqWith s "one more" hidden (Seq.singleton (DraftNote.Number 1))

  Spec.it s "the screen asks what an ability does, hides a pack not to be seen, and says what is face up and noted" $ do
    (card, cards, start) <- dealt [["Cogwork Librarian", "Ornithopter", "Memnite"], ["Archdemon of Paliano", "Lurking Automaton", "Hill Giant"], ["Shock", "Unsummon", "Storm Crow"]]
    let screen = Drafting.new (Text.pack "Test draft") (fmap Text.pack ["", "Ann", "Bea"]) Map.empty cards
        page = Html.toText . Drafting.view . screen
        shows' draft = Foldable.all (\t -> Text.isInfixOf (Text.pack t) (page draft))
        tapped label draft = do
          let drawn = Drafting.view (screen draft)
          event <- maybe (Spec.assertFailure s ("no button: " <> label)) pure (Html.labelled (Text.pack "button") (Text.pack label) drawn >>= \path -> Html.handler (Text.pack "click") path drawn)
          pure (Drafting.draft (Drafting.update event (screen draft)))
    asked <- answering cards start [pick (card "Cogwork Librarian"), pick (card "Unsummon")]
    Spec.assertBool s (shows' asked ["Draft an additional card from this pack?", "Use Cogwork Librarian", "Storm Crow", "Face up: Archdemon of Paliano", "Ann"]) "asks"
    used <- tapped "Use Cogwork Librarian" asked
    Spec.assertEqWith s "used" (asks cards used) (Just Draft.MkPick)
    declined <- tapped "No" asked
    Spec.assertEqWith s "declined" (Draft.picks (seatOf 0 declined)) [card "Cogwork Librarian", card "Unsummon"]
    (card2, cards2, start2) <- dealt [["Cogwork Librarian", "Ornithopter", "Memnite", "Forest"], bears, ["Shock", "Archdemon of Paliano", "Unsummon", "Swamp"]]
    unseen <- answering cards2 start2 [pick (card2 "Cogwork Librarian"), pick (card2 "Archdemon of Paliano"), Draft.MkGoOn]
    more <- answering cards2 unseen [Draft.MkRandom]
    let shown draft = Html.toText (Drafting.view (Drafting.new (Text.pack "Test draft") [] Map.empty cards2 draft))
        passed = fmap (Text.unpack . CardName.unwrap . Draft.nameOf cards2) (foldMap (Draft.pack . seatOf 0 . Draft.during) (Draft.asked cards2 more))
    Spec.assertBool s (Text.isInfixOf (Text.pack "Draft a card at random") (shown unseen)) "at random"
    Spec.assertEqWith s "an additional card offered of one" (asks cards2 more, Foldable.length passed) (Just Draft.MkAnother, 1)
    Spec.assertBool s (not (Foldable.any (\t -> Text.isInfixOf (Text.pack t) (shown more)) passed)) "the pack unseen"

  Spec.it s "Lore Seeker adds a pack, drafted next and passed on behind the one it came from" $ do
    (card, cards, start) <- dealt [["Lore Seeker", "Ornithopter", "Memnite"], take 3 bears, take 3 birds]
    let extra = fmap (DraftSpec.marked . show) [91, 92, 93 :: Int]
    added <- answering cards start {Draft.spare = [extra]} [pick (card "Lore Seeker"), Draft.MkUse (card "Lore Seeker")]
    Spec.assertEqWith s "the added pack" (offers cards added) (fmap pick extra)
    next <- answering cards added [pick (DraftSpec.marked "91")]
    Spec.assertEqWith s "then the one passed meanwhile" (List.sort (Maybe.mapMaybe Draft.cardOf (offers cards next))) (List.sort (fmap card ["Shock", "Unsummon"]))
    refused <- answering cards start {Draft.spare = [extra]} [pick (card "Lore Seeker"), Draft.MkGoOn]
    Spec.assertEqWith s "or not" (Draft.spare refused) [extra]

  Spec.it s "Whispergear Sneak looks at a pack, and Illusionary Informant at a player's next card" $ do
    (card, cards, start) <- dealt [["Whispergear Sneak", "Illusionary Informant", "Memnite"], take 3 bears, take 3 birds]
    let later = fmap (DraftSpec.marked . show) [81, 82 :: Int]
        waiting = start {Draft.seats = fmap (\seat -> seat {Draft.unopened = [later]}) (Draft.seats start)}
    looking <- answering cards waiting [pick (card "Whispergear Sneak"), Draft.MkLookAt (card "Whispergear Sneak") 2 (Left 0)]
    Spec.assertEqWith s "the pack" (asks cards looking) (Just (Draft.MkSeen (card "Whispergear Sneak") (Just 2) later))
    back <- answering cards looking [Draft.MkGoOn]
    Spec.assertEqWith s "then drafting, once" (asks cards back, Foldable.length (offers cards back)) (Just Draft.MkPick, 2)
    (card2, cards2, start2) <- dealt [["Illusionary Informant", "Memnite", "Forest"], take 3 bears, take 3 birds]
    told <- answering cards2 start2 [pick (card2 "Illusionary Informant"), Draft.MkSeatOf (Just (card2 "Illusionary Informant")) 2, pick (card2 "Shock")]
    Spec.assertEqWith s "the player's next" (asks cards2 told) (Just (Draft.MkSeen (card2 "Illusionary Informant") (Just 2) [card2 "Runeclaw Bear"]))

  Spec.it s "Deal Broker exchanges a card as the draft ends, with everything noted for it" $ do
    (card, cards, start) <- dealt [["Deal Broker", "Memnite", "Forest"], ["Hill Giant", "Gray Ogre", "Runeclaw Bear"], ["Shock", "Lurking Automaton", "Unsummon"]]
    ended <- answering cards start [pick (card "Deal Broker"), pick (card "Lurking Automaton"), pick (card "Runeclaw Bear")]
    Spec.assertEqWith s "asked" (asks cards ended, Draft.over ended) (Just Draft.MkReveal, False)
    offered <- answering cards ended [pick (card "Lurking Automaton")]
    let accepting = filter (/= Draft.MkGoOn) (offers cards offered)
    Spec.assertEqWith s "asked which" (asks cards offered) (Just (Draft.MkAccept (card "Lurking Automaton")))
    swapped <- answering cards offered (take 1 accepting)
    kept <- answering cards ended [Draft.MkGoOn]
    Spec.assertEqWith s "over" (Draft.over swapped, Draft.over kept) (True, True)
    case accepting of
      Draft.MkOffered j other : _ -> do
        Spec.assertEqWith s "the player's" (Draft.picks (seatOf 0 swapped)) [card "Deal Broker", card "Runeclaw Bear", other]
        Spec.assertEqWith s "the other's" (Foldable.elem (card "Lurking Automaton") (Draft.picks (seatOf j swapped)), notedBy j "Lurking Automaton" swapped) (True, Seq.singleton (DraftNote.Number 2))
      _ -> Spec.assertFailure s "nobody offered"

  Spec.it s "a draft of every set leaves each card in one pool, each pool a legal deck, few of them splashing" $ do
    paths <- Boosters.listRoot (Boosters.rootIn dataRoot)
    plenty <- sound (Limited.basics registry)
    check <- Legality.named dataRoot (Text.pack "limited") >>= either (Spec.assertFailure s . Text.unpack) pure
    splashes <- Traversable.for (Map.toList paths) $ \(code, path) -> do
      booster <- loaded path
      (_, packs, states) <- drafted booster
      let about = (Text.unpack code <>)
          pools = Foldable.foldl' (\_ draft -> fmap Draft.picks (Draft.seats draft)) [] states
          opened = Foldable.concat (Foldable.concat packs)
      Spec.assertEqWith s (about "'s pack sizes") (Set.size (Set.fromList (fmap Foldable.length (Foldable.concat packs)))) 1
      Spec.assertEqWith s (about "'s cards") (List.sort (Foldable.concat pools)) (List.sort opened)
      -- A card that acts during the draft may draft for one seat what it
      -- does not for another (CR 905.2).
      Monad.unless (Foldable.elem code (fmap Text.pack ["CNS", "CN2"])) $
        Spec.assertEqWith s (about "'s pool sizes") (fmap Foldable.length pools) (replicate 8 (div (Foldable.length opened) 8))
      Traversable.for pools $ \mine -> do
        (held, _) <- sound (Limited.pool registry mine)
        let deck = Limited.build (Limited.rarityIn registry) plenty held
        Spec.assertEqWith s (about "'s violations") (check GameSettings.plain (Just (Legality.poolOf (Deck.fromCards held))) deck) []
        pure (splash deck)
    let all' = Foldable.concat splashes
    Spec.assertBool s (Foldable.length (filter (<= 3) all') * 10 >= Foldable.length all' * 9) "nine in ten splash 3 cards or fewer"
