{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}

-- | The search bot: Monte Carlo search over a seat's priority and combat
-- decisions, flat or by an information-set tree, in worlds dealt
-- consistently with what the seat has seen, the budget's playout policy in
-- every seat.
module Parun.Play.Search where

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
import qualified Data.Ord as Ord
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Action as Engine.Action
import qualified Parun.Engine.Activatable as Activatable
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Engine.Card
import qualified Parun.Engine.Combat as Engine.Combat
import qualified Parun.Engine.Cost as Engine.Cost
import qualified Parun.Engine.Damage as Damage
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Game as Engine.Game
import qualified Parun.Engine.Limit as Limit
import qualified Parun.Engine.Mana as Engine.Mana
import qualified Parun.Engine.ManaAbility as ManaAbility
import qualified Parun.Engine.Modal as Engine.Modal
import qualified Parun.Engine.ObjectIds as ObjectIds
import qualified Parun.Engine.PlayerEffect as Engine.PlayerEffect
import qualified Parun.Engine.Production as Production
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection.View
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Shortcut as Shortcut
import qualified Parun.Engine.Target as Target
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Engine.Visibility as Visibility
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Generator as Generator
import qualified Parun.Play.Mulligan as Mulligan
import qualified Parun.Play.Polarity as Polarity
import qualified Parun.Play.Tactics as Tactics
import qualified Parun.Registry as Registry
import qualified Parun.Types.Action as Action
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.BuybackDecision as BuybackDecision
import qualified Parun.Types.CandidateCost as CandidateCost
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardIdentity as CardIdentity
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Claim as Claim
import qualified Parun.Types.ClaimAxis as ClaimAxis
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.Combat as Combat
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Concession as Concession
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.Dividing as Dividing
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntwineDecision as EntwineDecision
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Features as Features
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Generator as Generator.Type
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.History as History
import qualified Parun.Types.InherentTriggerSource as InherentTriggerSource
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.KickerDecision as KickerDecision
import qualified Parun.Types.Limits as Limits
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.ManaOption as ManaOption
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.Observer as Observer
import qualified Parun.Types.OptionalCostSource as OptionalCostSource
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.PastActivation as PastActivation
import qualified Parun.Types.PastTurn as PastTurn
import qualified Parun.Types.PayBranch as PayBranch
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PayOffer as PayOffer
import qualified Parun.Types.PaymentDecision as PaymentDecision
import qualified Parun.Types.PaymentSubject as PaymentSubject
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Playout as Playout
import qualified Parun.Types.Polarity as Polarity.Type
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Program as Program
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Result as Result
import qualified Parun.Types.SearchBudget as SearchBudget
import qualified Parun.Types.SearchMethod as SearchMethod
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TargetCount as TargetCount
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Types.Visibility as Visibility.Type
import qualified Parun.Types.Weights as Weights
import qualified Parun.Types.XDecision as XDecision
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- | How a viewer deals an owner's unseen cards in a world it samples: given
-- what the viewer remembers, the viewer, the world so far and the owner, the
-- world with every printing the deal names interned and the contents to deal
-- onto that owner's 'unseen' objects, in their order, any object past the
-- last keeping its own.
newtype Prior = MkPrior (forall m. (Monad m) => Memory -> PlayerId.PlayerId -> GameState.GameState -> PlayerId.PlayerId -> State.StateT Generator.Type.Generator m (GameState.GameState, [Contents]))

-- | What a card object is, apart from where it sits: the card behind it and
-- its identity (CR 108.3).
type Contents = (Source.Source, Maybe CardIdentity.CardIdentity)

-- | The known deck list: an owner's unseen objects hold exactly their list
-- less every card the viewer has seen, so dealing their own contents anew,
-- shuffled, is dealing from that remainder. It assumes each list is known.
known :: Prior
known = MkPrior $ \memory viewer gs owner ->
  fmap ((,) gs) . Generator.shuffle $
    do
      oid <- unseen memory viewer gs owner
      object <- Foldable.toList (Engine.Game.lookupObject oid gs)
      pure (Object.source object, Object.identity object)

-- | A meta's decks, each with its share, for lists not known: the viewer's
-- own cards dealt as 'known' deals them, and each other owner's from one deck
-- drawn by its 'posterior' given what the viewer 'seen' of theirs, less those
-- cards, with the 'loose' ones, shuffled, and once that runs short from
-- the whole deck shuffled.
inferred :: NonEmpty.NonEmpty (Natural.Type.Natural, Deck.Deck) -> Prior
inferred meta = MkPrior $ \memory viewer gs owner ->
  let MkPrior ownList = known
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

-- | A format's pool, for lists not known and no meta to infer them from, each
-- candidate a printing in it or Nothing for one not: the viewer's own cards
-- dealt as 'known' deals them, and each other owner's the 'loose' ones,
-- shuffled, then each a printing of the pool drawn evenly and independently,
-- blind to what they showed and to any copy limit. A candidate drawn that is
-- not one is drawn again, so a candidate is read only once drawn. Nothing
-- when no candidate is a printing.
pooled :: Seq.Seq (Maybe Printing.Printing) -> Maybe Prior
pooled candidates =
  let draw :: (Monad m) => State.StateT Generator.Type.Generator m Printing.Printing
      draw = Generator.between 0 (Natural.length candidates - 1) >>= maybe draw pure . Seq.index candidates . Natural.toIntSaturating
      deal :: (Monad m) => Memory -> PlayerId.PlayerId -> GameState.GameState -> PlayerId.PlayerId -> State.StateT Generator.Type.Generator m (GameState.GameState, [Contents])
      deal memory viewer gs owner =
        let MkPrior ownList = known
            dealtOnto = unseen memory viewer gs owner
         in if owner == viewer
              then ownList memory viewer gs owner
              else do
                rest <- Generator.shuffle (spread (Map.findWithDefault Map.empty owner (loose memory)))
                drawn <- Monad.replicateM (Foldable.length dealtOnto - Foldable.length rest) draw
                pure (dealtAs gs (zip dealtOnto (rest <> drawn)))
   in if Foldable.any Maybe.isJust candidates then Just (MkPrior deal) else Nothing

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
byCard = Map.mapKeysWith (+) (\printing -> printing {Printing.identity = Nothing})

-- | A deck's cards less those shown, each the very printing where the deck
-- has it, else another of the same card.
remainder :: Map.Map Printing.Printing Natural.Type.Natural -> Map.Map Printing.Printing Natural.Type.Natural -> Map.Map Printing.Printing Natural.Type.Natural
remainder cards shown =
  let minus :: Map.Map Printing.Printing Natural.Type.Natural -> Map.Map Printing.Printing Natural.Type.Natural -> Map.Map Printing.Printing Natural.Type.Natural
      minus = Map.differenceWith (\k s -> if k > s then Just (k - s) else Nothing)
      take' (left, owed) printing n =
        let key = printing {Printing.identity = Nothing}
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
-- in hand-then-library order.
hidden :: PlayerId.PlayerId -> GameState.GameState -> PlayerId.PlayerId -> [ObjectId.ObjectId]
hidden viewer gs owner =
  let unseeable oid = Visibility.sees (Viewpoint.Seat viewer) oid gs /= Visibility.Type.Visible
   in filter unseeable (Foldable.toList (Map.findWithDefault mempty owner (GameState.hand gs)) <> Foldable.toList (Map.findWithDefault mempty owner (GameState.library gs)))

-- | The 'hidden' objects of `owner`'s that `viewer` does not remember, which
-- a world deals anew.
unseen :: Memory -> PlayerId.PlayerId -> GameState.GameState -> PlayerId.PlayerId -> [ObjectId.ObjectId]
unseen memory viewer gs owner = filter (\x -> Map.notMember x (remembered memory)) (hidden viewer gs owner)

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
-- may be that one, so none counts twice. Parun.SearchSpec's bounce and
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
-- the prior's contents, one each, every id staying where it is. Following
-- Magarena's showRandomizedHiddenCards (docs/prior-art-lessons.md, 10.3).
-- SearchSpec proves the viewer's view is unchanged.
sample :: (Monad m) => Prior -> Memory -> PlayerId.PlayerId -> GameState.GameState -> State.StateT Generator.Type.Generator m GameState.GameState
sample (MkPrior prior) memory viewer gs =
  Foldable.foldlM
    ( \world owner -> do
        (dealing, dealt) <- prior memory viewer world owner
        pure dealing {GameState.objects = Foldable.foldl' (\objects (oid, contents) -> Map.adjust (\target -> target {Object.source = fst contents, Object.identity = snd contents}) oid objects) (GameState.objects dealing) (zip (unseen memory viewer world owner) dealt)}
    )
    -- CR 733.2a: a playout proposes no shortcut, so none is looked for.
    (Limit.under ((MatchScope.limits (GameState.match gs)) {Limits.repeats = 0}) gs)
    (Map.keys (GameState.players gs))

-- | The search bot for its seat: each decision offering a choice ('searchable')
-- searched by the budget's 'SearchBudget.method' over worlds dealt by 'worlds';
-- its mulligans by 'Mulligan.policy'; every other prompt as the budget's playouts
-- answer it ('policyOf').
--
-- A priority decision searches each action beside each 'Line' of the announcements
-- it leads to; the line taken is kept in `aim` and answers those prompts where it
-- still may ('stepping'), a prompt it has no answer for searched where there
-- are up to 'broadest'. Where some action 'exposes' a creature, every action is
-- played out 'farther'.
--
-- Past its own mana sources and pool, and what a rule of thumb reads
-- (Parun.Play.Tactics), it reads the whole game only through 'sample', which
-- deals every card its seat cannot see and does not remember (`recalled`), and
-- the opponents' plays (`watched`) only through 'plausibility'.
-- Each prompt a playout answers waits on `breathe` first, letting the caller's
-- other work run, and each searched decision stops once `clock` runs out.
search :: forall m. (Monad m) => Registry.Registry m -> SearchBudget.SearchBudget -> Weights.Weights -> Prior -> Game.Play m [Watched] -> Game.Play m Memory -> Aim m -> Game.Play m () -> Clock m -> Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play m)
search registry budget weights prior watched recalled aim breathe clock = Answerer.MkAnswerer $ \asked ->
  let dealing pid gs = do
        plays <- watched
        memory <- recalled
        worlds budget prior memory plays pid gs
      best :: SearchBudget.SearchBudget -> Game.Type.Game Result.Result -> PlayerId.PlayerId -> GameState.GameState -> Game.Play m GameState.GameState -> NonEmpty.NonEmpty a -> (a -> Move) -> Game.Play m a
      best spent restart pid gs deal choices move = do
        expired <- clock
        case SearchBudget.method spent of
          SearchMethod.Flat -> flat registry spent weights breathe expired restart pid deal choices move
          SearchMethod.InformationSet -> informationSet registry spent weights breathe expired restart pid gs deal choices move
      unsearched :: Asked.Asked GameState.GameState x -> Game.Play m x
      unsearched = Answerer.unwrap (policyOf registry budget)
      aimAt x = held aim >>= \now -> hold aim now {aiming = x}
      unaimed = aimAt Nothing >> unsearched asked
      kept decider pid (MkLined _ fits) = do
        now <- held aim
        case aiming now of
          Nothing -> unsearched asked
          Just at -> case firstFitting fits (stepsAhead at) of
            Just (step, answer, rest) -> answer <$ aimAt (Just at {stepsAnswered = stepsAnswered at <> [step], stepsAhead = rest})
            Nothing -> do
              deal <- dealing pid (decisionGame at)
              probe <- deal
              let onwards = do
                    line@(step :| _) <- onward pid at probe
                    Just answer <- [fits step]
                    pure (step, answer, line)
                  taking (step, answer, line) = answer <$ aimAt (Just at {stepsAnswered = stepsAnswered at <> [step], stepsAhead = NonEmpty.tail line})
              case onwards of
                [only] -> taking only
                first : second : rest
                  | Foldable.null (drop (broadest - 2) rest) && restartable asked decider pid -> do
                      chosen <- best budget Engine.resumePriority pid (decisionGame at) deal (first :| second : rest) (\(_, _, line) -> Aimed (decisionAction at) (NonEmpty.prependList (stepsAnswered at) line))
                      taking chosen
                _ -> unaimed
   in case Asked.prompt asked of
        Prompt.ChooseAction decider pid menu
          | searchable asked decider pid (options pid (Asked.game asked) menu),
            Just actions <- NonEmpty.nonEmpty (options pid (Asked.game asked) menu) -> do
              deal <- dealing pid (Asked.game asked)
              probe <- deal
              (action, line) <- best (if Foldable.any (exposes pid (Asked.game asked)) actions then farther budget else budget) Engine.resumePriority pid (Asked.game asked) deal (Maybe.fromMaybe (fmap (\action -> (action, Nothing)) actions) (NonEmpty.nonEmpty (Foldable.concatMap (aimed pid probe) actions))) (\(a, l) -> maybe (Acted a) (Aimed a) l)
              action <$ hold aim nothingKept {aiming = Just (MkAiming (Asked.game asked) action [] (foldMap NonEmpty.toList line))}
          | otherwise -> hold aim nothingKept >> unsearched asked {Asked.prompt = Prompt.ChooseAction decider pid (options pid (Asked.game asked) menu)}
        prompt | Just (decider, pid, how) <- lined prompt, Decider.unwrap decider == pid -> kept decider pid how
        Prompt.DeclareAttackers decider pid offered
          | searchable asked decider pid (attacks offered),
            Just choices <- NonEmpty.nonEmpty (attackChoices pid offered (Asked.game asked)) -> do
              deal <- dealing pid (Asked.game asked)
              aimAt Nothing
              best budget Engine.resumeTurnBasedAction pid (Asked.game asked) deal choices Attacked
        Prompt.DeclareBlockers decider pid candidates _
          | firstBlocks pid (Asked.game asked) && searchable asked decider pid (blocks candidates),
            Just choices <- NonEmpty.nonEmpty (blockChoices pid candidates (Asked.game asked)) -> do
              deal <- dealing pid (Asked.game asked)
              probe <- deal
              aimAt Nothing
              best budget Engine.resumeTurnBasedAction pid (Asked.game asked) deal (Maybe.fromMaybe choices (NonEmpty.nonEmpty (thrifty pid probe (NonEmpty.toList choices)))) Blocked
        prompt
          | Just _ <- paymentPayer prompt -> do
              owed <- fmap (debtsAt prompt (Asked.game asked) . debts) (held aim)
              answer <- maybe unaimed pure (paymentAnswer owed prompt (Asked.game asked))
              now <- held aim
              answer <$ hold aim now {debts = answeredTo prompt answer (Asked.game asked) owed}
        Prompt.DeclareMulligan decider pid _
          | Decider.unwrap decider == pid -> fst (Mulligan.policy (Asked.game asked) 0 (Engine.Game.zoneMembers Zone.Hand pid (Asked.game asked))) <$ aimAt Nothing
        Prompt.Bottom decider pid cards count
          | Decider.unwrap decider == pid -> snd (Mulligan.policy (Asked.game asked) count cards) <$ aimAt Nothing
        Prompt.Concede _ -> unsearched asked
        _ -> unaimed

-- | A payment of mana a player is making.
data Debt = MkDebt
  { debtor :: PlayerId.PlayerId,
    -- | Its whole cost.
    price :: ManaCost.ManaCost,
    -- | The source whose mana ability they are activating to pay it, and the
    -- mana it is to add, where known (CR 605.3b).
    activating :: Maybe (ObjectId.ObjectId, [ManaUnit.ManaUnit]),
    -- | The mana already chosen to pay it (CR 601.2h).
    unitsSpent :: [ManaUnit.ManaUnit],
    -- | What the rest of the cost taps, and so no source for it (CR 118.3).
    spokenFor :: [ObjectId.ObjectId]
  }
  deriving (Eq, Show)

