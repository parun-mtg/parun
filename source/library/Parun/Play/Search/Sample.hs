{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}

-- | What the search bot (Parun.Play.Search) deals for the cards its seat cannot
-- see: the priors over them, what a seat remembers of the cards it has seen,
-- and a world sampled from both.
module Parun.Play.Search.Sample where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Conspiracy as Conspiracy
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Choice as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Game as Engine.Game
import qualified Parun.Engine.Limit as Limit
import qualified Parun.Engine.Visibility as Visibility
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Generator as Generator
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActiveReplacement as ActiveReplacement
import qualified Parun.Types.AnnouncedChoice as AnnouncedChoice
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardIdentity as CardIdentity
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChoseSecretly as ChoseSecretly
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.ChosenSubtype as ChosenSubtype
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.DraftNote as DraftNote
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Generator as Generator.Type
import qualified Parun.Types.History as History
import qualified Parun.Types.Limits as Limits
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Observer as Observer
import qualified Parun.Types.PastTurn as PastTurn
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.SecretChoice as SecretChoice
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Types.Visibility as Visibility.Type
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- | How a viewer deals an owner's unseen cards in a world it samples: given
-- what the viewer remembers, the viewer, the world so far and the owner, the
-- world with every printing the deal names interned and the contents to deal
-- onto that owner's 'unseen' objects, in their order, any object past the
-- last keeping its own; and the conspiracies with a hidden agenda (CR 315.2) and
-- the commanders any owner may have face down, Nothing where each owner's list
-- is known.
data Prior = MkPrior (forall m. (Monad m) => Memory -> PlayerId.PlayerId -> GameState.GameState -> PlayerId.PlayerId -> State.StateT Generator.Type.Generator m (GameState.GameState, [Contents])) (Maybe ([Printing.Printing], [Printing.Printing]))

-- | What a card object is, apart from where it sits: the card behind it and
-- its identity (CR 108.3).
type Contents = (Source.Source, Maybe CardIdentity.CardIdentity)

-- | The known deck list: an owner's unseen objects hold exactly their list
-- less every card the viewer has seen, so dealing their own contents anew,
-- shuffled, is dealing from that remainder. It assumes each list is known.
known :: Prior
known =
  let deal :: (Monad m) => Memory -> PlayerId.PlayerId -> GameState.GameState -> PlayerId.PlayerId -> State.StateT Generator.Type.Generator m (GameState.GameState, [Contents])
      deal memory viewer gs owner =
        fmap ((,) gs) . Generator.shuffle $
          do
            oid <- unseen memory viewer gs owner
            object <- Foldable.toList (Engine.Game.lookupObject oid gs)
            pure (Object.source object, Object.identity object)
   in MkPrior deal Nothing

-- | A meta's decks, each with its share, for lists not known: the viewer's
-- own cards dealt as 'known' deals them, and each other owner's from one deck
-- drawn by its 'posterior' given what the viewer 'seen' of theirs, less those
-- cards, with the 'loose' ones, shuffled, and once that runs short from
-- the whole deck shuffled. `concealed` are the cards that may lie face down in a
-- command zone: conspiracies with a hidden agenda, which no meta's deck says it
-- plays, and commanders.
inferred :: [Printing.Printing] -> NonEmpty.NonEmpty (Natural.Type.Natural, Deck.Deck) -> Prior
inferred concealed meta =
  let deal :: (Monad m) => Memory -> PlayerId.PlayerId -> GameState.GameState -> PlayerId.PlayerId -> State.StateT Generator.Type.Generator m (GameState.GameState, [Contents])
      deal memory viewer gs owner =
        let MkPrior ownList _ = known
            shown = seen memory viewer gs owner
            dealtOnto = unseen memory viewer gs owner
            loosened = Map.findWithDefault Map.empty owner (loose memory)
         in if owner == viewer
              then ownList memory viewer gs owner
              else do
                deck <- Generator.weighted (posterior meta shown)
                rest <- Generator.shuffle (spread (remainder (Deck.cards deck) shown) <> spread loosened)
                whole <- Generator.shuffle (spread (Deck.cards deck))
                pure (dealtAs gs (zip dealtOnto (rest <> foldMap (NonEmpty.toList . NonEmpty.cycle) (NonEmpty.nonEmpty whole))))
   in MkPrior deal (Just (List.partition (Maybe.isJust . agendaNames) concealed))

