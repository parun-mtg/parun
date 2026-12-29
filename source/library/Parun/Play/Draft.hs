{-# LANGUAGE Safe #-}

-- | A booster draft of one set, and how its bots pick: each seat opens a pack,
-- picks a card and passes the rest, until it has picked from three. Pure, so
-- one draft and the same answers always go the same way.
--
-- A draft goes on a step at a time: every seat with a pack drafts from it, then
-- every pack is passed. A step asks the player what CR 905.2's abilities and
-- their own pick leave to them ('asked'), and is run again from its start with
-- each answer ('answered'), so a draft kept between two answers is its step's
-- start and the answers since.
module Parun.Play.Draft where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.Class as Trans
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Ord as Ord
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Codec.CardName as Codec.CardName
import qualified Parun.Codec.DraftNote as Codec.DraftNote
import qualified Parun.Codec.PrintingIdentity as Codec.PrintingIdentity
import qualified Parun.Engine.Card as EngineCard
import qualified Parun.Engine.DraftNote as DraftNote.Engine
import qualified Parun.Exceptions.InvalidCorpus as InvalidCorpus
import qualified Parun.Extra.Int as Int
import qualified Parun.Extra.Natural as Natural
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Play.CardColors as CardColors
import qualified Parun.Play.Generator as Generator
import qualified Parun.Play.Key as Key
import qualified Parun.Play.Limited as Limited
import qualified Parun.Registry as Registry
import qualified Parun.Types.Booster as Booster
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.DraftAbility as DraftAbility
import qualified Parun.Types.DraftNote as DraftNote
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Generator as Generator.Type
import qualified Parun.Types.Key as Key.Type
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingIdentity as PrintingIdentity
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TypeLine as TypeLine

-- | A draft at the start of a step: its seats, the player's first and each next
-- one to the left of the one before.
data Draft = MkDraft
  { seats :: [Seat],
    -- | Which step of the round this is, from 1.
    pickNumber :: Int,
    -- | The packs an ability may add to the draft, the next first ('AddPack').
    spare :: [[PrintingIdentity.PrintingIdentity]],
    -- | What its chance is drawn from.
    key :: Key.Type.Key,
    -- | The player's answers in this step so far, oldest first, each by its
    -- place among the options asked.
    answers :: [Int],
    -- | Whether it is over, its exchanges made.
    over :: Bool
  }
  deriving (Eq, Show)

data Seat = MkSeat
  { -- | The pack in front of it, less the cards picked from it.
    pack :: [PrintingIdentity.PrintingIdentity],
    -- | What is known of that pack.
    origin :: Origin,
    -- | The packs passed to it behind that one, the next first.
    waiting :: [([PrintingIdentity.PrintingIdentity], Origin)],
    -- | Its packs for the rounds to come, the next first.
    unopened :: [[PrintingIdentity.PrintingIdentity]],
    -- | What it has picked, oldest first: its card pool once the draft is over
    -- (CR 905.1d).
    picks :: [PrintingIdentity.PrintingIdentity],
    -- | Those of its picks that are face up, each with how many cards it has
    -- drafted at random for it (CR 905.2c).
    faceUp :: [(PrintingIdentity.PrintingIdentity, Natural.Type.Natural)],
    -- | The cards it removed from the draft, which are in no pool.
    removed :: [PrintingIdentity.PrintingIdentity],
    -- | CR 905.2b: what it noted, by the name of the card noted for; a player
    -- by their seat.
    notes :: Map.Map CardName.CardName (Seq.Seq DraftNote.DraftNote),
    -- | How many cards it has drafted this round.
    drafted :: Natural.Type.Natural,
    -- | Whether it drafts nothing more this round ('DraftWholePack').
    sittingOut :: Bool,
    -- | How many packs it is to pass without drafting from.
    skips :: Natural.Type.Natural,
    -- | The cards whose notes its next pick is for ('NoteNextCard').
    nextNoted :: [CardName.CardName],
    -- | The seats that look at its next pick, each with the card that has it
    -- do so ('LookAtPlayersNextCard').
    lookers :: [(Int, PrintingIdentity.PrintingIdentity)]
  }
  deriving (Eq, Show)

-- | Where a pack has been.
data Origin = MkOrigin
  { -- | The seat that passed it on, none for one just opened.
    passedBy :: Maybe Int,
    -- | The seats watching for the next card drafted from it, each with the
    -- card that has it do so.
    watchers :: [(Int, PrintingIdentity.PrintingIdentity)],
    -- | How many seats in a row passed it without drafting from it.
    undrafted :: Int
  }
  deriving (Eq, Show)

-- | A pack just opened.
fresh :: Origin
fresh = MkOrigin {passedBy = Nothing, watchers = [], undrafted = 0}

-- | A seat with these packs to come, nothing drafted.
seated :: [[PrintingIdentity.PrintingIdentity]] -> Seat
seated packs =
  MkSeat
    { pack = [],
      origin = fresh,
      waiting = [],
      unopened = packs,
      picks = [],
      faceUp = [],
      removed = [],
      notes = Map.empty,
      drafted = 0,
      sittingOut = False,
      skips = 0,
      nextNoted = [],
      lookers = []
    }

-- | Which way a round's packs are passed.
data Direction = MkLeft | MkRight
  deriving (Bounded, Enum, Eq, Show)

-- | What the player is asked.
data Question
  = -- | Which card to draft.
    MkPick
  | -- | Nothing: a pack passed on undrafted, which they may look at.
    MkPassing
  | -- | Whether to draft an additional card.
    MkAnother
  | -- | Whether to note this card, just drafted.
    MkNote PrintingIdentity.PrintingIdentity
  | -- | Whether to remove this card, just drafted, from the draft.
    MkRemove PrintingIdentity.PrintingIdentity
  | -- | Whether to add a pack to the draft for this card.
    MkAddPack PrintingIdentity.PrintingIdentity
  | -- | Which colour to choose for this card, drafted by this seat.
    MkColorFor PrintingIdentity.PrintingIdentity Int
  | -- | Which card this seat has drafted, among the pack's: any other name is
    -- as wrong as each of the rest.
    MkGuess Int
  | -- | Whom to pass a pack's last card to.
    MkLastCard
  | -- | Nothing: these are the cards this card shows, a seat's or a pack's.
    MkSeen PrintingIdentity.PrintingIdentity (Maybe Int) [PrintingIdentity.PrintingIdentity]
  | -- | Which card to reveal to be exchanged.
    MkReveal
  | -- | Which card to offer for this one, revealed by this seat.
    MkOffer Int PrintingIdentity.PrintingIdentity
  | -- | Which card offered for this one to accept.
    MkAccept PrintingIdentity.PrintingIdentity
  deriving (Eq, Show)

-- | What the player may answer.
data Option
  = -- | A card: to draft, guess, reveal or offer.
    MkCard PrintingIdentity.PrintingIdentity
  | -- | A card at random.
    MkRandom
  | -- | Uses this card of theirs.
    MkUse PrintingIdentity.PrintingIdentity
  | -- | Turns this card down to look at a pack: this seat's still to open, so
    -- many after its next, or waiting behind the one in front of it.
    MkLookAt PrintingIdentity.PrintingIdentity Int (Either Int Int)
  | -- | Turns this card down to look at this seat's next pick, or passes to it.
    MkSeatOf (Maybe PrintingIdentity.PrintingIdentity) Int
  | MkColor Color.Color
  | -- | This seat's card offered.
    MkOffered Int PrintingIdentity.PrintingIdentity
  | -- | Goes on, declining what is offered.
    MkGoOn
  deriving (Eq, Show)

-- | A question to the player, and the draft as it is asked, part-way through a
-- step.
data Asked = MkAsked
  { question :: Question,
    options :: [Option],
    during :: Draft
  }
  deriving (Eq, Show)

-- | How many packs each seat opens (CR 905.1a).
count :: Int
count = 3

-- | A draft of these packs, each seat's in the order it opens them, the first
-- open. Every pack of a round holds as many cards, as a set's all do.
new :: [[[PrintingIdentity.PrintingIdentity]]] -> Draft
new packs =
  MkDraft
    { seats = fmap (opening . seated) packs,
      pickNumber = 1,
      spare = [],
      key = unseeded,
      answers = [],
      over = False
    }

-- | The key of a draft given none.
unseeded :: Key.Type.Key
unseeded = Key.Type.UnsafeKey (Seq.replicate 8 0)

-- | A seat at the start of a round, its next pack open in front of it.
opening :: Seat -> Seat
opening seat =
  seat
    { pack = Maybe.fromMaybe [] (Maybe.listToMaybe (unopened seat)),
      origin = fresh,
      unopened = drop 1 (unopened seat),
      drafted = 0,
      sittingOut = False
    }

-- | Which round of the draft this is, from 1.
roundNumber :: Draft -> Int
roundNumber draft = count - maybe 0 (Foldable.length . unopened) (Maybe.listToMaybe (seats draft))

-- | Every card opened or still to open, wherever it is.
everyCard :: Draft -> [PrintingIdentity.PrintingIdentity]
everyCard draft = Foldable.concat (spare draft) <> Foldable.concatMap (\seat -> pack seat <> Foldable.concatMap fst (waiting seat) <> Foldable.concat (unopened seat) <> picks seat <> removed seat) (seats draft)

-- | Which way this round's packs go: left in the first and third, right in
-- the second (CR 905.1b).
direction :: Draft -> Direction
direction draft = if even (roundNumber draft) then MkRight else MkLeft

-- | The seat beside this one, of so many.
beside :: Direction -> Int -> Int -> Int
beside way many i = case way of
  MkLeft -> mod (i + 1) many
  MkRight -> mod (i - 1) many

-- | A step under way.
data Running = MkRunning
  { now :: Draft,
    -- | The player's answers still to come to, the next first.
    left :: [Int],
    generator :: Generator.Type.Generator
  }

type Step = State.StateT Running (Either Asked)

-- | What the draft asks the player next, if it is not over.
asked :: Cards -> Draft -> Maybe Asked
asked cards draft
  | over draft = Nothing
  | otherwise = either Just (asked cards) (stepped cards draft)

-- | The draft with the player's answer, by its place among the options asked:
-- on through every step that asks nothing more. As it was for no such option.
answered :: Cards -> Int -> Draft -> Draft
answered cards answer draft = case asked cards draft of
  Just asking
    | answer >= 0,
      answer < Foldable.length (options asking) ->
        let onward started = if over started then started else either (const started) onward (stepped cards started)
            -- A step that asks nothing is over before the answer.
            begun = onward draft
         in onward begun {answers = answers begun <> [answer]}
  _ -> draft

-- | The draft after the player picks this card and every bot its own
-- ('choice'), the packs passed on, or the next opened where they have run
-- out. As it was for a card not the player's to pick.
picking :: Cards -> PrintingIdentity.PrintingIdentity -> Draft -> Draft
picking cards mine draft = Maybe.fromMaybe draft $ do
  asking <- asked cards draft
  Monad.guard (question asking == MkPick)
  place <- List.elemIndex (MkCard mine) (options asking)
  pure (answered cards place draft)

-- | The draft a step on, or what the step asks the player that they have not
-- answered.
stepped :: Cards -> Draft -> Either Asked Draft
stepped cards draft =
  let seed = Generator.derive (key draft) (Natural.toWord64Saturating (Int.toNaturalSaturating (1000 * roundNumber draft + pickNumber draft)))
      running = MkRunning {now = draft, left = answers draft, generator = Generator.fromKey seed}
   in fmap (\done -> (now done) {answers = []}) (State.execStateT (step cards) running)

-- | Every seat with a pack drafts from it, then every pack is passed, and the
-- next round's opened or the draft ended where none is left.
--
-- CR 905.2a: what several seats would do at once they do in seat order; the
-- bots have no order of their own to agree on.
step :: Cards -> Step ()
step cards = do
  many <- State.gets (Foldable.length . seats . now)
  Foldable.for_ [0 .. many - 1] (acting cards)
  passing cards
  draft <- State.gets now
  let empty = Foldable.all (Foldable.null . pack) (seats draft)
      unopenedLeft = Foldable.any (not . Foldable.null . unopened) (seats draft)
  if not empty
    then changing (\d -> d {pickNumber = pickNumber d + 1})
    else
      if unopenedLeft
        then changing (\d -> d {seats = fmap opening (seats d), pickNumber = 1})
        else do
          exchanging cards
          changing (\d -> d {over = True})

changing :: (Draft -> Draft) -> Step ()
changing change = State.modify' (\running -> running {now = change (now running)})

-- | Changes one seat.
seating :: Int -> (Seat -> Seat) -> Step ()
seating i change = changing (\d -> d {seats = zipWith (\j seat -> if i == j then change seat else seat) [0 ..] (seats d)})

seatAt :: Int -> Step Seat
seatAt i = State.gets (Maybe.fromMaybe (seated []) . Maybe.listToMaybe . drop i . seats . now)

-- | A draw of chance.
chance :: State.State Generator.Type.Generator a -> Step a
chance draw = State.state (\running -> let (drawn, after) = State.runState draw (generator running) in (drawn, running {generator = after}))

-- | What a seat answers: the player as they have, or not yet; a bot by
-- 'deciding'.
asking' :: Cards -> Int -> Question -> [Option] -> Step Option
asking' cards i what offered
  | i /= 0 = fmap (\seat -> deciding cards seat what offered) (seatAt i)
  | otherwise = do
      running <- State.get
      let unanswered :: Step Option
          unanswered = Trans.lift (Left (MkAsked {question = what, options = offered, during = now running}))
      case left running of
        [] -> unanswered
        first : rest -> maybe unanswered (<$ State.put running {left = rest}) (Maybe.listToMaybe (drop first offered))

-- | What a bot answers: the best card ('choice') to draft, and to guess of the
-- pack it saw; a use of a card where that does it good; else it goes on.
deciding :: Cards -> Seat -> Question -> [Option] -> Option
deciding cards seat what offered =
  let held = picks seat
      two = colors cards held
      valued card = maybe (-1) (worth (Foldable.length held + 1) two) (Map.lookup card cards)
      cardsOffered = Maybe.mapMaybe (\x -> case x of MkCard card -> Just card; _ -> Nothing) offered
      best = maybe first' MkCard (choice cards cardsOffered held)
      first' = Maybe.fromMaybe MkGoOn (Maybe.listToMaybe offered)
   in case what of
        MkPick -> best
        MkPassing -> MkGoOn
        -- Worth a use of its own card for a better one.
        MkAnother -> case choice cards (pack seat) held of
          Just card -> Maybe.fromMaybe MkGoOn (Foldable.find (\x -> case x of MkUse used -> valued used < valued card; _ -> False) offered)
          Nothing -> MkGoOn
        MkNote card -> if maybe False (\(_, printing) -> not (Foldable.null (CardColors.castableFaces two (Printing.card printing)))) (Map.lookup card cards) then first' else MkGoOn
        MkRemove _ -> MkGoOn
        MkAddPack _ -> first'
        MkColorFor _ _ -> Maybe.fromMaybe first' (Foldable.find (\x -> case x of MkColor color -> Set.member color two; _ -> False) offered)
        MkGuess _ -> best
        MkLastCard -> first'
        MkSeen {} -> MkGoOn
        MkReveal -> MkGoOn
        -- The best card it holds that is worth less to it than the one revealed.
        MkOffer _ card -> maybe MkGoOn MkCard (choice cards (filter ((< valued card) . valued) cardsOffered) held)
        MkAccept _ -> MkGoOn

-- | The abilities a card has as it is drafted; none for one not known.
abilities :: Cards -> PrintingIdentity.PrintingIdentity -> [DraftAbility.DraftAbility]
abilities cards card = foldMap (Face.draftAbilities . EngineCard.combined . Printing.card . snd) (Map.lookup card cards)

-- | How many of these cards may add a pack to the draft.
adders :: Cards -> [PrintingIdentity.PrintingIdentity] -> Int
adders cards = Foldable.length . filter (Foldable.elem DraftAbility.AddPack . abilities cards)

-- | A card's name; its number for one not known.
nameOf :: Cards -> PrintingIdentity.PrintingIdentity -> CardName.CardName
nameOf cards card = maybe (CardName.MkCardName (PrintingIdentity.number card)) (Face.name . EngineCard.combined . Printing.card . snd) (Map.lookup card cards)

-- | A seat's face-up cards with an ability like this, each printing once.
using :: Cards -> (DraftAbility.DraftAbility -> Bool) -> [PrintingIdentity.PrintingIdentity] -> [PrintingIdentity.PrintingIdentity]
using cards wanted = filter (Foldable.any wanted . abilities cards) . ListUtils.nubOrd

-- | Turns one copy of a face-up card face down (CR 905.2c).
turnDown :: PrintingIdentity.PrintingIdentity -> Seat -> Seat
turnDown card seat =
  let (before, after) = List.break ((== card) . fst) (faceUp seat)
   in seat {faceUp = before <> drop 1 after}

-- | CR 905.2b: a note for a card.
noting :: Cards -> PrintingIdentity.PrintingIdentity -> DraftNote.DraftNote -> Seat -> Seat
noting cards card note seat = seat {notes = Map.insertWith (flip (<>)) (nameOf cards card) (Seq.singleton note) (notes seat)}

-- | Whether a seat drafts at random, seeing no pack ('DraftAtRandom').
unseeing :: Cards -> Seat -> Bool
unseeing cards seat =
  let random ability = case ability of
        DraftAbility.DraftAtRandom _ -> True
        _ -> False
   in not (Foldable.null (using cards random (fmap fst (faceUp seat))))

-- | One seat's turn at the pack in front of it.
acting :: Cards -> Int -> Step ()
acting cards i = do
  seat <- seatAt i
  let looking = do
        seating i (\s -> s {origin = (origin s) {undrafted = undrafted (origin s) + 1}})
        Monad.unless (unseeing cards seat) (Monad.void (asking' cards i MkPassing [MkGoOn]))
  if Foldable.null (pack seat)
    then pure ()
    else
      if sittingOut seat
        then looking
        else
          if skips seat > 0
            then seating i (\s -> s {skips = skips s - 1}) *> looking
            else draftingFrom cards i

-- | Drafts from the pack in front of a seat: a card, or with an ability all
-- of them, or one more for each it uses.
draftingFrom :: Cards -> Int -> Step ()
draftingFrom cards i = do
  seat <- seatAt i
  draft <- State.gets now
  let up = fmap fst (faceUp seat)
      many = Foldable.length (seats draft)
      -- A pack nobody else is looking at: unopened, or waiting behind another.
      hidden :: [(Int, Either Int Int)]
      hidden = do
        (j, other) <- zip [0 ..] (seats draft)
        fmap ((,) j . Left) [0 .. Foldable.length (unopened other) - 1] <> fmap ((,) j . Right) [0 .. Foldable.length (waiting other) - 1]
      whole = fmap MkUse (using cards (== DraftAbility.DraftWholePack) up)
      looks = if unseeing cards seat then [] else (\card (j, at) -> MkLookAt card j at) <$> using cards (== DraftAbility.LookAtPack) up <*> hidden
      follows = (\card j -> MkSeatOf (Just card) (mod (i + j) many)) <$> using cards (== DraftAbility.LookAtPlayersNextCard) up <*> [1 .. many - 1]
  taken <- drawing cards i (whole <> looks <> follows)
  case taken of
    MkUse card -> do
      seating i (\s -> (turnDown card s) {sittingOut = True})
      let rest = do
            held <- seatAt i
            Monad.unless (Foldable.null (pack held)) (drawing cards i [] >>= draftingOption cards i >> rest)
      rest
    MkLookAt card j at -> do
      seating i (turnDown card)
      other <- seatAt j
      let shown = case at of
            Left n -> Foldable.fold (Maybe.listToMaybe (drop n (unopened other)))
            Right n -> foldMap fst (Maybe.listToMaybe (drop n (waiting other)))
      _ <- asking' cards i (MkSeen card (Just j) shown) [MkGoOn]
      draftingFrom cards i
    MkSeatOf (Just card) j -> do
      seating i (turnDown card)
      seating j (\s -> s {lookers = lookers s <> [(i, card)]})
      draftingFrom cards i
    _ -> do
      draftingOption cards i taken
      returned <- draftingMore cards i up
      seating i (\s -> s {pack = pack s <> returned})

-- | Which card a seat drafts, or what else it does of these.
drawing :: Cards -> Int -> [Option] -> Step Option
drawing cards i others = do
  seat <- seatAt i
  let blind = unseeing cards seat
  asking' cards i MkPick ((if blind then [MkRandom] else fmap MkCard (pack seat)) <> others)

-- | Drafts the card a seat chose, or one at random.
draftingOption :: Cards -> Int -> Option -> Step ()
draftingOption cards i option = do
  seat <- seatAt i
  case option of
    MkCard card -> draftingCard cards i False card
    MkRandom -> Foldable.for_ (NonEmpty.nonEmpty (pack seat)) $ \held -> do
      card <- chance (Generator.pick held)
      draftingCard cards i True card
    _ -> pure ()

-- | An additional card for each ability a seat uses to draft one, of these
-- cards, face up before the card just drafted was; the cards that go into the
-- pack for it.
draftingMore :: Cards -> Int -> [PrintingIdentity.PrintingIdentity] -> Step [PrintingIdentity.PrintingIdentity]
draftingMore cards i earlier = do
  seat <- seatAt i
  let isAnother ability = ability == DraftAbility.DraftAnotherForThis || ability == DraftAbility.DraftAnotherForNextPack
      up = fmap fst (faceUp seat)
      usable = using cards isAnother (filter (\card -> Foldable.elem card up) earlier)
  if Foldable.null (pack seat) || Foldable.null usable
    then pure []
    else do
      answer <- asking' cards i MkAnother (fmap MkUse usable <> [MkGoOn])
      case answer of
        MkUse card -> do
          let returning = Foldable.elem DraftAbility.DraftAnotherForThis (abilities cards card)
          seating i (\s -> let down = turnDown card s in if returning then down {picks = List.delete card (picks down)} else down {skips = skips down + 1})
          drawing cards i [] >>= draftingOption cards i
          fmap ((if returning then [card] else []) <>) (draftingMore cards i (List.delete card up))
        _ -> pure []

-- | One card drafted from the pack in front of a seat, with everything that
-- happens as it is.
draftingCard :: Cards -> Int -> Bool -> PrintingIdentity.PrintingIdentity -> Step ()
draftingCard cards i atRandom card = do
  before <- seatAt i
  many <- State.gets (Foldable.length . seats . now)
  let counted (up, n) =
        let limits = Maybe.mapMaybe (\ability -> case ability of DraftAbility.DraftAtRandom most -> Just most; _ -> Nothing) (abilities cards up)
         in if atRandom && not (Foldable.null limits) then (if Foldable.any (<= n + 1) limits then Nothing else Just (up, n + 1)) else Just (up, n)
      watching = watchers (origin before)
      earlier = fmap fst (faceUp before)
  seating i $ \s ->
    s
      { pack = List.delete card (pack s),
        origin = (origin s) {watchers = [], undrafted = 0},
        picks = picks s <> [card],
        drafted = drafted s + 1,
        faceUp = Maybe.mapMaybe counted (faceUp s),
        nextNoted = [],
        lookers = []
      }
  Foldable.for_ watching $ \(j, by) -> do
    Monad.when (j /= i && Foldable.elem DraftAbility.LookAtNextCard (abilities cards by)) (Monad.void (asking' cards j (MkSeen by (Just i) [card]) [MkGoOn]))
    Monad.when (Foldable.elem DraftAbility.GuessNextCard (abilities cards by)) $ do
      guessed <- asking' cards j (MkGuess i) (fmap MkCard (ListUtils.nubOrd (pack before)))
      Monad.when (fmap (nameOf cards) (cardOf guessed) == Just (nameOf cards card)) (seating j (noting cards by (DraftNote.Number 1)))
  Foldable.for_ (lookers before) (\(j, by) -> asking' cards j (MkSeen by (Just i) [card]) [MkGoOn])
  -- Aether Searcher's own name, by which a later card of it is noted for.
  Foldable.for_ (nextNoted before) $ \name ->
    seating i (\s -> s {notes = Map.insertWith (flip (<>)) name (Seq.singleton (DraftNote.Name (nameOf cards card))) (notes s)})
  Foldable.for_ (abilities cards card) (asDrafted cards many i card)
  noteDrafted cards i card earlier
  removing cards i card earlier

-- | The card an option names, if any.
cardOf :: Option -> Maybe PrintingIdentity.PrintingIdentity
cardOf option = case option of
  MkCard card -> Just card
  MkOffered _ card -> Just card
  _ -> Nothing

-- | What a card's own ability does as a seat, of so many, drafts it.
asDrafted :: Cards -> Int -> Int -> PrintingIdentity.PrintingIdentity -> DraftAbility.DraftAbility -> Step ()
asDrafted cards many i card ability =
  let watch = seating i (\s -> s {origin = (origin s) {watchers = watchers (origin s) <> [(i, card)]}})
   in case ability of
        DraftAbility.FaceUp -> seating i (\s -> s {faceUp = faceUp s <> [(card, 0)]})
        DraftAbility.NoteCount -> seating i (\s -> noting cards card (DraftNote.Number (drafted s)) s)
        DraftAbility.NotePasser -> seating i (\s -> maybe s (\j -> noting cards card (DraftNote.Player (PlayerId.MkPlayerId (Int.toNaturalSaturating j))) s) (passedBy (origin s)))
        -- CR 905.2b: the player to the right, the drafter, then the one to the left.
        DraftAbility.NoteColors -> do
          let choosing chosen j = do
                answer <- asking' cards j (MkColorFor card i) (fmap MkColor (filter (\color -> Foldable.notElem color chosen) [minBound .. maxBound]))
                pure (chosen <> Maybe.maybeToList (case answer of MkColor color -> Just color; _ -> Nothing))
          chosen <- Foldable.foldlM choosing [] [beside MkRight many i, i, beside MkLeft many i]
          Foldable.for_ chosen (seating i . noting cards card . DraftNote.Color)
        DraftAbility.NoteNextCard -> seating i (\s -> s {nextNoted = nextNoted s <> [nameOf cards card]})
        DraftAbility.LookAtNextCard -> watch
        DraftAbility.GuessNextCard -> watch
        DraftAbility.AddPack -> do
          added <- State.gets (Maybe.listToMaybe . spare . now)
          Foldable.for_ added $ \pack' -> do
            answer <- asking' cards i (MkAddPack card) [MkUse card, MkGoOn]
            Monad.when (answer == MkUse card) $ do
              changing (\d -> d {spare = drop 1 (spare d)})
              -- Behind the pack in front of it, which it passes first.
              seating i (\s -> s {waiting = (pack', fresh) : waiting s})
        _ -> pure ()

-- | Notes a card just drafted for each face-up card a seat uses to, turning
-- it down.
noteDrafted :: Cards -> Int -> PrintingIdentity.PrintingIdentity -> [PrintingIdentity.PrintingIdentity] -> Step ()
noteDrafted cards i card earlier =
  let face = fmap (EngineCard.combined . Printing.card . snd) (Map.lookup card cards)
      creature = maybe False EngineCard.isCreature face
      named = [DraftNote.Name (nameOf cards card)]
      noteFor ability = case ability of
        DraftAbility.NoteName -> Just named
        DraftAbility.NoteCreatureName | creature -> Just named
        DraftAbility.NoteCreatureTypes | creature -> Just (fmap DraftNote.CreatureType (foldMap (filter (Maybe.isJust . Subtype.creatureTypeWord) . TypeLine.subtypes . Face.typeLine) face))
        _ -> Nothing
      usable = using cards (Maybe.isJust . noteFor) earlier
   in Monad.unless (Foldable.null usable) $ do
        answer <- asking' cards i (MkNote card) (fmap MkUse usable <> [MkGoOn])
        case answer of
          MkUse used -> do
            let made = Foldable.fold (Maybe.mapMaybe noteFor (abilities cards used))
            seating i (\s -> Foldable.foldl' (flip (noting cards used)) (turnDown used s) made)
            noteDrafted cards i card (List.delete used earlier)
          _ -> pure ()

-- | Removes a card just drafted from the draft, for a face-up card a seat uses
-- to.
removing :: Cards -> Int -> PrintingIdentity.PrintingIdentity -> [PrintingIdentity.PrintingIdentity] -> Step ()
removing cards i card earlier = do
  let isRemoval ability = ability == DraftAbility.RemoveFaceDown || ability == DraftAbility.RemoveFaceUp
      usable = using cards isRemoval earlier
  Monad.unless (Foldable.null usable) $ do
    answer <- asking' cards i (MkRemove card) (fmap MkUse usable <> [MkGoOn])
    case answer of
      MkUse used -> do
        let shown = Foldable.elem DraftAbility.RemoveFaceUp (abilities cards used)
            note = if shown then maybe (DraftNote.Number 1) (DraftNote.Engine.removed . Printing.card . snd) (Map.lookup card cards) else DraftNote.Number 1
            -- The copy just drafted is the last.
            without = reverse . List.delete card . reverse
            dropFaceUp s = if Foldable.elem DraftAbility.FaceUp (abilities cards card) then s {faceUp = reverse (drop 1 (reverse (faceUp s)))} else s
        seating i (\s -> noting cards used note (dropFaceUp s {picks = without (picks s), removed = removed s <> [card]}))
      _ -> pure ()

-- | Every pack passed on: to the next seat, or its last card to a drafter of a
-- card that takes them ('TakeLastCards').
--
-- A pack every seat has passed undrafted, or its one taker passes to itself so,
-- leaves the draft: nobody left can draft from it.
passing :: Cards -> Step ()
passing cards = do
  draft <- State.gets now
  let many = Foldable.length (seats draft)
      takers :: [Int]
      takers = fmap fst (filter (not . Foldable.null . using cards (== DraftAbility.TakeLastCards) . picks . snd) (zip [0 ..] (seats draft)))
      bound (i, seat) = case pack seat of
        [] -> pure Nothing
        held -> do
          to <- case held of
            [_] | not (Foldable.null takers) -> if Foldable.elem i takers then pure i else lastTo i
            _ -> pure (beside (direction draft) many i)
          let went = undrafted (origin seat)
              stuck = went >= many || (to == i && went > 0)
          pure (if stuck then Nothing else Just (to, (held, (origin seat) {passedBy = Just i})))
      lastTo i = case takers of
        [only] -> pure only
        _ -> do
          answer <- asking' cards i MkLastCard (fmap (MkSeatOf Nothing) takers)
          pure (case answer of MkSeatOf _ j -> j; _ -> i)
  sent <- fmap Maybe.catMaybes (traverse bound (zip [0 ..] (seats draft)))
  changing $ \d ->
    d
      { seats =
          zipWith
            ( \i seat -> case waiting seat <> fmap snd (filter ((== i) . fst) sent) of
                [] -> seat {pack = [], origin = fresh, waiting = []}
                (held, from) : rest -> seat {pack = held, origin = from, waiting = rest}
            )
            [0 ..]
            (seats d)
      }

-- | "Immediately after the draft": each seat with a card that lets it exchange
-- one, in a random order.
exchanging :: Cards -> Step ()
exchanging cards = do
  draft <- State.gets now
  let trading (i, seat) = fmap (const i) (filter (Foldable.elem DraftAbility.Exchange . abilities cards) (picks seat))
  order <- chance (Generator.shuffle (Foldable.concatMap trading (zip [0 ..] (seats draft))))
  Foldable.for_ order (exchange cards)

-- | One seat reveals a card, every other may offer one for it, and it may take
-- one.
exchange :: Cards -> Int -> Step ()
exchange cards i = do
  seat <- seatAt i
  many <- State.gets (Foldable.length . seats . now)
  revealed <- asking' cards i MkReveal (fmap MkCard (ListUtils.nubOrd (picks seat)) <> [MkGoOn])
  Foldable.for_ (cardOf revealed) $ \card -> do
    offers <- Traversable.for (filter (/= i) [0 .. many - 1]) $ \j -> do
      other <- seatAt j
      fmap (fmap (MkOffered j) . cardOf) (asking' cards j (MkOffer i card) (fmap MkCard (ListUtils.nubOrd (picks other)) <> [MkGoOn]))
    accepted <- asking' cards i (MkAccept card) (Maybe.catMaybes offers <> [MkGoOn])
    case accepted of
      MkOffered j other -> do
        giver <- seatAt i
        taker <- seatAt j
        seating i (receiving cards other taker . giving card)
        seating j (receiving cards card giver . giving other)
      _ -> pure ()

-- | A seat without one copy of a card.
giving :: PrintingIdentity.PrintingIdentity -> Seat -> Seat
giving card seat = seat {picks = List.delete card (picks seat)}

-- | A seat with a card another gave it, and everything the other noted for
-- cards of its name (Deal Broker's 2014-05-29 rulings).
receiving :: Cards -> PrintingIdentity.PrintingIdentity -> Seat -> Seat -> Seat
receiving cards card from seat =
  seat
    { picks = picks seat <> [card],
      notes = Map.unionWith (<>) (notes seat) (Map.restrictKeys (notes from) (Set.singleton (nameOf cards card)))
    }

-- | The cards of a draft by their printings, each with its rating.
type Cards = Map.Map PrintingIdentity.PrintingIdentity (Integer, Printing.Printing)

-- | These printings' cards, rated by their rarity in a set's boosters. Without
-- those the registry has no card for.
known :: (Monad m) => Registry.Registry m -> Booster.Booster -> [PrintingIdentity.PrintingIdentity] -> m (Either InvalidCorpus.InvalidCorpus Cards)
known registry booster identities =
  let entry printing = fmap (\identity -> (identity, Limited.rated (Limited.rarityIn booster) printing)) (Printing.identity printing)
   in fmap (fmap (Map.fromList . Maybe.mapMaybe entry . Map.keys . fst)) (Limited.pool registry identities)

-- | The card a bot picks from the pack in front of it, by its own picks alone
-- (CR 905.1c): the one worth the most to it ('worth'), then by
-- 'Limited.place'. A card not known is its last choice.
choice :: Cards -> [PrintingIdentity.PrintingIdentity] -> [PrintingIdentity.PrintingIdentity] -> Maybe PrintingIdentity.PrintingIdentity
choice cards front held =
  let two = colors cards held
      number = Foldable.length held + 1
      order identity = fmap (\card -> (Ord.Down (worth number two card), Limited.place card)) (Map.lookup identity cards)
      -- Nothing sorts first, so by its absence before by itself.
      sorted = NonEmpty.sortWith (\identity -> let placed = order identity in (Maybe.isNothing placed, placed))
   in NonEmpty.head . sorted <$> NonEmpty.nonEmpty front

-- | The two colours of a bot's picks: those whose cards' ratings add up to the
-- most, and then with the most cards.
colors :: Cards -> [PrintingIdentity.PrintingIdentity] -> Set.Set Color.Color
colors cards held =
  let ofCard (rating, printing) = Map.fromSet (const (rating, 1 :: Int)) (CardColors.cardColors (Printing.card printing))
      add (a, m) (b, n) = (a + b, m + n)
      sums = Map.unionsWith add (Map.fromSet (const (0, 0)) CardColors.every : fmap ofCard (Maybe.mapMaybe (\identity -> Map.lookup identity cards) held))
   in -- Of colours as good, the earlier of the five.
      Set.fromList (fmap fst (take 2 (List.sortOn (Ord.Down . snd) (Map.toList sums))))

-- | What a rated card is worth to a bot of these colours at this pick, from 1:
-- its rating, and 'bonus' for one it can cast, half that for a colourless one.
worth :: Int -> Set.Set Color.Color -> (Integer, Printing.Printing) -> Rational
worth number two (rating, printing) =
  let card = Printing.card printing
   in toRational rating
        + if Foldable.null (CardColors.castableFaces two card)
          then 0
          else (if Set.null (CardColors.cardColors card) then bonus number / 2 else bonus number)

-- | What a card of a bot's colours is worth to it above its rating: nothing
-- for its first four picks, then 1 at the fifth, rising evenly to 4 at the
-- fifteenth and after.
bonus :: Int -> Rational
bonus number
  | number < 5 = 0
  | otherwise = 1 + 3 * toRational (min 10 (number - 5)) / 10

codec :: Codec.Codec Draft
codec =
  Fields.object $
    MkDraft
      <$> Fields.required "seats" (Common.list seatCodec) seats
      <*> Fields.defaulted "pickNumber" 1 index pickNumber
      <*> Fields.defaulted "spare" [] (Common.list printings) spare
      <*> Fields.defaulted "key" unseeded keyCodec key
      <*> Fields.defaulted "answers" [] (Common.list index) answers
      <*> Fields.defaulted "over" False Common.boolean over

-- | A place, or a count, from 0.
index :: Codec.Codec Int
index = reading "not a place" Common.natural Natural.toInt Int.toNaturalSaturating

-- | A key, by its hexadecimal digits.
keyCodec :: Codec.Codec Key.Type.Key
keyCodec = reading "not a seed" Common.text Key.fromHex Key.toHex

-- | Another codec's values read as these, or refused for this reason.
reading :: String -> Codec.Codec b -> (b -> Maybe a) -> (a -> b) -> Codec.Codec a
reading refusal other from to =
  Codec.MkCodec
    { Codec.encode = Codec.encode other . to,
      Codec.decode = Codec.decode other Monad.>=> maybe (Left (Text.pack refusal)) Right . from,
      Codec.schema = Codec.schema other
    }

printings :: Codec.Codec [PrintingIdentity.PrintingIdentity]
printings = Common.list Codec.PrintingIdentity.codec

seatCodec :: Codec.Codec Seat
seatCodec =
  Fields.object $
    MkSeat
      <$> Fields.required "pack" printings pack
      <*> Fields.defaulted "origin" fresh originCodec origin
      <*> Fields.defaulted "waiting" [] (Common.list (Common.tuple printings originCodec)) waiting
      <*> Fields.required "unopened" (Common.list printings) unopened
      <*> Fields.required "picks" printings picks
      <*> Fields.defaulted "faceUp" [] (Common.list (Common.tuple Codec.PrintingIdentity.codec Common.natural)) faceUp
      <*> Fields.defaulted "removed" [] printings removed
      <*> Fields.defaulted "notes" Map.empty notesCodec notes
      <*> Fields.defaulted "drafted" 0 Common.natural drafted
      <*> Fields.defaulted "sittingOut" False Common.boolean sittingOut
      <*> Fields.defaulted "skips" 0 Common.natural skips
      <*> Fields.defaulted "nextNoted" [] (Common.list Codec.CardName.codec) nextNoted
      <*> Fields.defaulted "lookers" [] (Common.list (Common.tuple index Codec.PrintingIdentity.codec)) lookers

notesCodec :: Codec.Codec (Map.Map CardName.CardName (Seq.Seq DraftNote.DraftNote))
notesCodec = Common.keyedList (Common.keyValue Codec.CardName.codec (Common.seq Codec.DraftNote.codec))

originCodec :: Codec.Codec Origin
originCodec =
  Fields.object $
    MkOrigin
      <$> Fields.defaulted "passedBy" Nothing (Common.maybe index) passedBy
      <*> Fields.defaulted "watchers" [] (Common.list (Common.tuple index Codec.PrintingIdentity.codec)) watchers
      <*> Fields.defaulted "undrafted" 0 index undrafted