-- | A payment of `cost` by `pid`, just begun, the rest of the cost tapping
-- `taps`.
owe :: PlayerId.PlayerId -> ManaCost.ManaCost -> [ObjectId.ObjectId] -> Debt
owe pid cost taps = MkDebt {debtor = pid, price = cost, activating = Nothing, unitsSpent = [], spokenFor = taps}

-- | The payments under way once `prompt` is asked in `gs`, those under way
-- before it given, the innermost first: a mana ability's own cost is paid
-- inside the payment it is activated for (CR 602.2b), until its source is
-- tapped or gone. None is under way as a player receives priority, and a cost
-- other than theirs is a payment of its own.
debtsAt :: Prompt.Prompt r -> GameState.GameState -> [Debt] -> [Debt]
debtsAt prompt gs before =
  let closing owed = case owed of
        _ : debt : outer
          | Just (source, _) <- activating debt, not (untapped source gs) -> closing (debt : outer)
        _ -> owed
      open = closing before
      resting owed = case owed of
        debt : outer -> debt {activating = Nothing} : outer
        [] -> []
   in case prompt of
        Prompt.ChooseAction {} -> []
        Prompt.ChooseManaSource _ pid cost _ unpaid -> case dropWhile (\debt -> debtor debt /= pid || price debt /= cost) open of
          debt : outer -> resting (debt {unitsSpent = []} : outer)
          [] -> [owe pid cost (foldMap (\oid -> tappedToActivate pid oid gs) unpaid)]
        _ -> resting open

-- | The payments under way once `prompt`, asked in `gs`, is answered: the cost
-- of the way chosen to tap a source, or of its one way, is paid next.
answeredTo :: Prompt.Prompt r -> r -> GameState.GameState -> [Debt] -> [Debt]
answeredTo prompt answer gs owed =
  let activated source units = case owed of
        debt : outer -> debt {activating = Just (source, units)} : outer
        [] -> []
      tapped pid source option =
        fmap (\cost -> owe pid cost []) (filter (\cost -> untapped source gs && not (Foldable.null (ManaCost.unwrap cost))) (Foldable.toList (Cost.mana (ManaOption.cost option))))
          <> activated source (Production.yieldUnits option)
      chose pid chosen = case chosen of
        Nothing -> owed
        Just source -> case Production.manaOptionsOf (Just pid) source gs of
          [option] -> tapped pid source option
          _ -> activated source []
   in case prompt of
        Prompt.ChooseManaSource _ pid _ _ _ -> chose pid answer
        Prompt.ChooseExtraManaSource _ pid _ -> chose pid answer
        Prompt.ChooseManaYield _ pid source _ -> tapped pid source answer
        Prompt.ChooseManaToSpend {} | debt : outer <- owed -> debt {unitsSpent = answer : unitsSpent debt} : outer
        _ -> owed

-- | The permanents the cost of the ability `oid` on the stack taps, `pid`
-- having no choice of them: the one the ability is of, for a {T}.
tappedToActivate :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [ObjectId.ObjectId]
tappedToActivate pid oid gs = case fmap Object.source (Engine.Game.lookupObject oid gs) of
  Just (Source.OfAbility src) -> foldMap Set.toList (filter ((== 1) . Set.size) (tapPools pid (ActivatedAbilitySource.source src) (ActivatedAbilitySource.ability src) gs))
  _ -> []

-- | What each part of the cost of `oid`'s ability that taps permanents may tap
-- (CR 602.2b).
tapPools :: PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> GameState.GameState -> [Set.Set ObjectId.ObjectId]
tapPools pid oid ability gs = fmap Claim.pool (filter ((== ClaimAxis.Tapping) . Claim.axis) (Engine.Cost.claimsOf Map.empty pid oid (Cost.components (ActivatedAbility.cost ability)) gs))

-- | Whether `oid` is a permanent still untapped.
untapped :: ObjectId.ObjectId -> GameState.GameState -> Bool
untapped oid gs = fmap Object.tapped (Engine.Game.lookupObject oid gs) == Just TapState.Untapped

-- | The search bot's answer to a payment prompt in `gs`, `owed` the payments
-- under way ('debtsAt'), where it finds one: the source 'paymentSource' finds
-- needed, the first mana that still pays, and no source past what covers the
-- cost (CR 601.2g, 605.3a, 605.3b). It pays a mana ability's own cost keeping
-- the mana the payments around it need, activating further sources where the
-- pool does not hold enough for both. Parun.SearchSpec's Boulderfall beside
-- Nykthos, Shrine to Nyx is the proof.
paymentAnswer :: [Debt] -> Prompt.Prompt r -> GameState.GameState -> Maybe r
paymentAnswer owed prompt gs =
  let pool pid = Mana.unwrap (Engine.Game.poolOf pid gs)
      -- Whether each of these pools still pays for all but the innermost
      -- payment.
      keeping pid = covers (snd (payability pid gs)) (drop 1 owed) []
   in case prompt of
        -- Nothing else to tap, so nothing to ask the board.
        Prompt.ChooseManaSource _ _ _ (only :| []) _ -> Just (Just only)
        Prompt.ChooseManaSource _ pid _ candidates _ -> fmap Just (paymentSource pid owed candidates gs)
        Prompt.ChooseExtraManaSource _ pid candidates -> case owed of
          debt : _ : _
            | not (Foldable.any (keeping pid) (poolsAfter (price debt) (pool pid))) -> Just (paymentSource pid owed candidates gs)
          _ -> Just Nothing
        Prompt.ChooseManaYield _ pid _ yields ->
          let pays = snd (payability pid gs)
           in Monad.guard (not (Foldable.null owed)) *> Foldable.find (\option -> covers pays (answeredTo prompt option gs owed) [] (pool pid)) (NonEmpty.toList yields)
        Prompt.ChooseManaToSpend _ pid units -> case owed of
          debt : _ : _ -> Foldable.find (\unit -> keeping pid (List.delete unit (pool pid List.\\ unitsSpent debt))) (NonEmpty.toList units)
          _ -> Nothing
        _ -> Nothing

-- | The player a prompt 'paymentAnswer' may answer asks.
paymentPayer :: Prompt.Prompt r -> Maybe PlayerId.PlayerId
paymentPayer prompt = case prompt of
  Prompt.ChooseManaSource _ pid _ _ _ -> Just pid
  Prompt.ChooseExtraManaSource _ pid _ -> Just pid
  Prompt.ChooseManaYield _ pid _ _ -> Just pid
  Prompt.ChooseManaToSpend _ pid _ -> Just pid
  _ -> Nothing

-- | Every pool paying this cost out of `pool` could leave (CR 601.2h).
poolsAfter :: ManaCost.ManaCost -> [ManaUnit.ManaUnit] -> [[ManaUnit.ManaUnit]]
poolsAfter cost pool = case Engine.Mana.plan [] ManaSpending.AsProduced 0 cost (Mana.MkMana pool) of
  Just (steps, _) -> Set.toList (Engine.Mana.leftovers [] steps pool)
  Nothing -> []

-- | Whether this pool pays for every payment under way beside `pays`'s sources
-- ('payability') less these, those being activated and those the rest of a
-- cost taps: each payment with those
-- inside it, out of the pool and what is activated for any of them, since a
-- mana ability's mana comes after its cost.
covers :: (ManaCost.ManaCost -> [ObjectId.ObjectId] -> [ManaUnit.ManaUnit] -> Bool) -> [Debt] -> [ObjectId.ObjectId] -> [ManaUnit.ManaUnit] -> Bool
covers pays owed without pool =
  let busy = fmap fst (Maybe.mapMaybe activating owed) <> foldMap spokenFor owed
      together inner = ManaCost.MkManaCost (foldMap (ManaCost.unwrap . price) inner)
      promised inner = foldMap snd (Maybe.mapMaybe activating inner)
   in Foldable.all (\inner -> pays (together inner) (ListUtils.nubOrd (busy <> without)) (pool <> promised inner)) (drop 1 (List.inits owed))

-- | What a choice of targets takes: each slot's targets (CR 601.2c).
type Targets = Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)

-- | An answer the search bot keeps for a prompt its priority action leads to.
data Step
  = -- | The modes chosen (CR 601.2b, 700.2).
    Moded (Seq.Seq ModeIndex.ModeIndex)
  | -- | The cost the spell is cast for (CR 601.2b, 118.9a).
    Costed CandidateCost.CandidateCost
  | -- | The times an optional additional cost of that keyword's instance is
    -- paid (CR 601.2b, 702.33a).
    Kicked OptionalCostSource.OptionalCostSource (Maybe KeywordInstance.KeywordInstance) KickerDecision.KickerDecision
  | -- | Whether the entwine cost is paid (CR 601.2b, 702.42a).
    Entwined EntwineDecision.EntwineDecision
  | -- | Whether the buyback cost is paid (CR 601.2b, 702.27a).
    BoughtBack BuybackDecision.BuybackDecision
  | -- | The cards spliced onto the spell, in order (CR 601.2b, 702.47a).
    Spliced [ObjectId.ObjectId]
  | -- | The player asked to assist, if any (CR 601.2g, 702.132a).
    Assisted (Maybe PlayerId.PlayerId)
  | -- | The value announced for that variable (CR 601.2b, 107.3a).
    Valued SlotName.SlotName Natural.Type.Natural
  | -- | Each slot's announced number of targets (CR 601.2c).
    Announced (Map.Map SlotName.SlotName Natural.Type.Natural)
  | -- | The targets chosen (CR 601.2c).
    Targeted Targets
  deriving (Eq, Ord, Show)

-- | The answers kept for the prompts a priority action leads to, in order.
type Line = NonEmpty.NonEmpty Step

-- | The search bot's last priority action and its line, kept for the prompts
-- that action leads to.
data Aiming = MkAiming
  { -- | The game at that priority decision, where a prompt the line has no
    -- answer for is searched from ('onward').
    decisionGame :: GameState.GameState,
    -- | The action taken.
    decisionAction :: Action.Action,
    -- | The steps of its line that answered a prompt, in order.
    stepsAnswered :: [Step],
    -- | The steps of its line kept for the prompts ahead, in order.
    stepsAhead :: [Step]
  }
  deriving (Eq, Show)

-- | What the search bot keeps for the prompts its last priority action leads
-- to.
data Kept = MkKept
  { -- | That action and its line, if any.
    aiming :: Maybe Aiming,
    -- | The payments of mana its seat has under way ('debtsAt').
    debts :: [Debt]
  }
  deriving (Eq, Show)

-- | Keeping nothing.
nothingKept :: Kept
nothingKept = MkKept {aiming = Nothing, debts = []}

-- | Where the search bot keeps its 'Kept'.
data Aim m = MkAim
  { held :: Game.Play m Kept,
    hold :: Kept -> Game.Play m ()
  }

-- | Keeping nothing: every prompt past a priority action the playout policy's.
unkept :: (Monad m) => Aim m
unkept = MkAim {held = pure nothingKept, hold = const (pure ())}

-- | What `pid` keeps among every seat's, read by `kept` and changed through
-- `keep`.
keptBy :: (Monad m) => m (Map.Map PlayerId.PlayerId Kept) -> ((Map.Map PlayerId.PlayerId Kept -> Map.Map PlayerId.PlayerId Kept) -> m ()) -> PlayerId.PlayerId -> Aim m
keptBy kept keep pid = MkAim {held = Game.underneath (fmap (Map.findWithDefault nothingKept pid) kept), hold = Game.underneath . keep . Map.insert pid}

-- | `pid`'s priority action searched: beside each 'Line' it leads to in
-- `world` ('deepest'), where there are two or more, else alone; no line, and
-- so not the action where every one is, that 'squanders' a card.
aimed :: PlayerId.PlayerId -> GameState.GameState -> Action.Action -> [(Action.Action, Maybe Line)]
aimed pid world action =
  let sound = filter (not . squanders pid world action . NonEmpty.toList)
   in case deepest False (\through -> linesAfter through [] pid action world) of
        [] -> [(action, Nothing)]
        [only] -> (action, Nothing) <$ sound [only]
        several -> fmap ((,) action . Just) (sound several)

-- | The lines `pid` searches past the steps an aiming answered, from a world
-- at its priority decision ('deepest'), less each that 'squanders' a card: a
-- prompt its line kept no answer for searched beside each of these whose first
-- step answers it.
onward :: PlayerId.PlayerId -> Aiming -> GameState.GameState -> [Line]
onward pid at world = filter (\line -> not (squanders pid world (decisionAction at) (stepsAnswered at <> NonEmpty.toList line))) $ deepest True (\through -> linesAfter through (stepsAnswered at) pid (decisionAction at) world)

-- | The nonempty lines `enumerate` gives through the most steps (Nothing
-- for every step) that keep them to 'widest', or through one step past
-- that where `oneStep`, however many, else none. A step deeper never gives
-- fewer lines, so too many through one step is answered before enumerating
-- every step, which plays each line on through its payments.
deepest :: Bool -> (Maybe Natural.Type.Natural -> [[Step]]) -> [Line]
deepest oneStep enumerate =
  let within enumerated = case Maybe.mapMaybe NonEmpty.nonEmpty (take (widest + 1) enumerated) of
        found | Foldable.length found <= widest -> Just found
        _ -> Nothing
      firstStep = enumerate (Just 1)
      deeper through found = maybe found (deeper (through + 1)) (within (enumerate (Just through)))
   in case within firstStep of
        Nothing -> if oneStep then Maybe.mapMaybe NonEmpty.nonEmpty firstStep else []
        Just found -> Maybe.fromMaybe (deeper 2 found) (within (enumerate Nothing))

-- | Every line of answers `pid` gives once taking `action` at the priority
-- decision restarted in `world` (Engine.resumePriority), a spell's or an
-- ability's (CR 601.2b, 601.2c, 602.2b, 603.3d), past the `forcing` steps,
-- each answering the first prompt it fits where one before it lapses
-- ('stepping'): each answer to each prompt 'lined' offers that `pid` decides
-- for themselves, each payment of theirs answered as 'paymentAnswer' answers
-- it knowing no cost, every concession prompt answered Continues, a line ending after
-- `through` steps, where given, or at any other prompt, a prompt offering none
-- ending it there. An ability activated 'again' is given no X of 0.
linesAfter :: Maybe Natural.Type.Natural -> [Step] -> PlayerId.PlayerId -> Action.Action -> GameState.GameState -> [[Step]]
linesAfter through forcing pid action world =
  let go :: Bool -> [Step] -> Maybe Natural.Type.Natural -> [Step] -> Program.Program (Asked.Asked GameState.GameState) a -> [[Step]]
      go acted forced left taken program = case program of
        Program.Then asked k -> case Asked.prompt asked of
          Prompt.Concede _ -> go acted forced left taken (k Concession.Continues)
          Prompt.ChooseAction _ holder _ | holder == pid && not acted -> go True forced left taken (k action)
          prompt
            | acted,
              Just (decider, chooser, MkLined _ fits) <- lined prompt,
              chooser == pid && Decider.unwrap decider == pid,
              Just (_, answer, rest) <- firstFitting fits forced ->
                go acted rest left taken (k answer)
            | acted,
              Just (decider, chooser, MkLined every _) <- lined prompt,
              chooser == pid && Decider.unwrap decider == pid,
              offers@(_ : _) <- filter (not . free . fst) every ->
                let after = fmap (\x -> Natural.minusSaturating x 1) left
                 in if after == Just 0
                      then fmap (\(step, _) -> reverse (step : taken)) offers
                      else foldMap (\(step, answer) -> go acted [] after (step : taken) (k answer)) offers
            | acted,
              paymentPayer prompt == Just pid,
              Just answer <- paymentAnswer (debtsAt prompt (Asked.game asked) []) prompt (Asked.game asked) ->
                go acted forced left taken (k answer)
          _ -> [reverse taken]
        Program.Return _ -> [reverse taken]
      free step = case step of
        Valued _ 0 -> again world action
        _ -> False
   in go False forcing through [] (State.runStateT Engine.resumePriority world)