-- | A format's pool, for lists not known and no meta to infer them from, each
-- candidate a printing in it or Nothing for one not: the viewer's own cards
-- dealt as 'known' deals them, and each other owner's the 'loose' ones,
-- shuffled, then each a printing of the pool drawn evenly and independently,
-- blind to what they showed and to any copy limit. A candidate drawn that is
-- not one is drawn again, so a candidate is read only once drawn. Nothing
-- when no candidate is a printing. `concealed` are as 'inferred' has them.
pooled :: [Printing.Printing] -> Seq.Seq (Maybe Printing.Printing) -> Maybe Prior
pooled concealed candidates =
  let draw :: (Monad m) => State.StateT Generator.Type.Generator m Printing.Printing
      draw = Generator.between 0 (Natural.length candidates - 1) >>= maybe draw pure . Seq.index candidates . Natural.toIntSaturating
      deal :: (Monad m) => Memory -> PlayerId.PlayerId -> GameState.GameState -> PlayerId.PlayerId -> State.StateT Generator.Type.Generator m (GameState.GameState, [Contents])
      deal memory viewer gs owner =
        let MkPrior ownList _ = known
            dealtOnto = unseen memory viewer gs owner
         in if owner == viewer
              then ownList memory viewer gs owner
              else do
                rest <- Generator.shuffle (spread (Map.findWithDefault Map.empty owner (loose memory)))
                drawn <- Monad.replicateM (Foldable.length dealtOnto - Foldable.length rest) draw
                pure (dealtAs gs (zip dealtOnto (rest <> drawn)))
   in if Foldable.any Maybe.isJust candidates then Just (MkPrior deal (Just (List.partition (Maybe.isJust . agendaNames) concealed))) else Nothing

