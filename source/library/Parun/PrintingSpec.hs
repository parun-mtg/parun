{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Types.Printing's identity end to end: a deck list's printing
-- through Parun.DeckList, Parun.Engine.Interchangeable,
-- Parun.Engine.PlayerView, Parun.Legality, Parun.Play.Search and the web
-- client's sheet, and data/printed-texts.json, which Parun.PrintedTexts reads.
module Parun.PrintingSpec where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayerView as Codec.PlayerView
import qualified Parun.DeckList as DeckList
import qualified Parun.Engine.Activatable as Activatable
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.PlayerView as PlayerView
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack.Engine
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Legality as Legality
import qualified Parun.Play.Search.Sample as Sample
import qualified Parun.Play.Wording as Wording
import qualified Parun.PrintedTexts as PrintedTexts
import qualified Parun.Registry as Registry
import qualified Parun.Scenario as Scenario
import qualified Parun.Scenario.Load as Load
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.DifferingValue as DifferingValue
import qualified Parun.Types.Face as Face
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.KnownPrintings as KnownPrintings
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.MeldKind as MeldKind
import qualified Parun.Types.MeldSource as MeldSource
import qualified Parun.Types.MergeComponent as MergeComponent
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectView as ObjectView
import qualified Parun.Types.PaymentSubject as PaymentSubject
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView.Type
import qualified Parun.Types.PrintedCard as PrintedCard
import qualified Parun.Types.PrintedFact as PrintedFact
import qualified Parun.Types.PrintedTexts as PrintedTexts.Type
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingEntry as PrintingEntry
import qualified Parun.Types.PrintingIdentity as PrintingIdentity
import qualified Parun.Types.PrintingTable as PrintingTable
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Rarity as Rarity
import qualified Parun.Types.SeatView as SeatView
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.ShownComponent as ShownComponent
import qualified Parun.Types.Source as Source
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Types.Violation as Violation
import qualified Parun.Types.Zone as Zone
import qualified Parun.Web.Board as Board
import qualified Parun.Web.Card as Web.Card
import qualified Parun.Web.Catalog as Catalog
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Printed as Printed
import qualified Parun.Web.Question as Web.Question
import qualified Parun.Web.Side as Side

at :: String -> String -> PrintingIdentity.PrintingIdentity
at set number = PrintingIdentity.MkPrintingIdentity (Text.pack set) (Text.pack number)

-- A physical card as a view names it.
physical :: String -> PrintingIdentity.PrintingIdentity -> PrintedCard.PrintedCard
physical = PrintedCard.MkPrintedCard . CardName.MkCardName . Text.pack

spec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> DataRoot.DataRoot -> Registry.Registry IO -> n ()
spec s dataRoot registry = Spec.describe s "Printing" $ do
  let lea = at "LEA" "161"
      a25 = at "A25" "141"
      deckOf text = DeckList.parse registry (Text.pack text) >>= either (S.brokenCorpus s) (either (Spec.assertFailure s . show) pure . DeckList.sound)
      printingAt name identity = (\p -> p {Printing.identity = Just identity}) <$> S.printingOf s registry name
      lookUpIn printings n = Right (Foldable.find (Foldable.any ((== n) . Face.name) . Card.faces) (fmap Printing.card printings)) :: Either () (Maybe Card.Card)
      viewOf seat oid gs = maybe (Spec.assertFailure s "not in view") pure (Wording.recalled (PlayerView.viewFor (Viewpoint.Seat seat) gs) oid)
      sidesIn texts printings o = either (Spec.assertFailure s . show) pure (Web.Card.sidesOf texts Catalog.MkCatalog {Catalog.cardNamed = lookUpIn printings, Catalog.rarityOf = Registry.rarityAt registry} o)
      -- The printed view's sides, each its name and text.
      printedIn = Maybe.mapMaybe (\side -> fmap ((,) (Text.unpack (Side.name side)) . fmap Text.unpack) (Side.textIn Side.MkPrinted side))
      empty = Setup.emptyGame S.bothPlayers
      -- The sheet alice opens on it, switched to the printed text.
      printedSheet gs o oid sides = Web.Card.sheet Wording.unnamed Map.empty (PlayerView.viewFor (Viewpoint.Seat S.alice) gs) (Just o) (Web.Card.MkReading oid sides True (Just Side.MkPrinted)) [] Just Nothing
      -- What each window offers as alice pays {G} with only these cards in hand.
      offered printings =
        let (ids, gs) = Foldable.foldl' (\(oids, g) p -> let (oid, g') = S.addHandCard p S.alice g in (oids <> [oid], g')) ([], empty) printings
            noting :: Prompt.Prompt r -> State.State [[ObjectId.ObjectId]] r
            noting p = case p of
              Prompt.ChooseManaSource _ _ _ candidates _ -> do
                State.modify' (<> [NonEmpty.toList candidates])
                pure (Just (NonEmpty.head candidates))
              _ -> pure (S.identityAnswer p)
            green = ManaCost.MkManaCost [ManaSymbol.OfType (ManaType.Colored Color.Green)]
            paying = Cost.payMana S.manaPerformer (PaymentSubject.ForNeither Nothing ManaNarrowing.none) ManaSpending.AsProduced S.alice green
         in (ids, State.execState (Engine.runGame noting gs paying) [])

  Spec.it s "a deck's Lightning Bolts from LEA and A25 survive parse and render, each with its own words" $ do
    deck <- deckOf "4 Lightning Bolt (LEA) 161\n2 Lightning Bolt (A25) 141\n1 Lightning Bolt\n"
    let bare = fst <$> Registry.firstPrinted registry (Text.pack "Lightning Bolt")
        text = DeckList.render registry Nothing deck
        counted = Map.fromList (fmap (Bifunctor.first Printing.identity) (Map.toList (Deck.cards deck)))
    Spec.assertEqWith s "three printings" counted (Map.fromList [(Just lea, 4), (Just a25, 2), (bare, 1)])
    Spec.assertEqWith s "a suffix for each but the bare name's" (List.sort (filter (not . Text.null) (Text.lines text))) (fmap Text.pack ["1 Lightning Bolt", "2 Lightning Bolt (A25) 141", "4 Lightning Bolt (LEA) 161"])
    again <- deckOf (Text.unpack text)
    Spec.assertEqWith s "read back" again deck
    let bolts = Map.keys (Deck.cards deck)
        (ids, gs) = Foldable.foldl' (\(oids, g) p -> let (oid, g') = S.addHandCard p S.alice g in (oids <> [oid], g')) ([], empty) bolts
    texts <- PrintedTexts.load (PrintedTexts.pathIn dataRoot) >>= either (Spec.assertFailure s . Text.unpack) pure
    said <- traverse (\oid -> viewOf S.alice oid gs >>= sidesIn (Printed.MkHeld texts) bolts) ids
    Spec.assertBool s (Foldable.elem [("Lightning Bolt", ["Lightning Bolt does 3 damage to one target."])] (fmap printedIn said)) ("LEA's: " <> show (fmap printedIn said))
    Spec.assertBool s (Foldable.elem [("Lightning Bolt", ["Lightning Bolt deals 3 damage to target creature or player."])] (fmap printedIn said)) ("A25's: " <> show (fmap printedIn said))

    -- Fire // Ice: APC records each half's own text; F06 records none.
    fire <- S.printingOf s registry "Fire"
    let facesAt identity = do
          let printing = fire {Printing.identity = Just identity}
              (oid, g) = S.addHandCard printing S.alice empty
          o <- viewOf S.alice oid g
          fmap printedIn (sidesIn (Printed.MkHeld texts) [printing] o)
    halves <- facesAt (at "APC" "128")
    Spec.assertEqWith s "each half's" halves [("Fire", ["Fire deals 2 damage divided as you choose among any number of target creatures and/or players."]), ("Ice", ["Tap target permanent.", "Draw a card."])]
    unrecorded <- facesAt (at "F06" "12a")
    Spec.assertEqWith s "none recorded" unrecorded []

    -- The two data files agree: each text's printing is one the table names,
    -- with an entry for each of its card's faces, naming a text.
    let table = PrintingTable.printings (Registry.printings registry)
        size = Seq.length (PrintedTexts.Type.texts texts)
        broken = do
          (set, byNumber) <- Map.toList (PrintedTexts.Type.printings texts)
          (number, faces) <- Map.toList byNumber
          let expected = fmap (Foldable.length . Text.Extra.splitOn (' ' :| "// ") . PrintingEntry.card) (Map.lookup set table >>= Map.lookup number)
              sound = expected == Just (Foldable.length faces) && Foldable.all (Foldable.all (\n -> toInteger n < toInteger size)) faces
          if sound then [] else [(set, number)]
    Spec.assertEqWith s "one date" (PrintedTexts.Type.date texts) (PrintingTable.date (Registry.printings registry))
    Spec.assertEqWith s "every text's printing in the table, face for face" broken []

  -- Both cards are named Joven and Chandler, and that name fetches the other.
  Spec.it s "a variant's sheet reads its own text, not the other card's of its name" $ do
    variant <- printingAt "Joven and Chandler (Unknown Event)" (at "UNK" "20230525")
    plain <- printingAt "Joven and Chandler" (at "MBC" "24")
    let lookUp n
          | n == CardName.MkCardName (Text.pack "Joven and Chandler (Unknown Event)") = Right (Just (Printing.card variant))
          | otherwise = lookUpIn [plain] n
        saidOf printing = do
          let (oid, gs) = S.addHandCard printing S.alice empty
          o <- viewOf S.alice oid gs
          sides <- either (Spec.assertFailure s . show) pure (Web.Card.sidesOf Printed.MkComing Catalog.MkCatalog {Catalog.cardNamed = lookUp, Catalog.rarityOf = const Nothing} o)
          pure (Foldable.any (Text.isPrefixOf (Text.pack "Backup 2")) (Foldable.concat (Maybe.mapMaybe (Side.textIn Side.MkOracle) sides)))
    its <- saidOf variant
    Spec.assertEqWith s "the variant has backup" its True
    others <- saidOf plain
    Spec.assertEqWith s "the MBC card has none" others False

  -- docs/decisions/whether-two-printings-of-a-card-are-one-option.md
  Spec.it s "two printings of a card in a hand are two offers, and two copies of one are one" $ do
    old <- printingAt "Elvish Spirit Guide" (at "ALL" "89")
    new <- printingAt "Elvish Spirit Guide" (at "DMR" "157")
    let (_, once) = offered [old, old]
        (mixed, each) = offered [old, new]
    Spec.assertEqWith s "copies of one" (fmap Foldable.length once) [1]
    Spec.assertEqWith s "one of each" (fmap List.sort each) [List.sort mixed]

  Spec.it s "a table shares one tile among permanents of one printing alone" $ do
    old <- printingAt "Mountain" (at "LEA" "292")
    new <- printingAt "Mountain" (at "A25" "247")
    let tiled printings =
          let gs = Foldable.foldl' (\g p -> snd (S.addPermanent p S.alice g)) empty printings
           in Text.isInfixOf (Text.pack "\x00d7\&2") (Html.toText (Board.view Wording.unnamed (Web.Question.readOnly id) Map.empty (PlayerView.viewFor (Viewpoint.Seat S.alice) gs)))
    Spec.assertEqWith s "two of one, one of each" (tiled [old, old], tiled [old, new]) (True, False)

  -- Magma Giant's first printing is a starter set's, Kemba's Skyguard has a
  -- duel deck's from before Scars of Mirrodin, Skinrender a promo's,
  -- and the last of them came out in two sets of one day.
  Spec.it s "a card was originally printed in its earliest expansion, core, commander, draft or starter set" $ do
    let table = Registry.printings registry
        originally name = PrintingTable.originallyAmong table (Registry.printedIn registry (Text.pack name))
    Spec.assertEq s (fmap originally ["Magma Giant", "Kemba's Skyguard", "Skinrender", "Bloodshot Trainee", "Chimil, the Inner Sun"]) (fmap (Set.fromList . fmap Text.pack) [["P02"], ["SOM"], ["SOM"], ["FUT"], ["LCC", "LCI"]])

  -- Leonin Scimitar's fifth set printed it in Spanish alone; Darksteel Axe has
  -- four; Watchwolf's sixth was sold only online.
  Spec.it s "a card's releases are the sets with an English printing of it, those sold only online left out" $ do
    let table = Registry.printings registry
        releases name = Map.size (PrintingTable.releasesAmong table (Registry.printedIn registry (Text.pack name)))
    Spec.assertEq s (fmap releases ["Leonin Scimitar", "Darksteel Axe", "Watchwolf"]) [4, 4, 5]

  Spec.it s "a collector number is its last run of digits, and none without one" $ do
    let numeral = PrintingIdentity.numeral . at "PLST"
    Spec.assertEq s (fmap numeral ["64", "64\9733", "12a", "10E-5", "A25-141", "\9733"]) [Just 64, Just 64, Just 12, Just 5, Just 141, Nothing]

  Spec.it s "CR 100.2a four of a card counts it across its printings" $ do
    deck <- deckOf "3 Lightning Bolt (LEA) 161\n2 Lightning Bolt (A25) 141\n"
    Spec.assertEqWith s "five" (Legality.copiesAtMost Nothing (const False) (Just 4) Deck.cards deck) [Violation.TooManyCopies Nothing (CardName.MkCardName (Text.pack "Lightning Bolt")) 5 4]

  Spec.it s "a bot infers a deck from a card shown, whichever printing of it was" $ do
    old <- printingAt "Lightning Bolt" lea
    new <- printingAt "Lightning Bolt" a25
    bears <- S.printingOf s registry "Grizzly Bears"
    let burn = Deck.fromCards (Map.fromList [(old, 4), (bears, 1)])
        plain = Deck.fromCards (Map.singleton bears 5)
    Spec.assertEqWith s "the weights" (fmap fst (Sample.posterior ((1, burn) :| [(1, plain)]) (Map.singleton new 1))) (1 :| [0])
    Spec.assertEqWith s "what is left of it" (Sample.remainder (Deck.cards burn) (Map.singleton new 1)) (Map.fromList [(old, 3), (bears, 1)])

  Spec.it s "CR 400.2 / 708.5 a face-down permanent's printing reaches its controller alone, and a hand card's its owner alone" $ do
    tracker <- printingAt "Ainok Tracker" (at "KTK" "96")
    bolt <- printingAt "Lightning Bolt" lea
    let (oid, placed) = S.addPermanent tracker S.alice empty
        (held, gs) = S.addHandCard bolt S.alice placed {GameState.objects = Map.adjust (\o -> o {Object.facing = Facing.faceDown FaceDownReason.Morphed}) oid (GameState.objects placed)}
    mine <- viewOf S.alice oid gs
    theirs <- viewOf S.bob oid gs
    inHand <- viewOf S.alice held gs
    Spec.assertEqWith s "alice" (ObjectView.printed mine, ObjectView.printed inHand) (Seq.singleton (physical "Ainok Tracker" (at "KTK" "96")), Seq.singleton (physical "Lightning Bolt" lea))
    Spec.assertEqWith s "bob" (ObjectView.printed theirs) Seq.empty
    let sent = Common.render (Codec.encode Codec.PlayerView.codec (PlayerView.viewFor (Viewpoint.Seat S.bob) gs))
    Spec.assertBool s (not (Foldable.any (\x -> Text.isInfixOf (Text.pack x) sent) ["KTK", "LEA"])) "no part of bob's view says either"
    Spec.assertEqWith s "nor his view of her hand" (fmap SeatView.hand (Foldable.find ((== S.alice) . SeatView.player) (PlayerView.Type.seats (PlayerView.viewFor (Viewpoint.Seat S.bob) gs)))) (Just [])

  Spec.it s "CR 707.2 a Clone copying Serra Angel is Clone's cardboard, and a token is none" $ do
    (_, decoded) <- Load.loadFile (Load.rootIn dataRoot <> "/mirrormind-crown-on-a-clone-makes-copies-of-what-the-clone-copies.json")
    scenario <- either (Spec.assertFailure s . Text.unpack) pure decoded
    final <- Scenario.run registry scenario >>= either (Spec.assertFailure s . Text.unpack . Scenario.render) pure
    -- The scenario makes its cards by name; say which printing each is.
    let bookkeeping = GameState.bookkeeping final
        gs = final {GameState.bookkeeping = bookkeeping {Bookkeeping.printings = KnownPrintings.fromMap (fmap (\p -> if S.nameOf (Printing.card p) == CardName.MkCardName (Text.pack "Clone") then p {Printing.identity = Just (at "10E" "73")} else p) (KnownPrintings.byId (Bookkeeping.printings bookkeeping)))}}
        permanents = PlayerView.Type.battlefield (PlayerView.viewFor (Viewpoint.Seat S.bob) gs)
        clones = filter ((== Just (CardName.MkCardName (Text.pack "Clone"))) . ObjectView.beneathCopy) permanents
        tokens = filter (\o -> maybe False (isToken . Object.source) (Game.lookupObject (ObjectView.object o) gs)) permanents
        texts = Printed.MkHeld (PrintedTexts.Type.MkPrintedTexts Text.empty (Map.singleton (Text.pack "10E") (Map.singleton (Text.pack "73") [Just 0])) (Seq.singleton (Text.pack "As Clone comes into play")))
    clone <- S.printingOf s registry "Clone"
    angel <- S.printingOf s registry "Serra Angel"
    sides <- traverse (sidesIn texts [clone, angel]) clones
    Spec.assertEqWith s "printed" (fmap printedIn sides) [[("Clone", ["As Clone comes into play"])]]
    Spec.assertEqWith s "while its Oracle text is the Angel's" (fmap (fmap (Text.unpack . Side.name) . filter (Maybe.isJust . Side.textIn Side.MkOracle)) sides) [["Serra Angel"]]
    Spec.assertBool s (not (Foldable.null tokens) && Foldable.all (Seq.null . ObjectView.printed) tokens) "tokens have no printing"
    plain <- traverse (sidesIn texts [clone, angel]) tokens
    Spec.assertBool s (Foldable.all (Foldable.notElem Side.MkPrinted . Web.Card.views Side.MkRendered) plain) "nor a Printed view"

  Spec.it s "CR 713.8 / 731.2 a melded or merged permanent is each of its physical cards" $ do
    bolt <- printingAt "Lightning Bolt" lea
    bears <- printingAt "Grizzly Bears" (at "LEA" "201")
    let (oid, placed) = S.addPermanent bears S.alice empty
        (boltId, one) = Game.intern bolt placed
        (bearsId, two) = Game.intern bears one
        (tokenId, three) = Game.intern (Printing.ofCard (Printing.card bears)) two
        sourced source = three {GameState.objects = Map.adjust (\o -> o {Object.source = source o}) oid (GameState.objects three)}
        shown facing component = ShownComponent.MkShownComponent component Nothing facing
        down = Facing.faceDown FaceDownReason.Morphed
        melded = sourced (\o -> Source.OfMeld (MeldSource.MkMeldSource tokenId (Game.componentCardOf o boltId :| [Game.componentCardOf o bearsId]) MeldKind.Melded))
        merged facing = sourced (\o -> Source.OfMerge (shown Facing.FaceUp (MergeComponent.OfCard (Game.componentCardOf o bearsId)) :| [shown Facing.FaceUp (MergeComponent.OfToken tokenId Nothing), shown facing (MergeComponent.OfCard (Game.componentCardOf o boltId))]))
        printedTo :: PlayerId.PlayerId -> GameState.GameState -> IO [PrintedCard.PrintedCard]
        printedTo seat gs = Foldable.toList . ObjectView.printed <$> viewOf seat (oid :: ObjectId.ObjectId) gs
        both = [physical "Grizzly Bears" (at "LEA" "201"), physical "Lightning Bolt" lea]
    printedTo S.bob melded >>= \got -> Spec.assertEqWith s "melded" got (reverse both)
    printedTo S.bob (merged Facing.FaceUp) >>= \got -> Spec.assertEqWith s "merged, the token none" got both
    printedTo S.alice (merged down) >>= \got -> Spec.assertEqWith s "a face-down one beneath, to its controller" got both
    printedTo S.bob (merged down) >>= \got -> Spec.assertEqWith s "and to nobody else" got (take 1 both)

  Spec.it s "CR 608.2h a permanent that has left is still the printing it was, and a face-down one still none" $ do
    angel <- S.printingOf s registry "Serra Angel"
    let uncommon = at "30A" "39"
    entry <- maybe (Spec.assertFailure s "not in the table") pure (Registry.printingAt registry uncommon)
    let (oid, gs) = S.addPermanent (Registry.printedAs registry (Printing.card angel) uncommon entry) S.alice empty
        hidden = gs {GameState.objects = Map.adjust (\o -> o {Object.facing = Facing.faceDown FaceDownReason.Manifested}) oid (GameState.objects gs)}
        gone g = S.runPure S.identityAnswer g (Event.changeZone Settle.none oid Zone.Graveyard)
        asked g = fmap (\view -> Filter.matches (Filter.contextIn g Nothing Nothing) view (Filter.Type.Printed (PrintedFact.AtRarity Rarity.MkUncommon))) (Projection.viewWithLastKnownAnywhere g oid)
    Spec.assertEqWith s "after it left" (asked (gone gs)) (Just True)
    Spec.assertEqWith s "after it left face down" (asked (gone hidden)) (Just False)

  -- A split card shows both halves and a double-faced one its front; Fire // Ice
  -- is by David Martin and Franz Vohwinkel, Kuja by Masateru Ikeda.
  Spec.it s "CR 709.1, 712.1 a split card in a hand is by both its halves' artists, a double-faced one by its front's" $ do
    let byArtists name identity = do
          card <- S.printingOf s registry name
          entry <- maybe (Spec.assertFailure s "not in the table") pure (Registry.printingAt registry identity)
          let (oid, gs) = S.addHandCard (Registry.printedAs registry (Printing.card card) identity entry) S.alice empty
          pure (fmap (Filter.traitValues Trait.Artist) (Projection.viewWithLastKnownAnywhere gs oid))
        people = Just . Set.fromList . fmap (DifferingValue.MkWord . Text.pack)
    split <- byArtists "Fire" (at "APC" "128")
    Spec.assertEqWith s "Fire // Ice" split (people ["David Martin", "Franz Vohwinkel"])
    doubleFaced <- byArtists "Kuja, Genome Sorcerer" (at "FIN" "399")
    Spec.assertEqWith s "Kuja" doubleFaced (people ["Masateru Ikeda"])

  -- Here since a scenario reads no board at the prompt, and its answer is among
  -- every artist there is.
  Spec.it s "CR 701.20a a card Squirrel Farm reveals with its credit covered is known by its name, not by its printing" $ do
    farm <- S.printingOf s registry "Squirrel Farm"
    giant <- printingAt "Hill Giant" (at "10E" "212")
    forest <- S.printingOf s registry "Forest"
    let (source, g0) = S.addPermanent farm S.alice (S.landsFor forest S.alice 2 empty)
        (oid, gs) = S.addHandCard giant S.alice g0
        artists = Map.fromList (fmap (\name -> (Text.pack name, Text.pack name)) ["Dan Frazier", "Kev Walker"])
        seen view = do
          seat <- filter ((== S.alice) . SeatView.player) (PlayerView.Type.seats view)
          pure (fmap ObjectView.object (SeatView.hand seat), fmap (\o -> (ObjectView.object o, fmap ProjectedCharacteristics.names (ObjectView.characteristics o), Foldable.toList (ObjectView.printed o))) (SeatView.knownHand seat))
        answer :: Asked.Asked GameState.GameState r -> State.State [([ObjectId.ObjectId], [(ObjectId.ObjectId, Maybe (Set.Set CardName.CardName), [PrintedCard.PrintedCard])])] r
        answer question = case Asked.prompt question of
          Prompt.ReferencePrinted _ -> pure artists
          Prompt.ChooseWord _ pid _ artistsOffered | pid == S.bob -> do
            State.modify' (<> seen (PlayerView.viewFor (Viewpoint.Seat S.bob) (Asked.game question)))
            pure (NonEmpty.head artistsOffered)
          prompt -> pure (S.identityAnswer prompt)
        activated = do
          Foldable.traverse_ (Activate.activateAbility S.alice source) (Activatable.abilitiesFor source gs)
          Stack.Engine.resolveTop
        (_, asked) = State.runState (Engine.runGameAsked answer gs activated) []
    Spec.assertEqWith s "bob at his guess" asked [([], [(oid, Just (Set.singleton (CardName.MkCardName (Text.pack "Hill Giant"))), [])])]

  Spec.it s "a sheet offers the printed text only once it comes, where it differs, or says it did not load, and never Oracle text in its place" $ do
    bolt <- printingAt "Lightning Bolt" lea
    let (oid, gs) = S.addHandCard bolt S.alice empty
    o <- viewOf S.alice oid gs
    coming <- sidesIn Printed.MkComing [bolt] o
    failed <- sidesIn Printed.MkFailed [bolt] o
    Spec.assertEqWith s "coming" (printedIn coming) []
    Spec.assertEqWith s "failed" (printedIn failed) [("Lightning Bolt", ["The printed text didn't load. Choose Printed again to retry."])]
    let held said = Printed.MkHeld (PrintedTexts.Type.MkPrintedTexts Text.empty (Map.singleton (Text.pack "LEA") (Map.singleton (Text.pack "161") [Just 0])) (Seq.singleton (Text.pack said)))
        offeredIn said = fmap (Web.Card.views Side.MkRendered) (sidesIn (held said) [bolt] o)
    old <- offeredIn "Lightning Bolt does 3 damage to one target."
    same <- offeredIn "This spell deals 3 damage to any target."
    textless <- offeredIn ""
    reminded <- offeredIn "Lightning Bolt deals 3 damage to any target. (A player is one.)"
    Spec.assertEqWith s "other words" old [Side.MkRendered, Side.MkPrinted]
    Spec.assertEqWith s "the same but for how it names itself" same [Side.MkRendered]
    Spec.assertEqWith s "no words" textless [Side.MkRendered]
    Spec.assertEqWith s "reminder text, which the rendered text lacks" reminded [Side.MkRendered, Side.MkPrinted]
    let html = Html.toText (printedSheet gs o oid failed)
        has needle = Text.isInfixOf (Text.pack needle) html
    Spec.assertBool s (has "aria-pressed=\"true\">Printed</button>") "the button to retry"
    Spec.assertBool s (has ">LEA 161</span>") ("its printing: " <> Text.unpack html)
    Spec.assertBool s (not (has "any target")) "no Oracle text"

  -- Lightning Bolt's first printing in the table is common.
  Spec.it s "CR 206.2 a sheet says how rare the printing it names is, and nothing of one not known" $ do
    let said identity = do
          bolt <- (\p -> p {Printing.identity = identity}) <$> S.printingOf s registry "Lightning Bolt"
          let (oid, gs) = S.addHandCard bolt S.alice empty
          o <- viewOf S.alice oid gs
          sides <- sidesIn Printed.MkFailed [bolt] o
          let drawn = printedSheet gs o oid sides
              ofClass name = Text.isPrefixOf (Text.pack ("<" <> name)) . Html.toText
          pure (fmap (Text.unpack . Html.spoken) (filter (ofClass "p class=\"printing\"") (Html.elements (Text.pack "p") drawn)), Foldable.length (filter (ofClass "span class=\"rarity") (Html.elements (Text.pack "span") drawn)))
    said (Just a25) >>= \got -> Spec.assertEqWith s "A25's" got (["A25 141 Uncommon"], 1)
    said (Just lea) >>= \got -> Spec.assertEqWith s "LEA's" got (["LEA 161 Common"], 1)
    said (Just (at "LEA" "9999")) >>= \got -> Spec.assertEqWith s "one the table lacks" got (["LEA 9999"], 0)
    said Nothing >>= \got -> Spec.assertEqWith s "no printing" got ([], 0)

-- A token's source.
isToken :: Source.Source -> Bool
isToken source = case source of
  Source.OfToken _ -> True
  _ -> False