-- | How a line answers a prompt: every answer it may give, as the random bot
-- gives them (Bot.bot), each beside its step; and the answer a kept step gives
-- it, where the step may.
data Lined r = MkLined [(Step, r)] (Step -> Maybe r)

-- | The prompt's decider, chooser and how a line answers it, where a line
-- does: a modal choice (Engine.Modal.selections), a cost to cast for, an
-- optional additional cost's times paid, whether an entwine or a buyback cost
-- is paid, the cards spliced in each order, a variable's value (CR 601.2b),
-- an announcement of numbers of targets ('announcements', 'announcing'), a
-- choice of targets ('aims', 'fitting'; CR 601.2c, 603.3d) and the player
-- asked to assist, if any (CR 601.2g, 702.132a).
lined :: Prompt.Prompt r -> Maybe (Decider.Decider, PlayerId.PlayerId, Lined r)
lined prompt = case prompt of
  Prompt.ChooseModes decider chooser _ legal selection ->
    let picks = Engine.Modal.selections legal selection
     in Just (decider, chooser, MkLined (fmap (\modes -> (Moded modes, modes)) picks) (\step -> case step of Moded modes | Foldable.elem modes picks -> Just modes; _ -> Nothing))
  Prompt.ChooseKicker decider chooser _ keyword which limit ->
    let paid = fmap KickerDecision.Pays [0 .. Maybe.fromMaybe 1 limit]
     in Just (decider, chooser, MkLined (fmap (\times -> (Kicked keyword which times, times)) paid) (\step -> case step of Kicked k i (KickerDecision.Pays times) | k == keyword && i == which && maybe True (times <=) limit -> Just (KickerDecision.Pays times); _ -> Nothing))
  Prompt.ChooseEntwine decider chooser _ _ ->
    let decisions = [EntwineDecision.Declines, EntwineDecision.Entwines]
     in Just (decider, chooser, MkLined (fmap (\decision -> (Entwined decision, decision)) decisions) (\step -> case step of Entwined decision | Foldable.elem decision decisions -> Just decision; _ -> Nothing))
  Prompt.ChooseBuyback decider chooser _ _ ->
    let decisions = [BuybackDecision.Declines, BuybackDecision.BuysBack]
     in Just (decider, chooser, MkLined (fmap (\decision -> (BoughtBack decision, decision)) decisions) (\step -> case step of BoughtBack decision | Foldable.elem decision decisions -> Just decision; _ -> Nothing))
  Prompt.ChooseSplice decider chooser _ offers ->
    let spliced = Foldable.concatMap List.permutations (List.subsequences (fmap fst offers))
     in Just (decider, chooser, MkLined (fmap (\cards -> (Spliced cards, cards)) spliced) (\step -> case step of Spliced cards | Foldable.elem cards spliced -> Just cards; _ -> Nothing))
  Prompt.ChooseAssistant decider chooser _ candidates ->
    let asked = Nothing : fmap Just (NonEmpty.toList candidates)
     in Just (decider, chooser, MkLined (fmap (\assistant -> (Assisted assistant, assistant)) asked) (\step -> case step of Assisted assistant | Foldable.elem assistant asked -> Just assistant; _ -> Nothing))
  Prompt.ChooseCost decider chooser _ candidates _ _ ->
    Just (decider, chooser, MkLined (fmap (\candidate -> (Costed candidate, candidate)) candidates) (\step -> case step of Costed candidate | Foldable.elem candidate candidates -> Just candidate; _ -> Nothing))
  Prompt.ChooseX decider chooser _ slot least greatest ->
    Just (decider, chooser, MkLined (fmap (\value -> (Valued slot value, XDecision.Announces value)) [least .. Maybe.fromMaybe (least + 9) greatest]) (\step -> case step of Valued named value | named == slot && least <= value && Foldable.all (value <=) greatest -> Just (XDecision.Announces value); _ -> Nothing))
  Prompt.AnnounceTargets decider chooser _ offers ->
    Just (decider, chooser, MkLined (fmap (\counts -> (Announced counts, counts)) (announcements offers)) (\step -> case step of Announced counts | announcing offers counts -> Just counts; _ -> Nothing))
  Prompt.ChooseTargets decider chooser _ offered ->
    Just (decider, chooser, MkLined (fmap (\targets -> (Targeted targets, targets)) (aims offered)) (\step -> case step of Targeted targets | fitting offered targets -> Just targets; _ -> Nothing))
  _ -> Nothing

-- | The first of the steps that answers a prompt as `fits` says, its answer
-- and the steps after it, every one before it lapsing ('stepping').
firstFitting :: (Step -> Maybe r) -> [Step] -> Maybe (Step, r, [Step])
firstFitting fits steps = case steps of
  step : rest | Just answer <- fits step -> Just (step, answer, rest)
  _ : rest -> firstFitting fits rest
  [] -> Nothing

-- | Every announcement of these slots' numbers of targets, each slot's from
-- its least through what its legal recipients allow (TargetCount.ceilingOn),
-- as the random bot announces them (Bot.bot).
announcements :: Map.Map SlotName.SlotName (TargetCount.TargetCount, Set.Set Recipient.Recipient) -> [Map.Map SlotName.SlotName Natural.Type.Natural]
announcements = traverse (\(count, legal) -> [TargetCount.least count .. TargetCount.ceilingOn (Natural.length legal) count])

-- | Whether a kept announcement may answer an announcement of numbers of
-- targets: each slot it offers given a number in its range, and no other.
announcing :: Map.Map SlotName.SlotName (TargetCount.TargetCount, Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName Natural.Type.Natural -> Bool
announcing offers counts =
  Map.keysSet offers == Map.keysSet counts
    && Foldable.and (Map.intersectionWith (\(count, legal) n -> TargetCount.least count <= n && n <= TargetCount.ceilingOn (Natural.length legal) count) offers counts)

-- | Every choice of targets for these slots, each slot its count of its legal
-- recipients or all of them where it is offered fewer, as the random bot
-- takes them (Bot.bot). The engine judges each (CR 601.2e).
aims :: Map.Map SlotName.SlotName (Natural.Type.Natural, Set.Set Recipient.Recipient) -> [Targets]
aims = traverse (\(count, legal) -> fmap Set.fromList (combinations count (Set.toList legal)))

-- | Every choice of `count` of the items in order, or of all of them where
-- there are fewer.
combinations :: Natural.Type.Natural -> [a] -> [[a]]
combinations count items
  | count == 0 = [[]]
  | Natural.length items <= count = [items]
  | otherwise = case items of
      [] -> [[]]
      item : rest -> fmap (item :) (combinations (count - 1) rest) <> combinations count rest

-- | Whether targets kept may answer a choice of targets: each slot it offers
-- given its count of its legal recipients, or all of them where it offers
-- fewer, and no other slot.
fitting :: Map.Map SlotName.SlotName (Natural.Type.Natural, Set.Set Recipient.Recipient) -> Targets -> Bool
fitting offered chosen =
  Map.keysSet offered == Map.keysSet chosen
    && Foldable.and (Map.intersectionWith (\(count, legal) taken -> Set.isSubsetOf taken legal && Natural.length taken == min count (Natural.length legal)) offered chosen)

-- | Starts a searched decision's clock, giving whether its time has run out.
type Clock m = Game.Play m (Game.Play m Bool)

-- | A clock that never runs out: every decision spends its whole budget, so
-- a seeded game plays alike however fast it is played.
unhurried :: (Monad m) => Clock m
unhurried = pure (pure False)

-- | `samples` rounds, each in a world `deal` deals playing each of `choices`
-- out from the same random stream, folded by `play` from `start`; cut short
-- once `expired` says so, asked before every playout but the first.
spending :: (Monad m) => Game.Play m Bool -> Natural.Type.Natural -> Game.Play m GameState.GameState -> (GameState.GameState -> s -> a -> Game.Play m s) -> s -> [a] -> Game.Play m s
spending expired samples deal play start choices =
  let rounds left asking folded
        | left == 0 = pure folded
        | otherwise = do
            over <- if asking then expired else pure False
            if over
              then pure folded
              else do
                world <- deal
                shared <- State.get
                let each acc rest = case rest of
                      [] -> rounds (left - 1) True acc
                      option : later -> do
                        State.put shared
                        played <- play world acc option
                        stop <- if Foldable.null later then pure False else expired
                        if stop then pure played else each played later
                each folded choices
   in rounds samples False start

-- | The choices scored, less every one never scored where one was.
scoredOnly :: NonEmpty.NonEmpty (Maybe s, a) -> NonEmpty.NonEmpty (Maybe s, a)
scoredOnly scored = Maybe.fromMaybe scored (NonEmpty.nonEmpty (NonEmpty.filter (Maybe.isJust . fst) scored))

-- | Flat Monte Carlo: each of `pid`'s choices played out ('rollout') in
-- `SearchBudget.samples` worlds `deal` deals, every option in each world from
-- the same random stream, until `expired` ('spending'); the one taken by
-- 'contested'.
flat :: (Monad m) => Registry.Registry m -> SearchBudget.SearchBudget -> Weights.Weights -> Game.Play m () -> Game.Play m Bool -> Game.Type.Game Result.Result -> PlayerId.PlayerId -> Game.Play m GameState.GameState -> NonEmpty.NonEmpty a -> (a -> Move) -> Game.Play m a
flat registry budget weights breathe expired restart pid deal choices move = do
  let play world tallies (index, option) = do
        scored <- rollout registry budget weights breathe restart pid (picking pid (move option)) world
        pure (Map.insertWith (flip (<>)) index (Seq.singleton scored) tallies)
  contested budget expired deal play id Map.empty choices move

-- | The scores of each option by its number, a round each, in order.
type Tallies = Map.Map Int (Seq.Seq Integer)

-- | The choice taken once every option is played out in `SearchBudget.samples`
-- worlds, then a pass and the 'finalists' leading it in `SearchBudget.finals`
-- more, `play` folding each playout into a state `tallied` reads the scores
-- of.
contested :: (Monad m) => SearchBudget.SearchBudget -> Game.Play m Bool -> Game.Play m GameState.GameState -> (GameState.GameState -> s -> (Int, a) -> Game.Play m s) -> (s -> Tallies) -> s -> NonEmpty.NonEmpty a -> (a -> Move) -> Game.Play m a
contested budget expired deal play tallied start choices move = do
  let indexed = NonEmpty.zip (NonEmpty.iterate (+ 1) (0 :: Int)) choices
      average state (index, _) = maybe 0 (mean . Foldable.toList) (Map.lookup index (tallied state))
      leading state =
        let (resting, others) = NonEmpty.partition (idle . move . snd) indexed
         in resting <> take finalists (List.sortOn (Ord.Down . average state) others)
  sifted <- spending expired (SearchBudget.samples budget) deal play start (NonEmpty.toList indexed)
  over <- if SearchBudget.finals budget == 0 then pure True else expired
  case NonEmpty.nonEmpty (leading sifted) of
    Just finalist | not over -> do
      final <- spending expired (SearchBudget.finals budget) deal play sifted (NonEmpty.toList finalist)
      settling budget move (tallied final) finalist
    _ -> settling budget move (tallied sifted) indexed

-- | The options beside a pass played out further ('contested').
finalists :: Int
finalists = 3

-- | The choice taken of those numbered, from the scores of each, a round
-- each: the best average ('slipping') over the rounds every one was played
-- out in, or the first where the clock ran out within it, an action beating
-- passing only where 'unconvincing' lets it.
settling :: (Monad m) => SearchBudget.SearchBudget -> (a -> Move) -> Tallies -> NonEmpty.NonEmpty (Int, a) -> Game.Play m a
settling budget move tallies indexed =
  let rounds = max 1 (Foldable.minimum (fmap (\(index, _) -> maybe 0 Seq.length (Map.lookup index tallies)) indexed))
      scores index = fmap (Foldable.toList . Seq.take rounds) (Map.lookup index tallies)
      passing = Foldable.find (idle . move . snd) indexed >>= scores . fst
      averaged (index, option) = (fmap (mean . maybe id (unconvincing (SearchBudget.margin budget) (move option)) passing) (scores index), option)
   in slipping budget (idle . move) (scoredOnly (fmap averaged indexed))

-- | An action's scores, or passing's in the same worlds where the action's
-- mean lead over them falls short of `margin` standard errors: then the two
-- tie, and 'slipping' passes. A land play stands on any lead, being offered
-- once a turn and costing nothing.
unconvincing :: Natural.Type.Natural -> Move -> [Integer] -> [Integer] -> [Integer]
unconvincing margin move passing scores =
  let leads = zipWith (-) scores passing
      lead = mean leads
      n = toRational (Foldable.length leads)
      spreading = Foldable.sum (fmap (\x -> (toRational x - lead) ^ (2 :: Int)) leads)
      landing = case move of
        Acted Action.Play {} -> True
        _ -> False
      -- lead >= margin * sqrt (spreading / (n (n - 1))), squared.
      convincing = lead * lead * n * (n - 1) >= toRational margin * toRational margin * spreading
   in if lead > 0 && not landing && not convincing then passing else scores

-- | The mean of some scores, 0 of none.
mean :: [Integer] -> Rational
mean scores = if Foldable.null scores then 0 else toRational (Foldable.sum scores) / toRational (Foldable.length scores)

-- | Single-observer information-set Monte Carlo tree search (Cowling, Powley
-- & Whitehouse 2012, "Information Set Monte Carlo Tree Search", SO-ISMCTS):
-- in each of `SearchBudget.samples` worlds `deal` deals, an iteration for
-- each of `viewer`'s choices, all from the same random stream as 'flat'
-- plays its options and until `expired` ('spending'), each descending one
-- 'Node' tree shared by every world ('descend'), so a later decision is
-- valued over the worlds `viewer` cannot tell apart rather than in each as
-- if it could see it. The one taken by 'contested'.
-- Parun.SearchSpec's attack into a pump spell is the proof.
informationSet :: (Monad m) => Registry.Registry m -> SearchBudget.SearchBudget -> Weights.Weights -> Game.Play m () -> Game.Play m Bool -> Game.Type.Game Result.Result -> PlayerId.PlayerId -> GameState.GameState -> Game.Play m GameState.GameState -> NonEmpty.NonEmpty a -> (a -> Move) -> Game.Play m a
informationSet registry budget weights breathe expired restart viewer gs deal choices move = do
  let edgeFor option = edgeOf viewer gs viewer (move option)
      forcing option = MkForced (edgeFor option) (edgeOf viewer gs viewer (opening (move option))) (drop 1 (picking viewer (move option)))
      play world (grown, tallies) (index, option) = do
        (path, value) <- descend registry budget weights breathe restart viewer (Just (forcing option)) grown world
        pure (backup value path grown, Map.insertWith (flip (<>)) index (Seq.singleton (value viewer)) tallies)
  contested budget expired deal play snd (MkTree (MkNode Map.empty) Nothing, Map.empty) choices move

-- | A choice at a decision the tree holds, whatever its prompt answers.
data Move
  = -- | A priority decision's action (CR 117).
    Acted Action.Action
  | -- | A declaration of attackers (CR 508.1).
    Attacked [ObjectId.ObjectId]
  | -- | A declaration of blockers (CR 509.1).
    Blocked (Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId))
  | -- | A priority decision's action and the line of answers it leads to
    -- (CR 601.2b, 601.2c, 602.2b, 603.3d).
    Aimed Action.Action Line
  deriving (Eq, Ord, Show)