-- | The world with each printing dealt interned, and the contents to deal
-- onto each object, its identity kept.
dealtAs :: GameState.GameState -> [(ObjectId.ObjectId, Printing.Printing)] -> (GameState.GameState, [Contents])
dealtAs gs dealt =
  let (world, ids) = Foldable.foldl' (\(w, acc) printing -> let (pid, w') = Engine.Game.intern printing w in (w', Map.insert printing pid acc)) (gs, Map.empty) (ListUtils.nubOrd (fmap snd dealt))
      identityOf oid = Object.identity =<< Engine.Game.lookupObject oid gs
   in ( world,
        do
          (oid, printing) <- dealt
          pid <- Foldable.toList (Map.lookup printing ids)
          pure (Source.OfCard pid, identityOf oid)
      )

-- | Each printing as many times as its count.
spread :: Map.Map Printing.Printing Natural.Type.Natural -> [Printing.Printing]
spread = foldMap (\(printing, n) -> List.genericReplicate n printing) . Map.toList

-- | The cards of `owner`'s that `viewer` sees now, by printing, with those it
-- remembers in their hand or library: the cards in the game outside the
-- command zone (CR 408.1), which holds what a player brings beside their
-- deck's cards (Deck).
seen :: Memory -> PlayerId.PlayerId -> GameState.GameState -> PlayerId.PlayerId -> Map.Map Printing.Printing Natural.Type.Natural
seen memory viewer gs owner =
  Map.unionsWith
    (+)
    [ Map.fromListWith
        (+)
        ( do
            (oid, object) <- Map.toList (GameState.objects gs)
            Monad.guard (Object.owner object == owner)
            Monad.guard (maybe False (/= Zone.Command) (Engine.Game.zoneOf oid gs))
            Monad.guard (Visibility.sees (Viewpoint.Seat viewer) oid gs == Visibility.Type.Visible)
            printing <- Foldable.toList (printingOf object gs)
            pure (printing, 1)
        ),
      Map.fromListWith
        (+)
        ( do
            oid <- pinned memory viewer gs owner
            (_, _, printing) <- Foldable.toList (Map.lookup oid (remembered memory))
            pure (printing, 1)
        ),
      Map.findWithDefault Map.empty owner (loose memory)
    ]

-- | These cards by which card they are, whichever printing of it each is: a
-- deck the viewer imagines need not name the printings it met.
byCard :: Map.Map Printing.Printing Natural.Type.Natural -> Map.Map Printing.Printing Natural.Type.Natural
byCard = Map.mapKeysWith (+) anyPrinting

-- | The card with nothing of which printing of it this is.
anyPrinting :: Printing.Printing -> Printing.Printing
anyPrinting printing = printing {Printing.identity = Nothing, Printing.facts = Nothing}

-- | A deck's cards less those shown, each the very printing where the deck
-- has it, else another of the same card.
remainder :: Map.Map Printing.Printing Natural.Type.Natural -> Map.Map Printing.Printing Natural.Type.Natural -> Map.Map Printing.Printing Natural.Type.Natural
remainder cards shown =
  let minus :: Map.Map Printing.Printing Natural.Type.Natural -> Map.Map Printing.Printing Natural.Type.Natural -> Map.Map Printing.Printing Natural.Type.Natural
      minus = Map.differenceWith (\k s -> if k > s then Just (k - s) else Nothing)
      take' (left, owed) printing n =
        let key = anyPrinting printing
            taken = min n (Map.findWithDefault 0 key owed)
         in (minus left (Map.singleton printing taken), Map.adjust (\n' -> Natural.minusSaturating n' taken) key owed)
      rest = minus cards shown
   in fst (Map.foldlWithKey' take' (rest, byCard (minus shown cards)) rest)

-- | The printing behind a card object.
printingOf :: Object.Object -> GameState.GameState -> Maybe Printing.Printing
printingOf object gs = case Object.source object of
  Source.OfCard pid -> Engine.Game.printingOf pid gs
  _ -> Nothing

-- | Each deck of a meta weighed by its share times the chance a hand of its
-- cards the size of those seen is exactly them (multivariate hypergeometric),
-- normalised; by its share alone when no deck holds them all, and evenly when
-- no share is positive.
posterior :: NonEmpty.NonEmpty (Natural.Type.Natural, Deck.Deck) -> Map.Map Printing.Printing Natural.Type.Natural -> NonEmpty.NonEmpty (Rational, Deck.Deck)
posterior meta shown =
  let choose :: Natural.Type.Natural -> Natural.Type.Natural -> Rational
      choose n k = if k > n then 0 else toRational (div (Foldable.product [n - k + 1 .. n]) (Foldable.product [1 .. k]))
      likelihood deck =
        let ways = choose (Foldable.sum (Deck.cards deck)) (Foldable.sum shown)
            listed = byCard (Deck.cards deck)
         in if ways == 0 then 0 else Foldable.product (fmap (\(printing, k) -> choose (Map.findWithDefault 0 printing listed) k) (Map.toList (byCard shown))) / ways
      normalised weights =
        let total = Foldable.sum (fmap fst weights)
         in if total == 0 then Nothing else Just (fmap (Bifunctor.first (/ total)) weights)
      evenly = fmap (\(_, deck) -> (1 / toRational (Foldable.length meta), deck)) meta
   in Maybe.fromMaybe evenly (Foldable.asum [normalised (fmap (\(share, deck) -> (toRational share * likelihood deck, deck)) meta), normalised (fmap (Bifunctor.first toRational) meta)])

-- | CR 400.2: the objects in `owner`'s hand and library `viewer` may not see,
-- in hand-then-library order, then `owner`'s cards face down on the stack, on
-- the battlefield (CR 708.5) and in exile (CR 406.3) it may not look at.
hidden :: PlayerId.PlayerId -> GameState.GameState -> PlayerId.PlayerId -> [ObjectId.ObjectId]
hidden viewer gs owner =
  let unseeable oid = Visibility.sees (Viewpoint.Seat viewer) oid gs /= Visibility.Type.Visible
      faceDown = do
        (oid, object) <- Map.toList (GameState.objects gs)
        Monad.guard (Object.exiledFaceDown object || Facing.isFaceDown (Object.facing object))
        Monad.guard (Object.owner object == owner && Maybe.isJust (printingOf object gs))
        Monad.guard (Foldable.elem (Engine.Game.zoneOf oid gs) (fmap Just [Zone.Stack, Zone.Battlefield, Zone.Exile]))
        pure oid
   in filter unseeable (Foldable.toList (Map.findWithDefault mempty owner (GameState.hand gs)) <> Foldable.toList (Map.findWithDefault mempty owner (GameState.library gs)) <> faceDown)

-- | The 'hidden' objects of `owner`'s that `viewer` does not remember, which
-- a world deals anew.
unseen :: Memory -> PlayerId.PlayerId -> GameState.GameState -> PlayerId.PlayerId -> [ObjectId.ObjectId]
unseen memory viewer gs owner = filter (\x -> Map.notMember x (remembered memory)) (hidden viewer gs owner)

-- | Whether `viewer` remembers the top card of their own library (CR 121.1), as
-- they do one they see ('remember').
topSeen :: Memory -> PlayerId.PlayerId -> GameState.GameState -> Visibility.Type.Visibility
topSeen memory viewer gs = case Engine.Game.topOf Zone.Library viewer gs of
  Just top | Map.member top (remembered memory) -> Visibility.Type.Visible
  _ -> Visibility.Type.Obscured

-- | The 'hidden' objects of `owner`'s that `viewer` remembers, which keep
-- what they hold in every world.
pinned :: Memory -> PlayerId.PlayerId -> GameState.GameState -> PlayerId.PlayerId -> [ObjectId.ObjectId]
pinned memory viewer gs owner = filter (\x -> Map.member x (remembered memory)) (hidden viewer gs owner)

-- | What a viewer remembers of the cards it has seen, as of the first
-- `logged` entries of the game's whole log ('logOf').
data Memory = MkMemory
  { -- | Each card object it knows, with its owner, its zone and its printing.
    remembered :: Map.Map ObjectId.ObjectId (PlayerId.PlayerId, Zone.Zone, Printing.Printing),
    -- | By owner, the printings it knows among that owner's hand and library
    -- without knowing which object holds them (CR 701.24a).
    loose :: Map.Map PlayerId.PlayerId (Map.Map Printing.Printing Natural.Type.Natural),
    -- | How many entries of the whole log it has read.
    logged :: Int,
    -- | The last of them.
    lastRead :: Maybe LoggedEvent.LoggedEvent
  }
  deriving (Eq, Show)

-- | Remembering nothing, the log unread.
blank :: Memory
blank = MkMemory {remembered = Map.empty, loose = Map.empty, logged = 0, lastRead = Nothing}

-- | The game's whole log, oldest first: every finished turn's
-- (History.pastTurns), then this one's.
logOf :: GameState.GameState -> Seq.Seq LoggedEvent.LoggedEvent
logOf gs = foldMap PastTurn.events (History.pastTurns (GameState.history gs)) <> TurnRegisters.events (GameState.turn gs)

-- | `memory` brought up to `gs` for `viewer`, reading the log past what it
-- read, or all of it from 'blank' once the log no longer extends what it read
-- (a restart, a subgame, a rollback). Each move of a card remembered, or seen
-- (Visibility.witnessed), remembers the object it became; each shuffle
-- loosens the cards remembered in the shuffled library; then every card
-- `viewer` sees is remembered, and a card remembered last in a hand or
-- library that is gone is loosened. A card newly seen in a hand or library,
-- or leaving one, takes one of its printing off its owner's loose ones, as it
-- may be that one, so none counts twice. Parun.SearchSampleSpec's bounce and
-- shuffle cases are the proof.
remember :: PlayerId.PlayerId -> GameState.GameState -> Memory -> Memory
remember viewer gs memory =
  let whole = logOf gs
   in if logged memory > 0 && Seq.lookup (logged memory - 1) whole /= lastRead memory
        then remember viewer gs blank
        else
          let unread = Seq.drop (logged memory) whole
              witnessed entry = Visibility.witnessed (Viewpoint.Seat viewer) entry == Visibility.Type.Visible
              reading m entry = case LoggedEvent.event entry of
                GameEvent.Moved moved -> follow (witnessed entry) (Moved.change moved) m
                GameEvent.PlayerActed acted | PlayerActed.action acted == PlayerAction.Shuffle -> shuffled (PlayerActed.player acted) m
                event
                  | witnessed entry,
                    Just oid <- Event.shownCard event,
                    Map.notMember oid (remembered m),
                    Just object <- Engine.Game.lookupObject oid gs,
                    Just printing <- printingOf object gs ->
                      (if Engine.Game.isHiddenZone (Object.zone object) then unloose (Object.owner object) printing else id)
                        m {remembered = Map.insert oid (Object.owner object, Object.zone object, printing) (remembered m)}
                _ -> m
              follow sawIt change m =
                let arrived = ZoneChange.object change
                    to = ZoneChange.to change
                 in case Map.lookup (ZoneChange.departed change) (remembered m) of
                      Just (owner, _, printing) -> m {remembered = Map.insert arrived (owner, to, printing) (Map.delete (ZoneChange.departed change) (remembered m))}
                      Nothing
                        | sawIt,
                          Just object <- Engine.Game.lookupObject arrived gs,
                          Just printing <- printingOf object gs ->
                            (if Engine.Game.isHiddenZone (ZoneChange.from change) then unloose (Object.owner object) printing else id)
                              m {remembered = Map.insert arrived (Object.owner object, to, printing) (remembered m)}
                      Nothing -> m
              shuffled pid m =
                let (mixed, kept) = Map.partition (\(owner, zone, _) -> owner == pid && zone == Zone.Library) (remembered m)
                 in Foldable.foldl' (\m' (owner, _, printing) -> loosen owner printing m') m {remembered = kept} mixed
              loosen owner printing m = m {loose = Map.insertWith (Map.unionWith (+)) owner (Map.singleton printing 1) (loose m)}
              unloose owner printing m = m {loose = Map.update (\counts -> let less = Map.update (\n -> if n > 1 then Just (n - 1) else Nothing) printing counts in if Map.null less then Nothing else Just less) owner (loose m)}
              followed = Foldable.foldl' reading memory unread
              (present, gone) = Map.partitionWithKey (\oid _ -> Map.member oid (GameState.objects gs)) (remembered followed)
              loosened = Foldable.foldl' (\m (owner, zone, printing) -> if Engine.Game.isHiddenZone zone then loosen owner printing m else m) followed {remembered = present} gone
              sighted =
                do
                  (oid, object) <- Map.toList (GameState.objects gs)
                  Monad.guard (Maybe.isJust (Engine.Game.zoneOf oid gs))
                  Monad.guard (Visibility.sees (Viewpoint.Seat viewer) oid gs == Visibility.Type.Visible)
                  printing <- Foldable.toList (printingOf object gs)
                  pure (oid, (Object.owner object, Object.zone object, printing))
              newly = do
                (oid, (owner, zone, printing)) <- sighted
                Monad.guard (Map.notMember oid present)
                Monad.guard (Engine.Game.isHiddenZone zone)
                pure (owner, printing)
              unloosened = Foldable.foldl' (\m (owner, printing) -> unloose owner printing m) loosened newly
           in unloosened {remembered = Map.union (Map.fromList sighted) present, logged = Seq.length whole, lastRead = Seq.lookup (Seq.length whole - 1) whole}

-- | Brings each player's memory up to the game as each prompt is asked
-- ('remember'), through `keep`, which is given the memories before, a player
-- with none starting 'blank'.
remembering :: (Monad m) => ((Map.Map PlayerId.PlayerId Memory -> Map.Map PlayerId.PlayerId Memory) -> m ()) -> Observer.Observer (Game.Play m)
remembering keep =
  Observer.MkObserver
    { Observer.before = \asked ->
        let gs = Asked.game asked
         in Game.underneath (keep (\memories -> let brought = Map.fromList (fmap (\pid -> (pid, remember pid gs (Map.findWithDefault blank pid memories))) (Map.keys (GameState.players gs))) in Foldable.foldr seq brought brought)),
      Observer.after = \_ _ -> pure ()
    }

-- | A world `viewer` cannot tell from `gs`: each owner's unseen objects dealt
-- the prior's contents, one each, every id staying where it is, their face-down
-- conspiracies ('agendasDealt'), secret commanders ('commandersDealt') and
-- secret choices ('secretsDealt', 'listsDealt', 'marksDealt') dealt anew, and
-- each ability on the stack it is not shown ('blanked') doing nothing. Following
-- Magarena's showRandomizedHiddenCards (docs/prior-art-lessons.md, 10.3).
-- Parun.SearchSampleSpec proves the viewer's view is unchanged.
sample :: (Monad m) => Prior -> Memory -> PlayerId.PlayerId -> GameState.GameState -> State.StateT Generator.Type.Generator m GameState.GameState
sample (MkPrior prior concealed) memory viewer gs =
  Foldable.foldlM
    ( \world owner -> do
        (dealing, dealt) <- prior memory viewer world owner
        agendasDealt (fmap fst concealed) memory viewer (holding (zip (unseen memory viewer world owner) dealt) dealing) owner
          >>= \world' -> commandersDealt (fmap snd concealed) memory viewer world' owner
    )
    -- CR 733.2a: a playout proposes no shortcut, so none is looked for.
    (blanked viewer (Limit.under ((MatchScope.limits (GameState.match gs)) {Limits.repeats = 0}) gs))
    (Map.keys (GameState.players gs))
    >>= secretsDealt viewer
    >>= listsDealt viewer
    >>= marksDealt viewer

-- | The game with each of these objects holding these contents.
holding :: [(ObjectId.ObjectId, Contents)] -> GameState.GameState -> GameState.GameState
holding dealt gs = gs {GameState.objects = Foldable.foldl' (\objects (oid, contents) -> Map.adjust (\target -> target {Object.source = fst contents, Object.identity = snd contents}) oid objects) (GameState.objects gs) dealt}

-- | `owner`'s cards face down in the command zone in this way that `viewer` may
-- not look at and does not remember.
concealedFrom :: (ObjectId.ObjectId -> GameState.GameState -> Bool) -> Memory -> PlayerId.PlayerId -> GameState.GameState -> PlayerId.PlayerId -> [ObjectId.ObjectId]
concealedFrom way memory viewer gs owner =
  filter
    (\oid -> way oid gs && Map.notMember oid (remembered memory) && Visibility.sees (Viewpoint.Seat viewer) oid gs /= Visibility.Type.Visible)
    (Engine.Game.zoneMembers Zone.Command owner gs)

-- | The world with `owner`'s secret commanders dealt anew, each still their
-- commander: each one of `commanders`, evenly, or with Nothing their own
-- shuffled.
commandersDealt :: (Monad m) => Maybe [Printing.Printing] -> Memory -> PlayerId.PlayerId -> GameState.GameState -> PlayerId.PlayerId -> State.StateT Generator.Type.Generator m GameState.GameState
commandersDealt commanders memory viewer gs owner = case concealedFrom Commander.isSecret memory viewer gs owner of
  [] -> pure gs
  oids -> do
    let own = Maybe.mapMaybe (\oid -> fmap (\object -> (Object.source object, Object.identity object)) (Engine.Game.lookupObject oid gs)) oids
    case commanders >>= NonEmpty.nonEmpty of
      Nothing -> fmap (\contents -> holding (zip oids contents) gs) (Generator.shuffle own)
      Just candidates -> do
        dealt <- traverse (const (Generator.pick candidates)) oids
        let (dealing, contents) = dealtAs gs (zip oids dealt)
        pure (holding (zip oids contents) dealing)

-- | The world with `owner`'s face-down conspiracies (CR 315.7) dealt anew:
-- each one of `conspiracies`, evenly, or with Nothing their own, shuffled with
-- those with a hidden agenda left in their sideboard (CR 315.2); and each naming
-- nonland cards drawn from the owner's in that world, none twice (CR 702.106f).
agendasDealt :: (Monad m) => Maybe [Printing.Printing] -> Memory -> PlayerId.PlayerId -> GameState.GameState -> PlayerId.PlayerId -> State.StateT Generator.Type.Generator m GameState.GameState
agendasDealt conspiracies memory viewer gs owner = case concealedFrom Conspiracy.isFaceDownConspiracy memory viewer gs owner of
  [] -> pure gs
  oids -> do
    let own = Maybe.mapMaybe (\oid -> Engine.Game.lookupObject oid gs >>= \object -> printingOf object gs) oids
        benched = do
          (pid, n) <- Map.toList (Conspiracy.inSideboard owner gs)
          printing <- filter (Maybe.isJust . agendaNames) (Foldable.toList (Engine.Game.printingOf pid gs))
          List.genericReplicate n printing
        names = ListUtils.nubOrd $ do
          (oid, object) <- Map.toList (GameState.objects gs)
          Monad.guard (Object.owner object == owner && maybe False (/= Zone.Command) (Engine.Game.zoneOf oid gs))
          printing <- Foldable.toList (printingOf object gs)
          let face = faceOf printing
          Monad.guard (Set.notMember CardType.Land (TypeLine.types (Face.typeLine face)))
          Set.toList (Card.combinedNames (Printing.card printing))
        naming world (oid, printing) = do
          chosen <- List.genericTake (Maybe.fromMaybe 0 (agendaNames printing)) <$> Generator.shuffle names
          pure (Engine.Game.recordChoice Chosen.Names (Engine.Game.acquisitionOf oid world) (const (Just (Map.singleton owner (Set.fromList chosen)))) oid world)
    dealt <- case conspiracies of
      Nothing -> Generator.shuffle (own <> benched)
      Just candidates -> maybe (pure own) (\some -> traverse (const (Generator.pick some)) oids) (NonEmpty.nonEmpty candidates)
    let (dealing, contents) = dealtAs gs (zip oids dealt)
    Foldable.foldlM naming (holding (zip oids contents) dealing) (zip oids dealt)

-- | A card's front face as it is off the stack.
faceOf :: Printing.Printing -> Face.Face Card.Type.Card
faceOf = Engine.Game.resolveFaceFor Nothing . Printing.card

-- | CR 702.106a, 702.106f: how many names a printing's hidden agenda chooses.
agendaNames :: Printing.Printing -> Maybe Natural.Type.Natural
agendaNames = Conspiracy.agendaNames . Face.keywords . faceOf

-- | The game with each secret choice (A Killer Among Us) `viewer` neither was
-- told nor is privy to now (CR 724.4) made anew, evenly among those that were on
-- offer (ChoseSecretly.among).
secretsDealt :: (Monad m) => PlayerId.PlayerId -> GameState.GameState -> State.StateT Generator.Type.Generator m GameState.GameState
secretsDealt viewer gs =
  let untold audience = not (Visibility.within (Viewpoint.Seat viewer) audience)
      kept = do
        (oid, object) <- Map.toList (GameState.objects gs)
        acquisition <- Map.keys (ObjectChoices.players (Object.chosen object))
        secret <- Foldable.toList (Event.secretChoiceOf acquisition oid gs)
        Monad.guard (untold (Decide.privyTo (SecretChoice.player secret) gs))
        let made entry = case LoggedEvent.event entry of
              GameEvent.ChoseSecretly chose | ChoseSecretly.choice chose == secret -> Just chose
              _ -> Nothing
        chose <- Foldable.toList (Foldable.asum (fmap made (Seq.reverse (logOf gs))))
        Monad.guard (untold (ChoseSecretly.audience chose))
        among <- Foldable.toList (NonEmpty.nonEmpty (Set.toList (ChoseSecretly.among chose)))
        pure (acquisition, oid, among)
   in Foldable.foldlM (\world (acquisition, oid, among) -> fmap (\choice -> choosing acquisition choice oid world) (Generator.pick among)) gs kept

-- | The game with each player's secret names (Player.secretNotes) `viewer` may
-- not see dealt anew, evenly among those on offer as they were written and not
-- revealed since.
listsDealt :: (Monad m) => PlayerId.PlayerId -> GameState.GameState -> State.StateT Generator.Type.Generator m GameState.GameState
listsDealt viewer gs =
  let offered pid = Set.fromList $ do
        entry <- Foldable.toList (logOf gs)
        GameEvent.ChoseSecretly chose <- [LoggedEvent.event entry]
        Monad.guard (SecretChoice.player (ChoseSecretly.choice chose) == pid)
        AnnouncedChoice.MkName name <- Set.toList (ChoseSecretly.among chose)
        pure (DraftNote.Name name)
      dealing player pid world (card, held) = do
        let public = foldMap (Set.fromList . Foldable.toList) (Map.lookup card (Player.gameNotes player))
        names <- Generator.shuffle (Set.toAscList (Set.difference (offered pid) public))
        let dealt = Seq.fromList (take (Seq.length held) names)
        pure world {GameState.players = Map.adjust (\p -> p {Player.secretNotes = Map.insert card dealt (Player.secretNotes p)}) pid (GameState.players world)}
      untold pid = not (Visibility.within (Viewpoint.Seat viewer) (Decide.privyTo pid gs))
   in Foldable.foldlM
        (\world (pid, player) -> Foldable.foldlM (dealing player pid) world (Map.toAscList (Player.secretNotes player)))
        gs
        (filter (untold . fst) (Map.toAscList (GameState.players gs)))

-- | The game with each stored replacement effect waiting on a face-down
-- permanent chosen in a secret `viewer` was not told (The Good Time Sleuth)
-- waiting on one drawn evenly from those on offer and still face down.
marksDealt :: (Monad m) => PlayerId.PlayerId -> GameState.GameState -> State.StateT Generator.Type.Generator m GameState.GameState
marksDealt viewer gs =
  let stillDown oid = Set.member oid (GameState.battlefield gs) && maybe False (Facing.isFaceDown . Object.facing) (Engine.Game.lookupObject oid gs)
      secrets = do
        entry <- Foldable.toList (logOf gs)
        GameEvent.ChoseSecretly chose <- [LoggedEvent.event entry]
        Monad.guard (not (Visibility.within (Viewpoint.Seat viewer) (Set.union (ChoseSecretly.audience chose) (Decide.privyTo (SecretChoice.player (ChoseSecretly.choice chose)) gs))))
        AnnouncedChoice.MkCard oid <- [SecretChoice.choice (ChoseSecretly.choice chose)]
        Monad.guard (stillDown oid)
        among <- Foldable.toList (NonEmpty.nonEmpty (do AnnouncedChoice.MkCard other <- Set.toAscList (ChoseSecretly.among chose); Monad.guard (stillDown other); pure other))
        pure (SecretChoice.object (ChoseSecretly.choice chose), oid, among)
      remark source oid other row
        | ActiveReplacement.source row == source = row {ActiveReplacement.slots = fmap (Set.map (\x -> if Recipient.objectOf x == Just oid then Recipient.ToObject other else x)) (ActiveReplacement.slots row)}
        | otherwise = row
      dealing world (source, oid, among) = do
        other <- Generator.pick among
        pure world {GameState.stored = (GameState.stored world) {StoredEffects.replacements = fmap (remark source oid other) (StoredEffects.replacements (GameState.stored world))}}
   in Foldable.foldlM dealing gs secrets

-- | The game with `oid`'s secret choice under `acquisition` this one, where
-- Event.secretChoiceOf reads it.
choosing :: Acquisition.Acquisition -> AnnouncedChoice.AnnouncedChoice -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
choosing acquisition choice =
  let overLast :: (a -> a) -> NonEmpty.NonEmpty a -> NonEmpty.NonEmpty a
      overLast change held = case NonEmpty.reverse held of
        latest :| earlier -> NonEmpty.reverse (change latest :| earlier)
   in case choice of
        AnnouncedChoice.MkSubtype subtype -> Engine.Game.recordChoice Chosen.Subtype acquisition (fmap (overLast (\held -> held {ChosenSubtype.subtype = subtype})))
        AnnouncedChoice.MkNumber n -> Engine.Game.recordChoice Chosen.Number acquisition (fmap (overLast (const n)))
        AnnouncedChoice.MkPlayer pid -> Engine.Game.recordChoice Chosen.Players acquisition (fmap (Map.insert (PlayerChoice.ChosenPlayer ChoiceOrdinal.First) pid))
        _ -> const id

-- | The game with the instructions of each triggered ability on the stack
-- `viewer` is not shown (Visibility.triggerAudience) taken out, its modes and
-- targets kept: what it will do is not the viewer's to foresee.
blanked :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
blanked viewer gs =
  let empty triggered =
        let ability = TriggeredAbilitySource.ability triggered
            modal = TriggeredAbility.modal ability
         in triggered {TriggeredAbilitySource.ability = ability {TriggeredAbility.modal = modal {Modal.modes = fmap (\mode -> mode {Mode.clauses = Seq.empty}) (Modal.modes modal)}}}
      blank' object = case Object.source object of
        Source.OfTrigger triggered -> object {Object.source = Source.OfTrigger (empty triggered)}
        _ -> object
      unshown = filter (\oid -> Visibility.sees (Viewpoint.Seat viewer) oid gs /= Visibility.Type.Visible) (Engine.Game.allStacks gs)
   in gs {GameState.objects = Foldable.foldl' (flip (Map.adjust blank')) (GameState.objects gs) unshown}