-- | The move of the decision a move begins at, as the tree holds it
-- ('decisionOf'): an 'Aimed' action's 'Acted' one.
opening :: Move -> Move
opening move = case move of
  Aimed action _ -> Acted action
  _ -> move

-- | `pid`'s picks making a move, in order: the decision it begins at
-- answered, then each step of an 'Aimed' action's line.
picking :: PlayerId.PlayerId -> Move -> [Pick]
picking pid move = case move of
  Acted action -> [acting pid action]
  Attacked declared -> [attacking pid declared]
  Blocked declared -> [blocking pid declared]
  Aimed action line -> acting pid action : fmap (stepping pid) (NonEmpty.toList line)

-- | The first decision of a descent answered: its edge in the tree, the edge
-- among the decision's legal ones that answers it, and the picks after.
data Forced = MkForced Edge Edge [Pick]

-- | What the searcher tells apart of a mover's move: the move, each object
-- it names that the searcher cannot see (CR 400.2) standing as 'unseenSlot',
-- and beside it, for each object it names in order, that one's printing if
-- it stands so. Two worlds' casts of a card from the same hidden hand tell
-- apart only by the card, not by which object held it.
data Edge = MkEdge PlayerId.PlayerId Move [Maybe Printing.Printing]
  deriving (Eq, Ord, Show)

-- | The edge `viewer` sees of `mover`'s `move` in `gs`.
edgeOf :: PlayerId.PlayerId -> GameState.GameState -> PlayerId.PlayerId -> Move -> Edge
edgeOf viewer gs mover move =
  let hide oid = case Engine.Game.lookupObject oid gs >>= (\x -> printingOf x gs) of
        Just printing | Visibility.sees (Viewpoint.Seat viewer) oid gs /= Visibility.Type.Visible -> ([Just printing], unseenSlot)
        _ -> ([Nothing], oid)
   in case move of
        Acted action ->
          let (named, shown) = ObjectIds.action hide action
           in MkEdge mover (Acted shown) named
        Aimed action line ->
          let (named, shown) = ObjectIds.action hide action
           in MkEdge mover (Aimed shown line) named
        _ -> MkEdge mover move []

-- | Where an 'Edge' names an object its searcher cannot see.
unseenSlot :: ObjectId.ObjectId
unseenSlot = ObjectId.MkObjectId 0

-- | The tree's root and the lowest and highest rewards backed up through it,
-- whose spread scales its exploration ('select').
data Tree = MkTree Node (Maybe (Integer, Integer))

-- | A decision of the tree: each move tried from it, by its 'Edge'.
newtype Node = MkNode (Map.Map Edge Branch)

-- | A move tried from a node.
data Branch = MkBranch
  { -- | The rewards of the iterations through it, for its mover.
    reward :: Integer,
    -- | The iterations through it.
    visits :: Natural.Type.Natural,
    -- | The iterations reaching its node in a world offering it (SO-ISMCTS's
    -- availability count).
    available :: Natural.Type.Natural,
    -- | The decisions after it.
    child :: Node
  }

-- | One iteration of `viewer`'s tree from a world at its decision, which
-- `restart` asks again and the `forced` edge answers where legal. Each decision
-- the tree holds is answered by 'select' once every legal edge has been tried,
-- else by an untried one at random, which ends the descent; everything else as a
-- 'rollout' answers it. The edges walked, each beside those legal at its node,
-- and the reward for each player ('score' at a result, else 'evaluate').
descend :: forall m. (Monad m) => Registry.Registry m -> SearchBudget.SearchBudget -> Weights.Weights -> Game.Play m () -> Game.Type.Game Result.Result -> PlayerId.PlayerId -> Maybe Forced -> Tree -> GameState.GameState -> Game.Play m ([([Edge], Edge)], PlayerId.PlayerId -> Integer)
descend registry budget weights breathe restart viewer forced (MkTree root range) world =
  let scale = maybe 1 (\(lowest, highest) -> max 1 (highest - lowest)) range
      seats = Game.consulting registry (Map.fromList (fmap (\seat -> (seat, policyOf registry budget)) (Map.keys (GameState.players world))))
      final = TurnRegisters.turnNumber (GameState.turn world) + SearchBudget.turns budget
      go :: Natural.Type.Natural -> Maybe Node -> [([Edge], Edge)] -> Script -> Program.Program (Asked.Asked GameState.GameState) (Result.Result, GameState.GameState) -> Game.Play m ([([Edge], Edge)], PlayerId.PlayerId -> Integer)
      go left at path script program =
        breathe >> case program of
          Program.Return (result, _) -> pure (reverse path, \x -> score x result)
          Program.Then asked k
            | left == 0 || TurnRegisters.turnNumber (GameState.turn (Asked.game asked)) > final -> pure (reverse path, \pid -> cut weights pid (Asked.game asked))
            | Just (MkNode branches) <- at,
              Just (mover, choices) <- decisionOf asked -> do
                let keyed = ListUtils.nubOrdOn fst (fmap (Bifunctor.first (edgeOf viewer (Asked.game asked) mover)) (NonEmpty.toList choices))
                    legal = fmap fst keyed
                    pending = lapsing script (Asked.prompt asked)
                case ( Foldable.null path,
                       do
                         MkForced taken opened rest <- Foldable.toList forced
                         (edge, answer) <- keyed
                         Monad.guard (edge == opened)
                         pure (taken, answer, rest),
                       NonEmpty.nonEmpty
                         ( do
                             choice@(edge, _) <- keyed
                             Monad.guard (Map.notMember edge branches)
                             pure choice
                         )
                     ) of
                  (True, (taken, answer, rest) : _, _) -> go (left - 1) (fmap child (Map.lookup taken branches)) ((legal, taken) : path) script {answersLeft = rest} (k answer)
                  (_, _, Just untried) -> do
                    (edge, answer) <- Generator.pick untried
                    go (left - 1) Nothing ((legal, edge) : path) pending (k answer)
                  _ -> do
                    let (edge, answer) = select scale branches keyed
                    go (left - 1) (fmap child (Map.lookup edge branches)) ((legal, edge) : path) pending (k answer)
            | otherwise -> answering seats script asked >>= \(answer, rest) -> go (left - 1) at path rest (k answer)
   in go (SearchBudget.prompts budget) (Just root) [] (scripted []) (State.runStateT restart world)

-- | The decision a prompt asks that the tree holds: a 'searchable' priority
-- decision, declaration of attackers or declaration of blockers, its decider
-- and each choice as a 'Move' beside the answer it gives.
decisionOf :: Asked.Asked GameState.GameState r -> Maybe (PlayerId.PlayerId, NonEmpty.NonEmpty (Move, r))
decisionOf asked = case Asked.prompt asked of
  Prompt.ChooseAction decider pid menu
    | searchable asked decider pid (options pid (Asked.game asked) menu) -> (,) pid <$> NonEmpty.nonEmpty (fmap (\action -> (Acted action, action)) (options pid (Asked.game asked) menu))
  Prompt.DeclareAttackers decider pid offered
    | searchable asked decider pid (attacks offered) -> (,) pid <$> NonEmpty.nonEmpty (fmap (\declared -> (Attacked declared, declared)) (attackChoices pid offered (Asked.game asked)))
  Prompt.DeclareBlockers decider pid candidates _
    | searchable asked decider pid (blocks candidates) -> (,) pid <$> NonEmpty.nonEmpty (fmap (\declared -> (Blocked declared, declared)) (thrifty pid (Asked.game asked) (blockChoices pid candidates (Asked.game asked))))
  _ -> Nothing

-- | UCB1 over a node's legal edges, all tried, by availability (SO-ISMCTS):
-- each one's mean reward plus 'exploration' times `scale` times the root of
-- the log of its availability over its visits; the first highest.
select :: Integer -> Map.Map Edge Branch -> [(Edge, r)] -> (Edge, r)
select scale branches keyed =
  let value (edge, _) = case Map.lookup edge branches of
        Just branch
          | visits branch > 0 ->
              let n = real (visits branch)
               in real (reward branch) / n + exploration * real scale * sqrt (log (real (max 1 (available branch))) / n)
        _ -> 1 / 0
   in Foldable.maximumBy (\a b -> compare (value a) (value b)) keyed

-- | A count or reward as a 'Double', for 'select's arithmetic.
real :: (Real a) => a -> Double
real = fromRational . toRational

-- | UCB1's exploration constant, of a reward scaled to one.
exploration :: Double
exploration = 0.7

-- | `tree` with an iteration backed up: along the edges walked, each node's
-- legal edges tried before made available once more and the one walked
-- visited, given its mover's reward, and made available.
backup :: (PlayerId.PlayerId -> Integer) -> [([Edge], Edge)] -> Tree -> Tree
backup value path (MkTree root range) =
  let along steps (MkNode branches) = case steps of
        [] -> MkNode branches
        (legal, taken@(MkEdge mover _ _)) : rest ->
          let offered = Foldable.foldl' (flip (Map.adjust (\branch -> branch {available = available branch + 1}))) branches (filter (/= taken) legal)
              before = Map.findWithDefault (MkBranch 0 0 0 (MkNode Map.empty)) taken offered
           in MkNode (Map.insert taken before {reward = reward before + value mover, visits = visits before + 1, available = available before + 1, child = along rest (child before)} offered)
      rewards = do
        (_, MkEdge mover _ _) <- path
        pure (value mover)
      widened = Foldable.foldr (\r -> Just . maybe (r, r) (\(lowest, highest) -> (min lowest r, max highest r))) range rewards
   in MkTree (along path root) widened

-- | The choice scored best, or at a 'mistaken' decision one of those scored
-- best below it and no lower than the 'idle' one, where one is; on a tie,
-- the 'idle' one where it is among them, else one at random.
-- Parun.SearchSpec's Drudge Skeletons and own Boomerang are the proofs.
slipping :: (Monad m, Ord s) => SearchBudget.SearchBudget -> (a -> Bool) -> NonEmpty.NonEmpty (s, a) -> State.StateT Generator.Type.Generator m a
slipping budget resting scored = do
  let top = Foldable.maximum (fmap fst scored)
      passing =
        fmap
          Foldable.maximum
          ( NonEmpty.nonEmpty
              (fmap fst (filter (\(_, option) -> resting option) (NonEmpty.toList scored)))
          )
      above total = maybe True (total >=) passing
  slipped <- mistaken budget
  let aim =
        if slipped
          then
            maybe
              top
              Foldable.maximum
              ( NonEmpty.nonEmpty
                  (fmap fst (filter (\(total, _) -> (total < top) && above total) (NonEmpty.toList scored)))
              )
          else top
      tied = fmap snd (filter (\(total, _) -> total == aim) (NonEmpty.toList scored))
  case (Foldable.find resting tied, NonEmpty.nonEmpty tied) of
    (Just option, _) -> pure option
    (Nothing, Just drawn) -> Generator.pick drawn
    (Nothing, Nothing) -> pure (snd (NonEmpty.head scored))

-- | Whether a move does nothing: a pass of priority (CR 117.3d).
idle :: Move -> Bool
idle move = move == Acted Action.Pass

-- | Whether a searched decision is a mistake, at the budget's
-- `SearchBudget.mistakes` percent: drawn once its playouts are, and only at
-- a rate above 0, so a budget making none plays as it did without the field.
mistaken :: (Monad m) => SearchBudget.SearchBudget -> State.StateT Generator.Type.Generator m Bool
mistaken budget
  | SearchBudget.mistakes budget == 0 = pure False
  | otherwise = fmap (< SearchBudget.mistakes budget) (Generator.between 0 99)

-- | A priority decision a player made (CR 117.1): the player, the game as
-- they were asked and the action they took.
type Watched = (PlayerId.PlayerId, GameState.GameState, Action.Action)

-- | Keeps each 'restartable' priority decision a player makes, however many
-- options its player saw, its action one of the 'options' searched, through
-- `keep`, which is given the decisions kept before and returns them less
-- every one 'stale' now, the new one after them, its spine forced once the
-- result is, so no stale game is held. A declaration of attackers or blockers
-- is not kept: the battlefield decides it (CR 508.1a, 509.1a), which every
-- world deals alike.
watching :: (Monad m) => (([Watched] -> [Watched]) -> m ()) -> Observer.Observer (Game.Play m)
watching keep =
  Observer.MkObserver
    { Observer.before = const (pure ()),
      Observer.after = \asked answer -> case Asked.prompt asked of
        Prompt.ChooseAction decider pid _
          | not (Foldable.null (options pid (Asked.game asked) [answer])) && restartable asked decider pid ->
              Game.underneath (keep (\plays -> let kept = filter (not . stale (Asked.game asked)) plays <> [(pid, Asked.game asked, answer)] in seq (Foldable.length kept) kept))
        _ -> pure ()
    }

-- | Whether a play is no longer weighed in `gs`: made before the turn
-- before `gs`'s, which keeps the weighing to a reduced budget, or none of the
-- cards in its player's hand then is there now, so it says nothing of it.
stale :: GameState.GameState -> Watched -> Bool
stale gs (pid, past, _) =
  let handIn g = Map.findWithDefault mempty pid (GameState.hand g)
      turnOf g = TurnRegisters.turnNumber (GameState.turn g)
   in turnOf past + 1 < turnOf gs || not (Foldable.any (\x -> Foldable.elem x (handIn gs)) (handIn past))

-- | How `viewer`, remembering `memory`, deals each playout's world from
-- `gs`: with no `SearchBudget.candidates`, a fresh 'sample' each; otherwise
-- that many samples drawn once, then each playout's drawn among them weighted
-- by its 'plausibility' given the opponents' `plays`, evenly when every
-- weight is 0.
worlds :: (Monad m) => SearchBudget.SearchBudget -> Prior -> Memory -> [Watched] -> PlayerId.PlayerId -> GameState.GameState -> Game.Play m (Game.Play m GameState.GameState)
worlds budget prior memory plays viewer gs
  | SearchBudget.candidates budget == 0 = pure (sample prior memory viewer gs)
  | otherwise = do
      drawn <- Monad.replicateM (Natural.toIntSaturating (SearchBudget.candidates budget)) (sample prior memory viewer gs)
      weighed <- traverse (\world -> fmap (\w -> (w, world)) (plausibility prior memory viewer plays gs world)) drawn
      pure $ case NonEmpty.nonEmpty weighed of
        Nothing -> sample prior memory viewer gs
        Just pool
          | Foldable.all ((== 0) . fst) pool -> Generator.pick (fmap snd pool)
          | otherwise -> Generator.weighted pool

-- | How likely the opponents of `viewer`, remembering `memory`, were to make
-- their `plays` not 'stale' had `gs`'s unseen cards been `world`'s, each
-- play scored as the random bot choosing among the options searched
-- ('options'), the opponent model: one over their number in the game as it
-- was, 0 if its action is not among them, its cards `viewer` could not see
-- then dealt anew ('sample') save those it still cannot see now, which hold
-- `world`'s, and those its action names, which hold what each 'became' in
-- `world`. A play none of whose then-unseen cards in its player's hand is
-- still unseen counts 1, as does one whose restarted menu is not asked
-- first (Engine.resumePriority).
plausibility :: (Monad m) => Prior -> Memory -> PlayerId.PlayerId -> [Watched] -> GameState.GameState -> GameState.GameState -> Game.Play m Rational
plausibility prior memory viewer plays gs world =
  fmap Foldable.product
    . Traversable.for
      ( do
          play@(pid, _, _) <- plays
          Monad.guard (pid /= viewer)
          Monad.guard (not (stale gs play))
          pure play
      )
    $ \(pid, past, action) -> do
      let hiddenNow = Set.fromList (unseen memory viewer gs pid)
          hiddenThen = unseen memory viewer past pid
          shared = filter (\x -> Set.member x hiddenNow) hiddenThen
          named = filter (\x -> Foldable.elem x hiddenThen) (fst (ObjectIds.action (\oid -> ([oid], oid)) action))
          heldThen = Map.findWithDefault mempty pid (GameState.hand past)
      if not (Foldable.any (\x -> Foldable.elem x heldThen) shared)
        then pure 1
        else do
          redealt <- sample prior memory viewer past
          let carried = Foldable.foldl' (carry world) redealt (fmap (\oid -> (oid, oid)) shared <> fmap (\oid -> (became past gs oid, oid)) named)
          pure $ case menuAgain pid carried of
            Just menu | n <- Foldable.length (options pid carried menu), n > 0 -> if Foldable.elem action menu then 1 / toRational n else 0
            _ -> 1

-- | The object `oid` of `past` became in `gs`, following each move of it
-- logged since ('logOf').
became :: GameState.GameState -> GameState.GameState -> ObjectId.ObjectId -> ObjectId.ObjectId
became past gs = Shortcut.became (Seq.drop (Seq.length (logOf past)) (logOf gs))

-- | `target` with its object `into` holding what object `from` holds in
-- `holder`, its printing interned in `target`.
carry :: GameState.GameState -> GameState.GameState -> (ObjectId.ObjectId, ObjectId.ObjectId) -> GameState.GameState
carry holder target (from, into) = case Engine.Game.lookupObject from holder of
  Nothing -> target
  Just object ->
    let (source, interned) = case Object.source object of
          Source.OfCard pid | Just printing <- Engine.Game.printingOf pid holder -> let (pid', g) = Engine.Game.intern printing target in (Source.OfCard pid', g)
          other -> (other, target)
     in interned {GameState.objects = Map.adjust (\o -> o {Object.source = source, Object.identity = Object.identity object}) into (GameState.objects interned)}

-- | The menu of `pid`'s priority decision restarted in `gs`
-- (Engine.resumePriority), every concession prompt before it answered
-- Continues; Nothing if anything else is asked first or play ends.
menuAgain :: PlayerId.PlayerId -> GameState.GameState -> Maybe [Action.Action]
menuAgain pid gs =
  let go :: Program.Program (Asked.Asked GameState.GameState) a -> Maybe [Action.Action]
      go program = case program of
        Program.Then asked k -> case Asked.prompt asked of
          Prompt.Concede _ -> go (k Concession.Continues)
          Prompt.ChooseAction _ holder menu | holder == pid -> Just menu
          _ -> Nothing
        Program.Return _ -> Nothing
   in go (State.runStateT Engine.resumePriority gs)

-- | A part of the searched option a playout gives a prompt: its answer to
-- each prompt.
newtype Pick = MkPick (forall r. Prompt.Prompt r -> Fit r)

-- | What a pick makes of a prompt.
data Fit r
  = -- | It answers it.
    Fits r
  | -- | It waits for a later prompt.
    Waits
  | -- | It answers no prompt now: this one is answered as if it were not
    -- there.
    Lapses

-- | What a playout has left of the searched option, and what it is paying.
data Script = MkScript
  { -- | Its answers to the prompts ahead, in order.
    answersLeft :: [Pick],
    -- | The payments of mana under way ('debtsAt').
    owing :: [Debt]
  }

-- | The option made by these picks, none answered.
scripted :: [Pick] -> Script
scripted picked = MkScript {answersLeft = picked, owing = []}

-- | The prompt answered by the first of the script's picks, past each that
-- 'Lapses' there, where it 'Fits', else as the search bot pays where it asks
-- its player to pay mana ('paymentAnswer'), else by `seats`; the script left,
-- less the picks that lapsed and that one where it does not 'Waits'.
-- Parun.SearchSpec's Fearless Swashbuckler is the proof.
answering :: (Monad m) => Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play m) -> Script -> Asked.Asked GameState.GameState r -> Game.Play m (r, Script)
answering seats script asked =
  let prompt = Asked.prompt asked
      owed = debtsAt prompt (Asked.game asked) (owing script)
      unpicked = do
        answer <- maybe (Answerer.unwrap seats asked) pure (paymentAnswer owed prompt (Asked.game asked))
        pure (answer, script {owing = answeredTo prompt answer (Asked.game asked) owed})
   in case answersLeft script of
        MkPick pick : rest -> case pick prompt of
          Fits answer -> pure (answer, script {answersLeft = rest})
          Waits -> unpicked
          Lapses -> answering seats script {answersLeft = rest} asked
        [] -> unpicked

-- | The script left once a prompt the tree holds is answered: less each pick
-- before the first that 'Waits' there, nothing being paid.
lapsing :: Script -> Prompt.Prompt r -> Script
lapsing script prompt = scripted (dropWhile (\(MkPick pick) -> case pick prompt of Waits -> False; _ -> True) (answersLeft script))

-- | `pid`'s priority decision answered `action`.
acting :: PlayerId.PlayerId -> Action.Action -> Pick
acting pid action = MkPick $ \prompt -> case prompt of
  Prompt.ChooseAction _ holder _ | holder == pid -> Fits action
  _ -> Waits

-- | `pid`'s declaration of attackers answered `declared`: the part `pid`
-- decides, where the team's one declaration is cut in parts (CR 805.10b,
-- Combat.declarationParts).
attacking :: PlayerId.PlayerId -> [ObjectId.ObjectId] -> Pick
attacking pid declared = MkPick $ \prompt -> case prompt of
  Prompt.DeclareAttackers decider declarer _ | declarer == pid && Decider.unwrap decider == pid -> Fits declared
  _ -> Waits

-- | `pid`'s declaration of blockers answered `declared`: the part `pid`
-- decides, where the team's one declaration is cut in parts (CR 805.10d,
-- Combat.declarationParts).
blocking :: PlayerId.PlayerId -> Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId) -> Pick
blocking pid declared = MkPick $ \prompt -> case prompt of
  Prompt.DeclareBlockers decider declarer _ _ | declarer == pid && Decider.unwrap decider == pid -> Fits declared
  _ -> Waits

-- | `pid`'s next prompt a line answers ('lined') answered by the step where
-- it may, lapsing there otherwise or at `pid`'s next priority decision.
stepping :: PlayerId.PlayerId -> Step -> Pick
stepping pid step = MkPick $ \prompt -> case lined prompt of
  Just (_, chooser, MkLined _ answers) | chooser == pid -> maybe Lapses Fits (answers step)
  _ -> case prompt of
    Prompt.ChooseAction _ holder _ | holder == pid -> Lapses
    _ -> Waits

-- | A budget whose playouts reach past the next turn, and so the attack made
-- in it: 40 prompts seldom do.
farther :: SearchBudget.SearchBudget -> SearchBudget.SearchBudget
farther budget = budget {SearchBudget.turns = max 1 (SearchBudget.turns budget), SearchBudget.prompts = max 120 (SearchBudget.prompts budget)}

-- | Whether an action activates an ability whose cost may tap a creature
-- `pid` controls (CR 602.2b) on their own turn, leaving it tapped (CR 502.3)
-- through the next while an opponent has a creature to attack with.
-- Parun.SearchSpec's Salt Road Patrol is the proof.
exposes :: PlayerId.PlayerId -> GameState.GameState -> Action.Action -> Bool
exposes pid gs action = case action of
  Action.Activate oid ability ->
    let tapping = Foldable.fold (tapPools pid oid ability gs)
        isCreature = Set.member CardType.Creature . ProjectedCharacteristics.cardTypes . flip Projection.project gs
        opposing x = maybe False (/= pid) (Projection.View.controllerOf x gs)
     in TurnRegisters.activePlayer (GameState.turn gs) == pid
          && Foldable.any isCreature tapping
          && Foldable.any (\x -> opposing x && isCreature x) (GameState.battlefield gs)
  _ -> False

-- | The actions of a priority menu worth searching: all but CR 605.3a's mana
-- abilities activated at priority, which a payment activates as it needs
-- (CR 601.2g), life paid for mana at priority (Action.PayLifeForMana), a
-- 'premature' action, a spell that 'squanders' its card whatever it targets
-- and an ability activated for nothing 'again' this turn, which nothing would
-- stop being activated forever.
options :: PlayerId.PlayerId -> GameState.GameState -> [Action.Action] -> [Action.Action]
options pid gs =
  let early = premature pid gs
   in filter $ \action -> case action of
        Action.ActivateManaAbility {} -> False
        Action.PayLifeForMana {} -> False
        -- CR 733.2a: a shortcut only does what the bot can choose itself.
        Action.RepeatPass -> False
        Action.PassAhead -> False
        _ | early action || squanders pid gs action [] -> False
        Action.Activate oid ability | again gs action -> costly pid oid ability gs
        _ -> True

-- | Whether an action would do as well later: nothing is on the stack to
-- answer, no mana is in `pid`'s pool to lose (CR 500.5), and it 'idles' or is
-- 'hasty'.
premature :: PlayerId.PlayerId -> GameState.GameState -> Action.Action -> Bool
premature pid gs =
  let calm =
        Foldable.null (TurnRegisters.stack (GameState.turn gs))
          && Foldable.all (Foldable.null . Mana.unwrap) (Map.lookup pid (GameState.manaPool gs))
      rushed = hasty pid gs
   in \action -> calm && (idles gs action || rushed action)

-- | Whether an action casts a spell or activates an ability in `pid`'s own
-- upkeep or draw step that their main phase would offer as well. The upkeep's
-- last chance before the draw (CR 504.1) stands: any action with no card left
-- to draw (CR 104.3c), and one that 'Polarity.arranges' a library. Left to the
-- playouts it ties with waiting but for luck, playing the turn out alike.
-- Parun.SearchSpec's Tiger Claws is the proof.
hasty :: PlayerId.PlayerId -> GameState.GameState -> Action.Action -> Bool
hasty pid gs =
  let turn = GameState.turn gs
      before = TurnRegisters.phase turn == Phase.Beginning BeginningStep.Upkeep
      drawn = TurnRegisters.phase turn == Phase.Beginning BeginningStep.DrawStep
      decked = Foldable.null (Map.findWithDefault mempty pid (GameState.library gs))
      early = TurnRegisters.activePlayer turn == pid && (drawn || (before && not decked))
      -- Shared by every action judged: a menu is dear.
      later = fst (Engine.Action.legalMenu pid gs {GameState.turn = turn {TurnRegisters.phase = Phase.PrecombatMain}})
      waits effects action = not (before && Foldable.any Polarity.arranges effects) && Foldable.elem action later
   in \action ->
        early && case action of
          Action.Cast oid _ _ -> waits (foldMap (Engine.Modal.allEffects . Face.spell) (Engine.Game.faceOf oid gs)) action
          Action.Activate _ ability -> waits (Engine.Modal.allEffects (ActivatedAbility.modal ability)) action
          _ -> False

-- | Whether an action pays mana alone to pump until end of turn (CR 514.2) a
-- creature neither attacking nor blocking, which it could as well do once the
-- creature is: no restriction (CR 602.5b) but a count of activations. A pump
-- of anything but its source waits for any creature to attack or block. Left
-- to the playouts it wins by scaring off an attack ('Tactics.attackers') that
-- waiting would punish. Parun.SearchSpec's Weaselback Redcap is the proof.
idles :: GameState.GameState -> Action.Action -> Bool
idles gs action = case action of
  Action.Activate oid ability ->
    let cost = ActivatedAbility.cost ability
        fighting = combatants gs
        effects = Engine.Modal.allEffects (ActivatedAbility.modal ability)
        waits effect = case Polarity.pumped effect of
          Just (ObjectRef.InSlot slot) | slot == Binding.triggerSource -> Set.notMember oid fighting
          Just _ -> Set.null fighting
          Nothing -> False
        counted restriction = case restriction of
          ActivationRestriction.TimesEachTurn _ -> True
          ActivationRestriction.TimesEver _ -> True
          _ -> False
     in Foldable.null (Cost.components cost)
          && Foldable.all counted (ActivatedAbility.restrictions ability)
          && not (Foldable.null effects)
          && Foldable.all waits effects
  _ -> False

-- | The creatures attacking or blocking (CR 508.1k, 509.1g).
combatants :: GameState.GameState -> Set.Set ObjectId.ObjectId
combatants gs =
  let combat = TurnRegisters.combat (GameState.turn gs)
   in Map.keysSet (Combat.attackers combat) <> Foldable.fold (Combat.blockers combat)

-- | Whether an action, `steps` its line so far, spends a card from `pid`'s
-- hand on a pump until end of turn (CR 514.2) of nothing it would help: no
-- creature of theirs 'relieved', or none among its targets once those are
-- known. A spell that may repay its card, or may not wait, is not judged: one
-- doing more than pump and gain life, with buyback (CR 702.27a), triggering
-- when cast, castable only at times, or with another face. One gaining life
-- stands while `pid` is in 'peril'. Left to the playouts the life outscores the card.
-- Parun.SearchSpec's Moment of Triumph is the proof.
squanders :: PlayerId.PlayerId -> GameState.GameState -> Action.Action -> [Step] -> Bool
squanders pid gs action steps =
  let repaid keyword = case keyword of
        Keyword.Buyback _ -> True
        Keyword.Cascade -> True
        _ -> False
      gaining effect = case effect of
        Effect.GainLife _ -> True
        _ -> False
      helpful effect = Monad.guard (Polarity.polarity (const True) (const False) effect == Just Polarity.Type.Helps) *> Polarity.pumped effect
      -- The recipients of each slot known, none where none was announced.
      recipientsOf step = case step of
        Targeted targets -> targets
        Announced counts -> Set.empty <$ Map.filter (== 0) counts
        _ -> Map.empty
      aimedAt = Map.unions (fmap recipientsOf steps)
   in case action of
        Action.Cast oid _ Facing.FaceUp
          | fmap Object.zone (Engine.Game.lookupObject oid gs) == Just Zone.Hand,
            Just card <- Engine.Game.cardOf oid gs,
            face :| [] <- Card.faces card,
            Foldable.null (Face.castingRestrictions face),
            Foldable.null (Face.triggeredAbilities face),
            not (Foldable.any repaid (Map.keys (Face.keywords face))),
            (gains, pumps) <- List.partition gaining (Engine.Modal.allEffects (Face.spell face)),
            Just refs@(_ : _) <- traverse helpful pumps ->
              let instant = Set.member CardType.Instant (TypeLine.types (Face.typeLine face))
                  helped = relieved instant pid gs
                  misses = Set.disjoint helped . foldMap Set.singleton . Recipient.objectOf
                  missed ref = case ref of
                    ObjectRef.InSlot slot -> maybe False (Foldable.all misses) (Map.lookup slot aimedAt)
                    _ -> False
               in (Set.null helped || Foldable.all missed refs) && (Foldable.null gains || not (peril instant pid gs))
        _ -> False

-- | The creatures `pid` controls that a pump may help now: each fighting with
-- combat damage still to come (CR 510.4), and each an object on the stack may
-- affect, targeting it or nothing. By a sorcery (`instant` False), which can't
-- wait for either, every one until combat is over.
relieved :: Bool -> PlayerId.PlayerId -> GameState.GameState -> Set.Set ObjectId.ObjectId
relieved instant pid gs =
  let turn = GameState.turn gs
      mine oid = Projection.View.controllerOf oid gs == Just pid && Set.member CardType.Creature (ProjectedCharacteristics.cardTypes (Projection.project oid gs))
      affected oid =
        Foldable.any
          ( \object ->
              let targets = Foldable.fold (Projection.View.targetSlotsOfStackObject gs object)
               in disturbs (chosenEffects object gs) && (Set.null targets || Foldable.any ((== Just oid) . Recipient.objectOf) targets)
          )
          (TurnRegisters.stack turn)
      ready oid
        | instant = (damageAhead gs && Set.member oid (combatants gs)) || affected oid
        | otherwise = TurnRegisters.phase turn /= Phase.PostcombatMain
   in Set.filter (\oid -> ready oid && mine oid) (GameState.battlefield gs)

-- | Whether this combat has a combat damage step yet to deal its damage (CR
-- 510.4): priority in one comes once it is dealt (CR 510.3).
damageAhead :: GameState.GameState -> Bool
damageAhead gs =
  let turn = GameState.turn gs
   in case TurnRegisters.phase turn of
        Phase.Combat CombatStep.CombatDamage -> Seq.lookup 0 (TurnRegisters.remaining turn) == Just (Phase.Combat CombatStep.CombatDamage)
        Phase.Combat step -> step < CombatStep.CombatDamage
        _ -> False

-- | Whether life now may matter to `pid`: the unblocked attackers and the
-- objects on the stack about to harm them may leave them less than
-- Tactics.frail, one doing so by no printed number always. An instant may wait
-- where nothing is about to; a sorcery may not.
peril :: Bool -> PlayerId.PlayerId -> GameState.GameState -> Bool
peril instant pid gs =
  let combat = TurnRegisters.combat (GameState.turn gs)
      swings = do
        Monad.guard (damageAhead gs)
        (attacker, attacked) <- Map.toList (Combat.attackers combat)
        Monad.guard (attacked == AttackTarget.OfPlayer pid && Foldable.null (Map.findWithDefault Set.empty attacker (Combat.blockers combat)))
        pure (Just (Tactics.dealt (Tactics.fighter Map.empty gs attacker)))
      cast = do
        object <- TurnRegisters.stack (GameState.turn gs)
        let effects = chosenEffects object gs
            slots = Projection.View.targetSlotsOfStackObject gs object
            sized damage = if damage > 0 then Just damage else Nothing
        if Foldable.all Set.null slots
          then Nothing <$ Monad.guard (Projection.View.controllerOf object gs /= Just pid && Foldable.any ((== Just Polarity.Type.Harms) . Polarity.polarity (const True) (const True)) effects)
          else do
            (slot, recipients) <- Map.toList slots
            Monad.guard (Foldable.any ((== Just pid) . Recipient.playerOf) recipients)
            Monad.guard (Polarity.slotPolarity slot effects == Just Polarity.Type.Harms)
            pure (sized (Polarity.damageTo slot effects))
      blows = swings <> cast
   in not (instant && Foldable.null blows)
        && maybe True (\taken -> Tactics.lifeOf pid gs - Foldable.sum taken < Tactics.frail) (sequenceA blows)

-- | Whether an action activates an ability already activated this turn (CR
-- 602.2) whose whole cost is {0}, or {X}, which X = 0 pays with nothing (CR
-- 107.3a, 118.5).
again :: GameState.GameState -> Action.Action -> Bool
again gs action = case action of
  Action.Activate oid ability ->
    let cost = ActivatedAbility.cost ability
        weightless symbol = symbol == ManaSymbol.Variable || symbol == ManaSymbol.Generic 0
     in Foldable.null (Cost.components cost)
          && Foldable.null (ActivatedAbility.costChoices ability)
          && Maybe.isNothing (ActivatedAbility.definedX ability)
          && Foldable.any (Foldable.all weightless . ManaCost.unwrap) (Cost.mana cost)
          && Foldable.any (\past -> ObjectSnapshot.object (PastActivation.source past) == oid && PastActivation.ability past == Just ability) (Turn.activationsThisTurn gs)
  _ -> False

-- | Whether `pid` could activate the ability for an {X} of 1 or more.
costly :: PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> GameState.GameState -> Bool
costly pid oid ability gs =
  let cost = ActivatedAbility.cost ability
      floored = ability {ActivatedAbility.cost = cost {Cost.components = CostComponent.VariableAtLeast 1 : Cost.components cost}}
   in Foldable.any (Foldable.elem ManaSymbol.Variable . ManaCost.unwrap) (Cost.mana cost)
        && not (Foldable.null (Activatable.announceable pid oid floored gs))

-- | A candidate among a fewest group of `pid`'s mana sources paying for every
-- payment under way ('covers'): the sources are set aside one at a time while
-- the rest still pays, those not offered first (CR 601.2g). Setting a source
-- aside claims it on the tapping axis (CR 118.3), so one whose ability does
-- not tap it is never needed; Nothing where no candidate is.
paymentSource :: PlayerId.PlayerId -> [Debt] -> NonEmpty.NonEmpty ObjectId.ObjectId -> GameState.GameState -> Maybe ObjectId.ObjectId
paymentSource pid owed candidates gs =
  let (sources, pays) = payability pid gs
      paysWithout without = covers pays owed without (Mana.unwrap (Engine.Game.poolOf pid gs))
      offered = NonEmpty.toList candidates
      others = filter (\source -> Foldable.notElem source offered) sources
      aside = Foldable.foldl' (\kept source -> if paysWithout (source : kept) then source : kept else kept) [] (others <> reverse offered)
   in Monad.guard (paysWithout []) *> Foldable.find (\source -> Foldable.notElem source aside) offered

-- | `pid`'s mana sources, and whether a pool of this mana pays a cost beside
-- every source but these. One sweep of `gs`'s board answers every question
-- (Mana.canPayCommittingGiven).
payability :: PlayerId.PlayerId -> GameState.GameState -> ([ObjectId.ObjectId], ManaCost.ManaCost -> [ObjectId.ObjectId] -> [ManaUnit.ManaUnit] -> Bool)
payability pid gs =
  let (pcs, off) = Projection.projectBoard gs
      grants = Projection.View.controlGrants gs
      swept = Engine.Mana.supplySourcesGiven Engine.Cost.manaActivations grants pcs off pid gs
      clauses = Engine.Mana.costClausesFor ManaSpending.AsProduced (Engine.Mana.sourceClauses swept) pid (PaymentSubject.ForNeither Nothing ManaNarrowing.none) gs
      sources = Engine.Mana.manaSourcesGiven Set.empty Engine.Cost.manaActivations grants pcs off (Engine.PlayerEffect.applying pid gs) pid gs
      tapped oid = Claim.MkClaim {Claim.axis = ClaimAxis.Tapping, Claim.pool = Set.singleton oid, Claim.count = 1, Claim.selection = Nothing}
      pays cost aside pool = Engine.Mana.canPayCommittingGiven (PaymentSubject.ForNeither Nothing ManaNarrowing.none) ManaSpending.AsProduced clauses swept pcs pid 0 0 [] (fmap tapped aside) cost (Engine.Mana.setPool pid (Mana.MkMana pool) gs)
   in (sources, pays)

-- | The declarations of attackers searched, from the creatures offered (CR
-- 508.1a): every subset of up to 'widest' declarations, else none, all, each
-- creature alone and all but each. The engine judges each (CR 508.1c, 508.1d).
attacks :: [ObjectId.ObjectId] -> [[ObjectId.ObjectId]]
attacks offered
  | 2 ^ Foldable.length offered <= widest = List.subsequences offered
  | otherwise = ListUtils.nubOrd ([[], offered] <> fmap pure offered <> fmap (\oid -> List.delete oid offered) offered)

-- | 'attacks', with the declaration the rules of thumb make
-- (Tactics.attackers), which more creatures than 'attacks' searches every
-- subset of may leave out, less the imprudent (Tactics.prudent): a playout
-- cut off before the swing back cannot see it.
attackChoices :: PlayerId.PlayerId -> [ObjectId.ObjectId] -> GameState.GameState -> [[ObjectId.ObjectId]]
attackChoices pid offered gs =
  let declared = Tactics.attackers pid offered gs
   in Tactics.prudent pid offered gs (ListUtils.nubOrdOn Set.fromList (attacks offered <> [filter (\oid -> Foldable.elem oid declared) offered]))

-- | 'blocks', with the declaration the rules of thumb make
-- (Tactics.blockers).
blockChoices :: PlayerId.PlayerId -> [(ObjectId.ObjectId, [ObjectId.ObjectId])] -> GameState.GameState -> [Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId)]
blockChoices pid candidates gs = ListUtils.nubOrd (blocks candidates <> [Tactics.blockers pid candidates gs])

-- | The declarations of blockers, each without the creatures it throws away
-- while `pid`'s life is in no danger: those that die to attackers left
-- standing and leave `pid` a card down, by 'undisturbed'; one illegal without
-- them (CR 509.1b-c) is dropped. All stand where blocking nothing leaves `pid`
-- less life than Tactics.frail, or where combat cannot be restarted
-- ('firstBlocks'), and one stands where `pid` could respond to it, a playout
-- judging what a trick makes of the block. Parun.SearchSpec's Spined Wurm is
-- the proof.
thrifty :: PlayerId.PlayerId -> GameState.GameState -> [Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId)] -> [Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId)]
thrifty pid gs declarations =
  let cards after = maybe 0 (\count -> Features.hand count + Features.permanents count) (Map.lookup pid (featuresOfAll after))
      standing after oid = Set.member oid (GameState.battlefield after)
      spare unblocked declared = case undisturbed pid declared gs of
        Just (False, after)
          | cards after < cards unblocked,
            kept <- Map.filterWithKey (\blocker attackers -> standing after blocker || not (Foldable.all (standing after) attackers)) declared,
            kept /= declared ->
              if Engine.Combat.legalBlockDeclaration pid kept gs then spare unblocked kept else Nothing
        _ -> Just declared
   in case undisturbed pid Map.empty gs of
        Just (_, unblocked)
          | firstBlocks pid gs && Tactics.lifeOf pid unblocked >= Tactics.frail ->
              ListUtils.nubOrd (Maybe.mapMaybe (spare unblocked) declarations)
        _ -> declarations

-- | The game as combat ends once `pid` declares these blockers (CR 509.1) and
-- every player passes, and whether `pid` had an action that 'responds'
-- before damage; Nothing where the game ends first or asks too much.
undisturbed :: PlayerId.PlayerId -> Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId) -> GameState.GameState -> Maybe (Bool, GameState.GameState)
undisturbed pid declared world =
  let go :: Int -> Bool -> Bool -> Program.Program (Asked.Asked GameState.GameState) a -> Maybe (Bool, GameState.GameState)
      go left blocked responded program = case program of
        Program.Then asked k ->
          let gs = Asked.game asked
              continuing = go (left - 1) blocked responded . k
           in case (TurnRegisters.phase (GameState.turn gs), Asked.prompt asked) of
                (Phase.Combat step, prompt)
                  | left == 0 -> Nothing
                  | otherwise -> case prompt of
                      Prompt.DeclareBlockers _ defender _ _
                        | defender == pid && not blocked -> go (left - 1) True responded (k declared)
                      Prompt.ChooseAction _ holder menu ->
                        go (left - 1) blocked (responded || (holder == pid && step == CombatStep.DeclareBlockers && Foldable.any (responds gs) (options pid gs menu))) (k Action.Pass)
                      _ -> continuing (Maybe.fromMaybe (Replay.defaultAnswer prompt) (Tactics.judged asked))
                _ -> Just (responded, gs)
        Program.Return _ -> Nothing
   in go 200 False False (State.runStateT Engine.resumeTurnBasedAction world)

-- | Whether an action could change a combat: any but a pass, and a spell or
-- ability whose every effect only has a player draw, discard, mill, or gain
-- or lose life (Polarity.polarity), as cycling's.
responds :: GameState.GameState -> Action.Action -> Bool
responds gs action =
  let telling effects = Foldable.null effects || disturbs effects
   in case action of
        Action.Pass -> False
        Action.Cast oid _ _ -> telling (foldMap (Engine.Modal.allEffects . Face.spell) (Engine.Game.faceOf oid gs))
        Action.Activate _ ability -> telling (Engine.Modal.allEffects (ActivatedAbility.modal ability))
        _ -> True

-- | Whether some effect does more than have a player draw, discard, mill, or
-- gain or lose life (Polarity.polarity).
disturbs :: [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> Bool
disturbs = Foldable.any (Maybe.isNothing . Polarity.polarity (const False) (const True))

-- | The declarations of blockers searched, from the creatures offered, each
-- with the attackers it may block (CR 509.1a-b): every one blocking at most
-- one attacker each, where there are up to 'widest', else none, each blocker
-- alone on each attacker, every blocker on each attacker, and each rotation
-- of the blockers over the attackers, every blocker blocking or one an
-- attacker, each dropping the pairs not offered. The engine judges each
-- (CR 509.1b, 509.1c).
blocks :: [(ObjectId.ObjectId, [ObjectId.ObjectId])] -> [Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId)]
blocks candidates
  | Foldable.product (fmap (toInteger . (+ 1) . Foldable.length . snd) candidates) <= toInteger widest = fmap (Map.fromList . Maybe.catMaybes) (traverse (\(blocker, blockable) -> Nothing : fmap (\attacker -> Just (blocker, Set.singleton attacker)) blockable) candidates)
  | otherwise =
      let blockers = fmap fst candidates
          attacked = ListUtils.nubOrd (Foldable.concatMap snd candidates)
          offered blocker attacker = maybe False (Foldable.elem attacker) (lookup blocker candidates)
          declared pairs =
            Map.fromList
              (fmap (Bifunctor.second Set.singleton) (filter (uncurry offered) pairs))
          rotated k = foldMap (drop k . NonEmpty.toList . NonEmpty.cycle) (NonEmpty.nonEmpty attacked)
       in ListUtils.nubOrd
            ( Map.empty
                : ( do
                      (blocker, blockable) <- candidates
                      attacker <- blockable
                      pure (Map.singleton blocker (Set.singleton attacker))
                  )
                  <> fmap (\attacker -> declared (fmap (\blocker -> (blocker, attacker)) blockers)) attacked
                  <> Foldable.concatMap (\k -> [declared (zip blockers (rotated k)), declared (zip blockers (take (Foldable.length attacked) (rotated k)))]) [0 .. Foldable.length attacked - 1]
            )

-- | The most declarations 'attacks' and 'blocks' search exhaustively, and
-- the most lines 'deepest' gives but through one step.
widest :: Int
widest = 16

-- | The most answers searched to a prompt a kept line has none for, past
-- which the playout policy answers it: a few targets among a dozen creatures
-- are hundreds of choices, each played out.
broadest :: Int
broadest = 40

-- | Whether `pid` makes the first declaration of blockers, the only one
-- Engine.resumeTurnBasedAction restarts: the first defending player's, from
-- no piles (CR 509.1, Combat.declareBlockers).
firstBlocks :: PlayerId.PlayerId -> GameState.GameState -> Bool
firstBlocks pid gs =
  let combat = TurnRegisters.combat (GameState.turn gs)
   in fmap (Engine.Game.primaryOf gs) (Maybe.listToMaybe (Combat.defenders combat)) == Just pid && Maybe.isNothing (Combat.pileBlocks combat)

-- | Whether a decision is searched: a choice among two or more at a
-- 'restartable' decision.
searchable :: Asked.Asked GameState.GameState r -> Decider.Decider -> PlayerId.PlayerId -> [a] -> Bool
searchable asked decider pid choices = Foldable.length (take 2 choices) == 2 && restartable asked decider pid

-- | Whether a decision can be asked again: the player deciding for
-- themselves (CR 724.1), in a step of the main game, where
-- Engine.resumePriority or Engine.resumeTurnBasedAction restarts it.
restartable :: Asked.Asked GameState.GameState r -> Decider.Decider -> PlayerId.PlayerId -> Bool
restartable asked decider pid =
  let gs = Asked.game asked
   in Decider.unwrap decider == pid
        && Foldable.null (Asked.enclosing asked)
        && Foldable.null (GameState.turnMarkers gs)
        && Map.null (GameState.parkedTurns gs)

-- | One playout for `pid` from a world at a decision, `restart` asking it
-- again and the `picked` answering the prompts they fit ('answering'), every
-- seat paying mana as the search bot does and answered by the budget's
-- 'Playout.Playout' otherwise, scored 'won' a win, minus it a loss, 0 a draw; a
-- playout cut off once it begins `SearchBudget.turns` turns after the
-- decision's, or after `SearchBudget.prompts` prompts, is scored by 'cut' at
-- the prompt it stopped at.
rollout :: forall m. (Monad m) => Registry.Registry m -> SearchBudget.SearchBudget -> Weights.Weights -> Game.Play m () -> Game.Type.Game Result.Result -> PlayerId.PlayerId -> [Pick] -> GameState.GameState -> Game.Play m Integer
rollout registry budget weights breathe restart pid picked world =
  let seats = Game.consulting registry (Map.fromList (fmap (\seat -> (seat, policyOf registry budget)) (Map.keys (GameState.players world))))
      final = TurnRegisters.turnNumber (GameState.turn world) + SearchBudget.turns budget
      go :: Natural.Type.Natural -> Script -> Program.Program (Asked.Asked GameState.GameState) (Result.Result, GameState.GameState) -> Game.Play m Integer
      go left script program =
        breathe >> case program of
          Program.Return (result, _) -> pure (score pid result)
          Program.Then asked k
            | left == 0 || TurnRegisters.turnNumber (GameState.turn (Asked.game asked)) > final -> pure (cut weights pid (Asked.game asked))
            | otherwise -> answering seats script asked >>= \(answer, rest) -> go (left - 1) rest (k answer)
   in go (SearchBudget.prompts budget) (scripted picked) (State.runStateT restart world)

-- | The budget's 'Playout.Playout' policy.
policyOf :: (Monad m) => Registry.Registry m -> SearchBudget.SearchBudget -> Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play m)
policyOf registry budget = case SearchBudget.playout budget of
  Playout.Random -> Game.bot registry
  Playout.Greedy -> greedy registry
  Playout.Polar -> polar registry
  Playout.Classified -> classified registry
  Playout.Tactical -> tactical registry

-- | A cut-off playout's position for `pid`: 'evaluate' squashed to its
-- expected result, 'won' times tanh (evaluate / 'won'), the logistic win
-- probability `parun fit` assumes ('Parun.Play.Fit.weighted'), held strictly
-- short of a win or a loss.
cut :: Weights.Weights -> PlayerId.PlayerId -> GameState.GameState -> Integer
cut weights pid gs =
  let squashed = round (Integer.toDouble won * tanh (Integer.toDouble (evaluate weights pid gs) / Integer.toDouble won))
   in max (1 - won) (min (won - 1) squashed)

-- | A result for `pid`.
score :: PlayerId.PlayerId -> Result.Result -> Integer
score pid result = case result of
  Result.Won winner | winner == pid -> won
  Result.Drawn -> 0
  _ -> negate won

-- | A win's score, above any cut-off playout's.
won :: Integer
won = 1000

-- | A position for `pid`: their 'features' weighted by `Weights.ours`, less
-- the highest of every other player's weighted by `Weights.theirs`.
evaluate :: Weights.Weights -> PlayerId.PlayerId -> GameState.GameState -> Integer
evaluate weights pid gs =
  let position = featuresOfAll gs
      weighed side player = dot (side weights) (Map.findWithDefault none player position)
      none = Features.MkFeatures 0 0 0 0 0 0 0
   in weighed Weights.ours pid
        - maybe
          0
          Foldable.maximum
          ( NonEmpty.nonEmpty
              (fmap (weighed Weights.theirs) (filter (\other -> other /= pid) (Map.keys position)))
          )

-- | Every player's 'features' in `played` as it stands once this turn's effects
-- end (CR 514.2), the board projected once: an effect lasting the turn
-- scores only by what it did while it lasted. Parun.SearchSpec's Llanowar
-- Behemoth is the proof.
featuresOfAll :: GameState.GameState -> Map.Map PlayerId.PlayerId Features.Features
featuresOfAll played =
  let gs = Expiry.dropAtCleanup played
      board = Projection.projectAll gs
      grants = Projection.View.controlGrants gs
   in Map.mapWithKey (\pid _ -> features board grants pid gs) (GameState.players gs)

-- | The weighted sum of a player's features.
dot :: Features.Features -> Features.Features -> Integer
dot weight count =
  Foldable.sum (fmap (\(_, field) -> field weight * field count) featureFields)

-- | Every feature, named as Parun.Codec.Features names it, in the order of
-- Features.MkFeatures's fields.
featureFields :: [(Text.Text, Features.Features -> Integer)]
featureFields =
  [ (Text.pack "life", Features.life),
    (Text.pack "hand", Features.hand),
    (Text.pack "power", Features.power),
    (Text.pack "toughness", Features.toughness),
    (Text.pack "lands", Features.lands),
    (Text.pack "permanents", Features.permanents),
    (Text.pack "manaSources", Features.manaSources)
  ]

-- | `pid`'s generic features, from the board projected and the control
-- grants of `gs`: what every player may see or count (CR 400.2, 402.3), and
-- no effect's identity.
features :: Map.Map ObjectId.ObjectId ProjectedCharacteristics.ProjectedCharacteristics -> [Projection.View.ControlGrant] -> PlayerId.PlayerId -> GameState.GameState -> Features.Features
features board grants pid gs =
  let controlled = do
        (oid, characteristics) <- Map.toList board
        Monad.guard (Projection.View.controllerOfGiven grants oid gs == Just pid)
        pure characteristics
      typed cardType = filter (Set.member cardType . ProjectedCharacteristics.cardTypes) controlled
      total stat = Foldable.sum (fmap (max 0 . Maybe.fromMaybe 0 . stat) (typed CardType.Creature))
   in Features.MkFeatures
        { Features.life = maybe 0 Player.life (Map.lookup pid (GameState.players gs)),
          Features.hand = toInteger (Foldable.length (Map.findWithDefault mempty pid (GameState.hand gs))),
          Features.power = total ProjectedCharacteristics.power,
          Features.toughness = total ProjectedCharacteristics.toughness,
          Features.lands = toInteger (Foldable.length (typed CardType.Land)),
          Features.permanents = toInteger (Foldable.length controlled),
          Features.manaSources = toInteger (Foldable.length (manaSourcesFor board grants pid gs))
        }

-- | The nonland permanents of the projected `board` giving `pid` mana turn
-- after turn: each they control with a mana ability (CR 605.1a) costing nothing
-- but tapping, untapping and mana, and adding more mana than it costs, so no
-- Lotus Petal and no Mana Cylix; and each with a triggered mana ability (CR
-- 605.1b), such as Wild Growth, that is attached to a permanent they control,
-- or that they control where it is attached to none. One tapped counts.
-- Parun.SearchSpec's mana sources are the proof.
manaSourcesFor :: Map.Map ObjectId.ObjectId ProjectedCharacteristics.ProjectedCharacteristics -> [Projection.View.ControlGrant] -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
manaSourcesFor board grants pid gs = do
  (oid, characteristics) <- Map.toList board
  Monad.guard (Set.notMember CardType.Land (ProjectedCharacteristics.cardTypes characteristics))
  let holds object = Projection.View.controllerOfGiven grants object gs == Just pid
      gains option =
        let cost = ManaOption.cost option
         in Foldable.all Engine.Cost.turnsOnly (Cost.components cost)
              && Foldable.any (\mana -> toInteger (Foldable.length (Production.yieldUnits option)) > Quantity.manaCostValue mana) (Cost.mana cost)
      taps = holds oid && Foldable.any ManaAbility.isManaAbility (ProjectedCharacteristics.activatedAbilities characteristics) && Foldable.any gains (Production.manaOptionsOfGiven board oid gs)
      triggers = Foldable.any ManaAbility.mayBeTriggeredManaAbility (ProjectedCharacteristics.triggeredAbilities characteristics) && holds (Maybe.fromMaybe oid (Engine.Game.hostOf oid gs))
  Monad.guard (taps || triggers)
  pure oid

-- | The greedy playout policy, cheap enough to answer every prompt of every
-- playout: a land played where one may be, else a permanent spell cast, else
-- another action or a pass ('greedyAction'). Every other prompt is the random
-- bot's (Game.bot), targets included. It reads only its own menu and the card
-- types of the cards on it.
greedy :: (Monad m) => Registry.Registry m -> Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play m)
greedy registry = Answerer.MkAnswerer $ \asked -> case Asked.prompt asked of
  Prompt.ChooseAction _ pid menu -> greedyAction pid (Asked.game asked) menu
  _ -> Answerer.unwrap (Game.bot registry) asked

-- | The greedy policy choosing targets by polarity: each slot's targets chosen by the
-- polarity of the effects naming it ('polarTargets'), its priority decisions
-- the greedy policy's ('greedyAction'). It reads effects' classification
-- (Parun.Play.Polarity), never their identity. Its modes and payments are
-- the random bot's ('classified' chooses them).
polar :: (Monad m) => Registry.Registry m -> Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play m)
polar registry = Answerer.MkAnswerer $ \asked -> case Asked.prompt asked of
  Prompt.ChooseAction _ pid menu -> greedyAction pid (Asked.game asked) menu
  Prompt.ChooseTargets _ chooser oid slots -> polarTargets chooser (leaning oid (stackEffects oid (Asked.game asked)) (Asked.game asked)) (Asked.game asked) slots
  _ -> Answerer.unwrap (Game.bot registry) asked

-- | The polar policy, its modes, its resolution payments and its targets
-- chosen by classification: modes by 'classifiedModes', a CR 118.12 offer at
-- a clause by 'classifiedPayment', and targets by the polarity of the chosen
-- modes' effects alone ('chosenEffects'). Every other prompt, and a mode or
-- payment no classification separates, is the polar policy's.
classified :: (Monad m) => Registry.Registry m -> Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play m)
classified registry = Answerer.MkAnswerer $ \asked -> case Asked.prompt asked of
  Prompt.ChooseModes _ chooser oid legal selection
    | Just best <- NonEmpty.nonEmpty (classifiedModes chooser oid (Asked.game asked) legal selection) -> Generator.pick best
  Prompt.ChooseToPay _ payer oid (PayOffer.AtClause mode clause) _ _
    | Just decision <- classifiedPayment payer oid mode clause (Asked.game asked) -> pure decision
  Prompt.ChooseTargets _ chooser oid slots -> polarTargets chooser (leaning oid (chosenEffects oid (Asked.game asked)) (Asked.game asked)) (Asked.game asked) slots
  _ -> Answerer.unwrap (polar registry) asked

-- | Of CR 700.2's selections over the `legal` modes, those scoring highest
-- for `chooser`, lowest where another player chooses for the object's
-- controller (CR 700.2e). A mode scores a point for each slot whose polarity
-- (over that mode's effects) some legal recipient is favoured by, from the
-- controller's side ('favouredBy'), and loses one for each polar slot none
-- is; a selection is the sum of its modes'.
classifiedModes :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Set.Set ModeIndex.ModeIndex -> ModeSelection.ModeSelection -> [Seq.Seq ModeIndex.ModeIndex]
classifiedModes chooser oid gs legal selection =
  let (kind, modals) = stackModals oid gs
      controller = Maybe.fromMaybe chooser (Projection.View.controllerOf oid gs)
      sign = if controller == chooser then 1 else -1
      slotScore effects (slot, targetSlot) = case Polarity.slotPolarity slot effects of
        Nothing -> 0
        Just polarity
          | Foldable.any (favouredBy controller gs polarity) (Target.legalRecipients kind (Just controller) oid targetSlot gs) -> 1
          | otherwise -> -1 :: Integer
      modeScore idx =
        Foldable.sum
          ( do
              modal <- modals
              mode <- Foldable.toList (Engine.Modal.modeAtIndex idx modal)
              pure (Foldable.sum (fmap (slotScore (Mode.allEffects mode)) (Map.toList (Mode.targetSlots mode))))
          )
      scored = fmap (\modes -> (sign * Foldable.sum (fmap modeScore modes), modes)) (Engine.Modal.selections legal selection)
   in case NonEmpty.nonEmpty scored of
        Nothing -> []
        Just some ->
          let top = Foldable.maximum (fmap fst some)
           in fmap snd (filter (\(worth, _) -> worth == top) scored)

-- | Whether `payer` takes the CR 118.12 offer the resolving `oid` makes at
-- `clause` of `mode`, Nothing where the classification does not separate the
-- answers. Each recipient bound to a polar slot of a clause the offer gates
-- (its own, and those naming it as `PayGate.offeredAt`) counts toward the
-- payer where its effect helps the payer's side or harms another's
-- ('favouredBy'), against them where the reverse; paying is worth what the
-- IfPaid clauses count less what the others do.
classifiedPayment :: PlayerId.PlayerId -> ObjectId.ObjectId -> ModeIndex.ModeIndex -> ClauseIndex.ClauseIndex -> GameState.GameState -> Maybe PaymentDecision.PaymentDecision
classifiedPayment payer oid mode clause gs =
  let gated =
        do
          modal <- snd (stackModals oid gs)
          m <- Foldable.toList (Engine.Modal.resolvingModeAt mode modal)
          (i, c) <- zip [0 ..] (Foldable.toList (Mode.clauses m))
          Just gate <- [Clause.payGate c]
          Monad.guard (Maybe.fromMaybe (ClauseIndex.MkClauseIndex i) (PayGate.offeredAt gate) == clause)
          pure (PayGate.branch gate, Foldable.toList (Clause.effects c))
      paying = Foldable.sum (fmap (\(branch, effects) -> (case branch of PayBranch.IfPaid _ -> 1; _ -> -1) * boon payer oid effects gs) gated)
   in case compare paying 0 of
        GT -> Just PaymentDecision.Pays
        LT -> Just PaymentDecision.Declines
        EQ -> Nothing

-- | What `effects` of the stack object `oid` do for `player`: a point for each
-- recipient bound to a polar slot that they help on `player`'s side or harm on
-- another's ('favouredBy'), less one for each the reverse.
boon :: PlayerId.PlayerId -> ObjectId.ObjectId -> [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> GameState.GameState -> Integer
boon player oid effects gs =
  Foldable.sum
    ( do
        (slot, recipients) <- Map.toList (Projection.View.targetSlotsOfStackObject gs oid)
        Just polarity <- [Polarity.slotPolarity slot effects]
        recipient <- Set.toList recipients
        pure $ case recipientSide gs recipient of
          Nothing -> 0
          Just _ -> if favouredBy player gs polarity recipient then 1 else -1
    )

-- | The classified policy with rules of thumb (Parun.Play.Tactics) for combat,
-- for what to discard, keep, sacrifice and take, and for the colour or subtype
-- to choose; its targets ranked
-- ('tacticalTargets') and what it deals them divided ('tacticalDivision'), the
-- permanents an effect has it choose by polarity ('tacticalPermanent'), its
-- spells cast dearest first ('tacticalAction') and
-- its own "may"s taken ('willingly'). Every prompt none of these answers is
-- the classified policy's.
tactical :: (Monad m) => Registry.Registry m -> Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play m)
tactical registry = Answerer.MkAnswerer $ \asked -> case Asked.prompt asked of
  Prompt.ChooseAction _ pid menu -> tacticalAction pid (Asked.game asked) menu
  Prompt.ChooseTargets _ chooser oid slots ->
    let effects = chosenEffects oid (Asked.game asked)
     in tacticalTargets chooser effects (leaning oid effects (Asked.game asked)) (Asked.game asked) slots
  Prompt.ChooseDivision _ chooser oid dividing targets
    | Just total <- case dividing of
        Dividing.Total total -> Just total
        -- All it may.
        Dividing.UpTo total -> Just total
        Dividing.Parts _ -> Nothing,
      Just division <- tacticalDivision chooser oid total targets (Asked.game asked) ->
        pure division
  Prompt.ChoosePermanent _ pid source candidates _ kind
    | Just chosen <- tacticalPermanent pid source candidates kind (Asked.game asked) -> pure chosen
  Prompt.ChooseOptional _ pid oid mode clause _ -> willingly pid oid mode clause (Asked.game asked)
  Prompt.OfferedCast {} -> mostly OptionalDecision.Exercises OptionalDecision.Declines
  Prompt.OfferedMiracleReveal {} -> mostly OptionalDecision.Exercises OptionalDecision.Declines
  Prompt.OfferedTokenCopy {} -> mostly OptionalDecision.Exercises OptionalDecision.Declines
  _
    | Just answer <- Tactics.judged asked -> pure answer
    | otherwise -> Answerer.unwrap (classified registry) asked

-- | The first answer nine times in ten, else the second, so a loop either
-- keeps going ends.
mostly :: (Monad m) => a -> a -> State.StateT Generator.Type.Generator m a
mostly usual other = fmap (\n -> if n == 0 then other else usual) (Generator.between 0 9)

-- | A printed "may" (CR 603.5): declined where the clause's effects harm its
-- chooser's side ('boon'), mostly taken where they help it or the chooser
-- controls the object offering it, else either.
willingly :: (Monad m) => PlayerId.PlayerId -> ObjectId.ObjectId -> ModeIndex.ModeIndex -> ClauseIndex.ClauseIndex -> GameState.GameState -> State.StateT Generator.Type.Generator m OptionalDecision.OptionalDecision
willingly pid oid mode (ClauseIndex.MkClauseIndex clause) gs =
  let effects =
        do
          modal <- snd (stackModals oid gs)
          m <- Foldable.toList (Engine.Modal.resolvingModeAt mode modal)
          c <- Foldable.toList (Seq.lookup (Natural.toIntSaturating clause) (Mode.clauses m))
          Foldable.toList (Clause.effects c)
   in case compare (boon pid oid effects gs) 0 of
        LT -> pure OptionalDecision.Declines
        EQ | Projection.View.controllerOf oid gs /= Just pid -> Generator.pick (OptionalDecision.Exercises :| [OptionalDecision.Declines])
        _ -> mostly OptionalDecision.Exercises OptionalDecision.Declines

-- | 'greedyAction', the permanent spell of the highest mana value cast first,
-- and no Aura with nothing on the battlefield it would favour
-- (Polarity.enchantPolarity).
tacticalAction :: (Monad m) => PlayerId.PlayerId -> GameState.GameState -> [Action.Action] -> State.StateT Generator.Type.Generator m Action.Action
tacticalAction pid gs menu =
  let creatures = filter (\oid -> Set.member CardType.Creature (ProjectedCharacteristics.cardTypes (Projection.project oid gs))) (Set.toList (GameState.battlefield gs))
      idling action = case action of
        Action.Cast oid _ _
          | Just polarity <- Polarity.enchantPolarity =<< Engine.Game.faceOf oid gs -> not (Foldable.any (favouredBy pid gs polarity . Recipient.ToCreature) creatures)
        _ -> False
      sensible = filter (not . idling) menu
      costing action = case action of
        Action.Cast oid _ _ -> let pc = Projection.project oid gs in if Foldable.any Engine.Card.isPermanentType (ProjectedCharacteristics.cardTypes pc) then ProjectedCharacteristics.manaValue pc else Nothing
        _ -> Nothing
      dearest = Foldable.maximum (Nothing : fmap costing sensible)
      narrowed = filter (\action -> let cost = costing action in Maybe.isNothing cost || cost == dearest) sensible
   in -- A land is played whatever else is offered, so nothing is judged then.
      maybe (greedyAction pid gs narrowed) Generator.pick (landPlays menu)

-- | The land plays of a priority menu (CR 305.1), which stand together, first
-- after the pass (Engine.Action.legalMenu): read no further than the action
-- after them, the rest of the menu being lazy and dear.
landPlays :: [Action.Action] -> Maybe (NonEmpty.NonEmpty Action.Action)
landPlays =
  let isPlay action = case action of
        Action.Play {} -> True
        _ -> False
   in NonEmpty.nonEmpty . takeWhile isPlay . dropWhile (not . isPlay)

-- | A priority decision: a land play (CR 305.1) at random where the menu
-- offers one, else a cast (CR 601) of a card with a permanent type (CR
-- 110.4), else one of the other 'options' or a pass, each equally likely.
-- The menu offers only what may be afforded (Engine.Cast.castableSpells).
-- Another spell waits for the random pick, cast at its first chance being
-- worse with polar targets (Playout.Polar) as well as random ones.
greedyAction :: (Monad m) => PlayerId.PlayerId -> GameState.GameState -> [Action.Action] -> State.StateT Generator.Type.Generator m Action.Action
greedyAction pid gs menu =
  let permanent oid = Foldable.any Engine.Card.isPermanentType (ProjectedCharacteristics.cardTypes (Projection.project oid gs))
      casts = do
        action@(Action.Cast oid _ _) <- menu
        Monad.guard (permanent oid)
        pure action
      rest = filter (\action -> Foldable.notElem action (Action.Pass : casts)) (options pid gs menu)
   in case (landPlays menu, NonEmpty.nonEmpty casts) of
        (Just some, _) -> Generator.pick some
        (_, Just some) -> Generator.pick some
        _ -> Generator.pick (Action.Pass :| rest)

-- | CR 601.2c's targets for `chooser`, each slot's drawn first from the
-- recipients on the side its polarity favours (`leans`, 'favouredBy'): an opponent or what an opponent controls where the slot's
-- effect harms, `chooser` or what they control where it helps. The rest of a
-- slot's count, and a slot with no polarity, is drawn at random from the
-- other recipients.
polarTargets :: (Monad m) => PlayerId.PlayerId -> (SlotName.SlotName -> Maybe Polarity.Type.Polarity) -> GameState.GameState -> Map.Map SlotName.SlotName (Natural.Type.Natural, Set.Set Recipient.Recipient) -> State.StateT Generator.Type.Generator m (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient))
polarTargets chooser leans gs =
  let choose slot (count, legal) = do
        let polarity = leans slot
            (first, second) = List.partition (\recipient -> Foldable.any (\p -> favouredBy chooser gs p recipient) polarity) (Set.toList legal)
        ahead <- Generator.shuffle first
        behind <- Generator.shuffle second
        pure (Set.fromList (List.genericTake count (ahead <> behind)))
   in Map.traverseWithKey choose

-- | The polarity of a slot of the stack object `oid`: an Aura's enchant
-- slot's (CR 303.4a) by Polarity.enchantPolarity, any other's by
-- Polarity.slotPolarity over `effects`.
leaning :: ObjectId.ObjectId -> [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> GameState.GameState -> SlotName.SlotName -> Maybe Polarity.Type.Polarity
leaning oid effects gs slot
  | slot == Engine.Card.enchantSlot = Polarity.enchantPolarity =<< Projection.View.spellFaceOf oid gs
  | otherwise = Polarity.slotPolarity slot effects

-- | CR 601.2c's targets for `chooser`, each slot's side chosen as
-- 'polarTargets' chooses it and the recipients there ranked: what an effect
-- harms, a creature its damage destroys or any other permanent by
-- Tactics.worthOf, a player its damage kills first, else below a creature
-- worth more than the damage; what it helps, by worth. On the side it does not
-- favour the least worth is taken. A slot with no polarity is drawn at random.
tacticalTargets :: (Monad m) => PlayerId.PlayerId -> [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> (SlotName.SlotName -> Maybe Polarity.Type.Polarity) -> GameState.GameState -> Map.Map SlotName.SlotName (Natural.Type.Natural, Set.Set Recipient.Recipient) -> State.StateT Generator.Type.Generator m Targets
tacticalTargets chooser effects leans gs =
  let choose slot (count, legal) = do
        shuffled <- Generator.shuffle (Set.toList legal)
        let damage = Polarity.damageTo slot effects
            priced recipient = case recipient of
              Recipient.ToPlayer pid
                | damage > 0 && damage >= Tactics.lifeOf pid gs -> 1000
                | otherwise -> 2 * damage
              Recipient.ToCreature oid
                | damage > 0 && toInteger (Damage.lethalRemaining gs oid) > damage -> 0
              _ -> maybe 0 (Tactics.worthOf gs) (Recipient.objectOf recipient)
            ordered = case leans slot of
              Nothing -> shuffled
              Just polarity ->
                let (first, second) = List.partition (favouredBy chooser gs polarity) shuffled
                 in List.sortOn (negate . priced) first <> List.sortOn priced second
        pure (Set.fromList (List.genericTake count ordered))
   in Map.traverseWithKey choose

-- | A total the stack object `oid` divides among targets (CR 601.2d), by the
-- polarity of the slot divided ('leaning'): a harmful one by
-- Tactics.dividedHarm, a helpful one 1 to each and the rest to `chooser`'s own
-- worth most; Nothing where the slot has none.
tacticalDivision :: PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Type.Natural -> NonEmpty.NonEmpty Recipient.Recipient -> GameState.GameState -> Maybe (Map.Map Recipient.Recipient Natural.Type.Natural)
tacticalDivision chooser oid total targets gs = do
  let slots = do
        modal <- snd (stackModals oid gs)
        mode <- Foldable.toList (Modal.modes modal)
        (slot, targetSlot) <- Map.toList (Mode.targetSlots mode)
        Monad.guard (Maybe.isJust (TargetSlot.divided targetSlot))
        pure slot
  polarity <- Foldable.asum (fmap (leaning oid (chosenEffects oid gs) gs) slots)
  let favoured = NonEmpty.filter (favouredBy chooser gs polarity) targets
      priced = maybe 0 (Tactics.worthOf gs) . Recipient.objectOf
      dearest = Foldable.maximumBy (Ord.comparing priced) (Maybe.fromMaybe targets (NonEmpty.nonEmpty favoured))
  pure $ case polarity of
    Polarity.Type.Harms -> Tactics.dividedHarm total targets favoured gs
    Polarity.Type.Helps -> Map.insertWith (+) dearest (Natural.minusSaturating total (Natural.length targets)) (Map.fromList (fmap (\target -> (target, 1)) (NonEmpty.toList targets)))

-- | The permanent `pid` picks for an effect of `source` to act on (CR 608.2d),
-- by the polarity of the counter put on it or of the resolving object's
-- effects toward such a pick (Polarity.choicePolarity): for a harmful one an
-- opponent's worth most, else their own worth least; for a helpful one the
-- reverse. With no polarity an opponent's worth most where every candidate is
-- an opponent's, else Nothing.
tacticalPermanent :: PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Maybe (CounterKind.CounterKind Keyword.Keyword) -> GameState.GameState -> Maybe ObjectId.ObjectId
tacticalPermanent pid source candidates kind gs =
  let resolving = Maybe.fromMaybe source (Maybe.listToMaybe (TurnRegisters.stack (GameState.turn gs)))
      polarity = maybe (Polarity.choicePolarity (chosenEffects resolving gs)) Polarity.counterKind kind
      (own, others) = Bifunctor.bimap NonEmpty.nonEmpty NonEmpty.nonEmpty (NonEmpty.partition (\oid -> recipientSide gs (Recipient.ToCreature oid) == Just pid) candidates)
      best = fmap (\some -> Tactics.dearest some gs)
      least = fmap (\some -> Tactics.spared source some gs)
   in case polarity of
        Just Polarity.Type.Harms -> Foldable.asum [best others, least own]
        Just Polarity.Type.Helps -> Foldable.asum [best own, least others]
        Nothing -> if Maybe.isNothing own then best others else Nothing

-- | Whether `recipient` is on the side `polarity` favours for `chooser`: an
-- opponent or what an opponent controls where it harms, `chooser` or what
-- they control where it helps ('recipientSide').
favouredBy :: PlayerId.PlayerId -> GameState.GameState -> Polarity.Type.Polarity -> Recipient.Recipient -> Bool
favouredBy chooser gs polarity recipient = case polarity of
  Polarity.Type.Harms -> maybe False (/= chooser) (recipientSide gs recipient)
  Polarity.Type.Helps -> recipientSide gs recipient == Just chooser

-- | The player `recipient` is or belongs to: a player, else an object's
-- controller, else its owner (CR 108.4a: a card with no controller is its
-- owner's).
recipientSide :: GameState.GameState -> Recipient.Recipient -> Maybe PlayerId.PlayerId
recipientSide gs recipient =
  let owned target = Foldable.asum [Projection.View.controllerOf target gs, fmap Object.owner (Engine.Game.lookupObject target gs)]
   in Foldable.asum [Recipient.playerOf recipient, owned =<< Recipient.objectOf recipient]

-- | The effects the stack object `oid` may carry out: an ability's every
-- mode's, a spell's face's every mode's (Engine.Modal.allEffects).
stackEffects :: ObjectId.ObjectId -> GameState.GameState -> [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)]
stackEffects oid gs = foldMap Engine.Modal.allEffects (snd (stackModals oid gs))

-- | The effects of the modes chosen for `oid` (CR 601.2b), and its shared
-- clauses', once they are bound; 'stackEffects' before.
chosenEffects :: ObjectId.ObjectId -> GameState.GameState -> [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)]
chosenEffects oid gs = case foldMap (Binding.modesOf . Object.bindings) (Engine.Game.lookupObject oid gs) of
  chosen
    | Seq.null chosen -> stackEffects oid gs
    | otherwise -> foldMap (\modal -> Engine.Modal.modesEffects chosen modal <> Foldable.toList (Mode.allEffects (Engine.Modal.sharedMode modal))) (snd (stackModals oid gs))

-- | The stack object `oid`'s kind (CR 601.2c's announcement roads) and the
-- modal payloads it may carry out: an ability's, a spell's face's.
stackModals :: ObjectId.ObjectId -> GameState.GameState -> (StackObjectKind.StackObjectKind, [Modal.Modal Card.Card (GrantedAbility.GrantedAbility Card.Card)])
stackModals oid gs = case fmap Object.source (Engine.Game.lookupObject oid gs) of
  Just (Source.OfAbility src) -> (StackObjectKind.ActivatedAbility, [ActivatedAbility.modal (ActivatedAbilitySource.ability src)])
  Just (Source.OfTrigger src) -> (StackObjectKind.TriggeredAbility, [TriggeredAbility.modal (TriggeredAbilitySource.ability src)])
  Just (Source.OfInherentTrigger src) -> (StackObjectKind.TriggeredAbility, [TriggeredAbility.modal (InherentTriggerSource.ability src)])
  _ -> (StackObjectKind.Spell, fmap Face.spell (Foldable.toList (Projection.View.spellFaceOf oid gs)))
