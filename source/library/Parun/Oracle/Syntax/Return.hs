{-# LANGUAGE Safe #-}

-- Cards moved out of graveyards and hands (CR 400.7): "return all creature cards
-- from your graveyard to the battlefield tapped", "put a land card from your hand
-- onto the battlefield", "target player shuffles their graveyard into their
-- library".
module Parun.Oracle.Syntax.Return where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import qualified Data.Functor as Functor
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Pile as Pile
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Chooser as Chooser
import qualified Parun.Types.ChosenCardInGraveyard as ChosenCardInGraveyard
import qualified Parun.Types.ChosenCardInHand as ChosenCardInHand
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.EachCardInGraveyard as EachCardInGraveyard
import qualified Parun.Types.EachCardInHiddenZone as EachCardInHiddenZone
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryAttack as EntryAttack
import qualified Parun.Types.EntryController as EntryController
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.EntryHost as EntryHost
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RandomCardInGraveyard as RandomCardInGraveyard
import qualified Parun.Types.ShuffleIntoLibrary as ShuffleIntoLibrary
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneScope as ZoneScope

type Grammar = Reference.Grammar

type Effect = Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)

type Riders = EntryRiders.EntryRiders Quantity.Quantity (GrantedAbility.GrantedAbility Card.Card)

-- | What a move takes, as the words after it depend on it.
data Taken = MkTaken
  { number :: Oracle.Filter.Number,
    -- | Whether every card is known to be yours, so that it goes to "your hand".
    yours :: Bool,
    origin :: Maybe Zone.Zone,
    ref :: ObjectRef.ObjectRef
  }
  deriving (Eq, Show)

-- | The slot holding what a card became on the battlefield, for the words after to
-- name, which no words name.
returnedSlot :: SlotName.SlotName
returnedSlot = SlotName.MkSlotName (Text.pack "returned")

-- | The graveyards of players so related to you.
related :: PlayerRelation.PlayerRelation -> ZoneScope.ZoneScope
related = ZoneScope.Scoped . PlayerScope.Related

-- | Every card a filter admits in the graveyards given.
buried :: ZoneScope.ZoneScope -> Filter.Filter Keyword.Keyword -> ObjectRef.ObjectRef
buried graveyards f = ObjectRef.EachCardInGraveyard EachCardInGraveyard.MkEachCardInGraveyard {EachCardInGraveyard.graveyards = graveyards, EachCardInGraveyard.filter = f}

-- | A reference as a move takes it.
taking :: Oracle.Filter.Number -> Bool -> Maybe Zone.Zone -> Grammar ObjectRef.ObjectRef -> Grammar Taken
taking number_ yours_ origin_ = Grammar.embed (MkTaken number_ yours_ origin_) (Just . ref)

-- | How many cards a player picks as this happens (CR 608.2d), and of what kind:
-- "a land card", "up to two creature cards".
picked :: Oracle.Filter.Number -> Grammar (HowMany.HowMany, Noun.Conjunct)
picked number_ =
  let phrase = Noun.filtered (Noun.phrase Noun.Card number_)
      exact = Grammar.embed HowMany.Exactly (\n -> case n of HowMany.Exactly q -> Just q; _ -> Nothing) Number.manifold
      ceiling_ = Grammar.embed (HowMany.UpTo . Just) (\n -> case n of HowMany.UpTo q -> q; _ -> Nothing) (Grammar.before "up to " Number.manifold)
   in case number_ of
        Oracle.Filter.Singular ->
          Grammar.choice
            [ Grammar.partial (\f -> Just (HowMany.one, f)) (\(n, f) -> Monad.guard (n == HowMany.one) *> Just f) (Cost.articled Noun.Card),
              Grammar.both (Grammar.exactly "up to one " (HowMany.UpTo (Just (Quantity.Literal 1)))) phrase
            ]
        Oracle.Filter.Plural -> Grammar.both (Grammar.after (Grammar.choice [exact, ceiling_, Grammar.exactly "any number of" (HowMany.UpTo Nothing)]) " ") phrase

numbers :: [Oracle.Filter.Number]
numbers = [Oracle.Filter.Singular, Oracle.Filter.Plural]

-- | Cards chosen, at random, or every one, from the graveyards the words after
-- them name.
untargeted :: ZoneScope.ZoneScope -> String -> Oracle.Filter.Number -> [Grammar ObjectRef.ObjectRef]
untargeted graveyards place number_ =
  let chosen (n, f) =
        ObjectRef.ChosenCardInGraveyard
          ChosenCardInGraveyard.MkChosenCardInGraveyard
            { ChosenCardInGraveyard.chooser = Chooser.TheController,
              ChosenCardInGraveyard.players = graveyards,
              ChosenCardInGraveyard.filter = f,
              ChosenCardInGraveyard.count = n,
              ChosenCardInGraveyard.total = Nothing,
              ChosenCardInGraveyard.differentIn = Set.empty
            }
      random (n, f) = ObjectRef.RandomCardInGraveyard RandomCardInGraveyard.MkRandomCardInGraveyard {RandomCardInGraveyard.players = graveyards, RandomCardInGraveyard.filter = f, RandomCardInGraveyard.count = n}
      certain = Grammar.partial (\(n, f) -> case n of HowMany.Exactly q -> Just (q, f); HowMany.UpTo _ -> Nothing) (\(q, f) -> Just (HowMany.Exactly q, f)) (picked number_)
   in [ Grammar.embed chosen (\r -> case r of ObjectRef.ChosenCardInGraveyard c -> Just (ChosenCardInGraveyard.count c, ChosenCardInGraveyard.filter c); _ -> Nothing) (Grammar.after (picked number_) place),
        Grammar.embed random (\r -> case r of ObjectRef.RandomCardInGraveyard c -> Just (RandomCardInGraveyard.count c, RandomCardInGraveyard.filter c); _ -> Nothing) (Grammar.choice [Grammar.after certain (" at random" <> place), Grammar.heard (Grammar.after certain (place <> " at random"))])
      ]

-- | Every card of a description in the graveyards the words after it name.
all_ :: ZoneScope.ZoneScope -> String -> Oracle.Filter.Number -> Grammar ObjectRef.ObjectRef
all_ graveyards place number_ =
  let determiners = case number_ of
        Oracle.Filter.Singular -> ["each "]
        Oracle.Filter.Plural -> ["all "]
      described determiner = Grammar.before determiner (arrived (Grammar.both (Grammar.after (Noun.filtered (Noun.phrase Noun.Card number_)) place) (Noun.putThere number_)))
      arrived = Grammar.partial (\(f, since) -> fmap Noun.conjunction (Noun.arriving (Noun.conjuncts f) since)) (fmap (Bifunctor.first Noun.conjunction) . Noun.arrived . Noun.conjuncts)
   in Grammar.embed (buried graveyards) (\r -> case r of ObjectRef.EachCardInGraveyard e -> Just (EachCardInGraveyard.filter e); _ -> Nothing) (Grammar.choice (fmap described determiners))

-- | Cards in graveyards, however an instruction takes them.
fromGraveyards :: Grammar Taken
fromGraveyards =
  let targets = do
        relation <- [PlayerRelation.You, PlayerRelation.Opponent, PlayerRelation.AnyPlayer]
        n <- numbers
        [taking n (relation == PlayerRelation.You) Nothing (Reference.inSlot (Reference.targetCard relation n))]
      theirs = fmap (\n -> taking n False Nothing (Reference.inSlot (Reference.targetCardOfTheirs n))) numbers
      others = do
        (relation, place) <- [(PlayerRelation.You, " from your graveyard"), (PlayerRelation.AnyPlayer, " from a graveyard"), (PlayerRelation.Opponent, " from an opponent's graveyard")]
        n <- numbers
        -- Several from "a graveyard" would all come from one.
        Monad.guard (relation == PlayerRelation.You || n == Oracle.Filter.Singular)
        fmap (taking n (relation == PlayerRelation.You) Nothing . Reference.forgetting) (untargeted (related relation) place n)
      every = do
        (relation, place) <- [(PlayerRelation.You, " from your graveyard"), (PlayerRelation.AnyPlayer, " from all graveyards")]
        n <- numbers
        [taking n (relation == PlayerRelation.You) Nothing (Grammar.admitting (const (/= buried (related PlayerRelation.AnyPlayer) (Filter.And []))) (Reference.forgetting (all_ (related relation) place n)))]
      -- A source that has left is not "~" but the card it became, "it".
      named = Grammar.choice [Grammar.admitting (\s _ -> Maybe.isNothing (Scope.departed s)) Reference.source, Grammar.admitting (\s slot -> slot == Target.selfSlot || Foldable.elem Target.selfSlot (Scope.antecedent s)) (Reference.pronoun "it")]
      itself = taking Oracle.Filter.Singular True (Just Zone.Graveyard) (Reference.inSlot (Grammar.after named " from your graveyard"))
   in Grammar.choice (targets <> theirs <> others <> every <> [itself])

-- | What a permanent that left the battlefield became (CR 400.7), whosever it is.
departed :: Grammar Taken
departed =
  let left = Grammar.admitting (\s slot -> slot == Target.becameSlot && Maybe.isJust (Scope.departed s))
      card = left (Reference.thatCalled (const [Text.pack "card"]))
   in taking Oracle.Filter.Singular False Nothing (Reference.inSlot (Grammar.choice [left (Reference.pronoun "it"), card]))

-- | Cards you pick from your hand.
fromHand :: Grammar Taken
fromHand =
  let chosen (n, f) = ObjectRef.ChosenCardInHand ChosenCardInHand.MkChosenCardInHand {ChosenCardInHand.player = Reference.you, ChosenCardInHand.filter = f, ChosenCardInHand.count = n, ChosenCardInHand.onePer = Nothing}
      held n = Grammar.embed chosen (\r -> case r of ObjectRef.ChosenCardInHand c -> Just (ChosenCardInHand.count c, ChosenCardInHand.filter c); _ -> Nothing) (Grammar.after (picked n) " from your hand")
   in Reference.forgetting (Grammar.choice (fmap (\n -> taking n True Nothing (held n)) numbers))

-- | How a card enters the battlefield, after the word: "tapped under its owner's
-- control with a +1/+1 counter on it" (CR 110.2a, CR 122.6a, CR 508.4).
riding :: Taken -> Grammar Riders
riding taken =
  let make (((((tapped, attacking), transformed), under), counters), host) =
        EntryRiders.defaultValue
          { EntryRiders.tapped = tapped,
            EntryRiders.attacking = attacking,
            EntryRiders.transformed = transformed,
            EntryRiders.under = under,
            EntryRiders.counters = maybe Map.empty (\(n, kind) -> Map.singleton (EntryCounter.unconditional kind) n) counters,
            EntryRiders.attachedTo = fmap EntryHost.Specified host
          }
      match r = do
        host <- case EntryRiders.attachedTo r of
          Nothing -> Just Nothing
          Just (EntryHost.Specified slot) -> Just (Just slot)
          Just (EntryHost.Chosen {}) -> Nothing
        counters <- case Map.toList (EntryRiders.counters r) of
          [] -> Just Nothing
          [(kind, n)] -> Just (Just (n, EntryCounter.kind kind))
          _ -> Nothing
        Just ((parts r, counters), host)
      parts r = (((EntryRiders.tapped r, EntryRiders.attacking r), EntryRiders.transformed r), EntryRiders.under r)
      status =
        Grammar.choice
          [ Grammar.exactly " tapped and attacking" (TapState.Tapped, Just EntryAttack.Chosen),
            Grammar.exactly " attacking" (TapState.Untapped, Just EntryAttack.Chosen),
            Grammar.exactly " tapped" (TapState.Tapped, Nothing),
            Grammar.exactly "" (TapState.Untapped, Nothing)
          ]
      turned = Grammar.choice [Grammar.exactly " transformed" True, Grammar.exactly "" False]
      mine = EntryController.Instructed Reference.you
      owners = case number taken of
        Oracle.Filter.Singular -> [" under its owner's control"]
        Oracle.Filter.Plural -> [" under their owners' control", " under their owner's control"]
      controlled =
        Grammar.choice
          ( (if yours taken then [Grammar.exactly "" mine, Grammar.heard (Grammar.exactly " under your control" mine)] else [Grammar.exactly " under your control" mine, Grammar.heard (Grammar.exactly "" mine)])
              <> fmap (\words_ -> Grammar.exactly words_ (EntryController.Stated Nothing)) owners
          )
      on = case number taken of
        Oracle.Filter.Singular -> [" on it"]
        Oracle.Filter.Plural -> [" on each of them", " on them"]
      countered = Grammar.choice (Grammar.exactly "" Nothing : fmap (Grammar.partial (Just . Just) id . Grammar.before " with " . Grammar.after (Grammar.choice [Cost.tallied, additional])) on)
      -- CR 303.4i, CR 301.5: what an Aura or an Equipment enters attached to.
      attached = Grammar.choice [Grammar.exactly "" Nothing, Grammar.partial (Just . Just) id (Grammar.before " attached to " (Grammar.choice [Reference.that, Reference.targetPermanent Oracle.Filter.Singular]))]
   in Grammar.embed make match (Grammar.both (Grammar.both (Grammar.both (Grammar.both status turned) controlled) countered) attached)

-- | "An additional +1/+1 counter", besides those it enters with anyway.
additional :: Grammar (Quantity.Quantity, CounterKind.CounterKind Keyword.Keyword)
additional =
  Grammar.choice
    [ Grammar.partial (\kind -> Just (Quantity.Literal 1, kind)) (\(n, kind) -> Monad.guard (n == Quantity.Literal 1) *> Just kind) (Grammar.before "an additional " (Grammar.after Cost.counterKind " counter")),
      Grammar.both (Grammar.after Number.manifold " additional ") (Grammar.after Cost.counterKind " counters")
    ]

moving :: Taken -> Zone.Zone -> LibraryPlacement.LibraryPlacement -> Riders -> Maybe SlotName.SlotName -> Effect
moving taken zone placement riders slot =
  Effect.MoveToZone
    MoveToZone.MkMoveToZone
      { MoveToZone.ref = ref taken,
        MoveToZone.zone = zone,
        MoveToZone.riders = riders,
        MoveToZone.slot = slot,
        MoveToZone.origin = origin taken,
        MoveToZone.placement = placement,
        MoveToZone.duration = Nothing,
        MoveToZone.piling = Piling.Unpiled
      }

-- | A card moved, which is a new object (CR 400.7) that the words after may name
-- in a public zone; in a hidden one they name the card it was (CR 400.7j).
naming :: Taken -> Zone.Zone -> LibraryPlacement.LibraryPlacement -> Grammar Riders -> Grammar Effect
naming taken zone placement plain =
  let make = moving taken zone placement
      hidden = Foldable.elem zone [Zone.Hand, Zone.Library]
      before_ = case ref taken of
        ObjectRef.InSlot slot -> [slot]
        _ -> []
      said rest = Foldable.any (\w -> Text.isInfixOf (Text.pack w) rest) ["it ", "it.", "its ", "itself", "them ", "them.", "they ", "their ", "that ", "those "]
      named slots s = s {Scope.antecedent = if Scope.lax s then slots else take 1 slots, Scope.befallen = [], Scope.called = fmap Text.pack ("card" : (if zone == Zone.Battlefield then ["creature", "permanent", "artifact", "land"] else [])), Scope.gathered = Nothing, Scope.plural = number taken == Oracle.Filter.Plural, Scope.trailing = False}
      after slot = named (if hidden then before_ <> foldMap pure slot else foldMap pure slot <> before_)
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens plain,
          Grammar.parse = \s t -> do
            (riders, inner, rest) <- Grammar.parse plain s t
            let slot = Monad.guard (said rest && (Scope.lax s || not hidden)) *> Just returnedSlot
            pure (make riders slot, after slot inner, rest),
          Grammar.render = \s e -> case e of
            Effect.MoveToZone m
              | make (MoveToZone.riders m) (MoveToZone.slot m) == e -> fmap (fmap (after (MoveToZone.slot m))) (Grammar.render plain s (MoveToZone.riders m))
            _ -> []
        }

entering :: String -> Taken -> Grammar Effect
entering word taken = naming taken Zone.Battlefield LibraryPlacement.defaultValue (Grammar.before word (riding taken))

-- | Where else a card is put.
elsewhere :: Taken -> String -> (Zone.Zone, LibraryPlacement.LibraryPlacement) -> Grammar Effect
elsewhere taken literal (zone, placement) = naming taken zone placement (Grammar.exactly literal EntryRiders.defaultValue)

-- | What an effect takes, in each way the words before may have named it.
told :: Effect -> [Taken]
told e = case e of
  Effect.MoveToZone m -> (\n y -> MkTaken n y (MoveToZone.origin m) (MoveToZone.ref m)) Functor.<$> numbers <*> [True, False]
  _ -> []

-- | "Return target creature card from your graveyard to the battlefield", "put a
-- land card from your hand onto the battlefield tapped", "exile target player's
-- graveyard".
move :: Pile.Manner -> Grammar Effect
move manner =
  let hand taken = fmap (\literal -> elsewhere taken literal (Zone.Hand, LibraryPlacement.defaultValue)) $ case number taken of
        _ | yours taken -> [" to your hand"]
        Oracle.Filter.Singular -> [" to its owner's hand"]
        Oracle.Filter.Plural -> [" to their owners' hands", " to their owner's hand"]
      ends = [(" on top of ", LibraryPosition.Top), (" on the bottom of ", LibraryPosition.Bottom)]
      library taken = do
        (literal, end) <- ends
        whose <- if yours taken then ["your library"] else case number taken of Oracle.Filter.Singular -> ["its owner's library"]; Oracle.Filter.Plural -> ["their owners' libraries"]
        [elsewhere taken (literal <> whose) (Zone.Library, LibraryPlacement.Stated end)]
      returned taken = Grammar.choice (entering " to the battlefield" taken : hand taken)
      -- Of your own targeted cards "return" is the word.
      own taken = case ref taken of
        ObjectRef.InSlot _ | yours taken -> Grammar.heard
        _ -> id
      put taken = Grammar.choice (own taken (entering " onto the battlefield" taken) : (Monad.guard (yours taken) *> [own taken (elsewhere taken " into your hand" (Zone.Hand, LibraryPlacement.defaultValue))]) <> library taken)
      exiled taken = elsewhere taken "" (Zone.Exile, LibraryPlacement.defaultValue)
      from :: Grammar Taken -> (Taken -> Grammar Effect) -> Grammar Effect
      from taken = Grammar.depending taken told
      laid = entering " onto the battlefield"
      moves =
        Grammar.choice
          [ Grammar.before "return " (from (Grammar.choice [fromGraveyards, departed]) returned),
            Grammar.before "put " (from fromGraveyards put),
            Grammar.before "put " (from fromHand laid),
            Grammar.before "exile " (from (Grammar.choice [fromGraveyards, whole]) exiled),
            Grammar.exactly "exile all graveyards" Effect.ExileAllGraveyards,
            Grammar.exactly "exile all cards from all graveyards" Effect.ExileAllGraveyards,
            shuffled
          ]
      -- "You may put up to two" is a choice of how many.
      counted wanted = Grammar.admitting (const ((== wanted) . bounded)) moves
   in case manner of
        Pile.Told -> moves
        Pile.Offered -> counted False
        Pile.Allowed -> Grammar.before "you may " (Grammar.choice [counted True, Reference.laxly (Grammar.partial loosen (const Nothing) (counted False))])

-- | How many cards a player picks as a move happens.
picking :: Effect -> Maybe HowMany.HowMany
picking e = case e of
  Effect.MoveToZone m -> case MoveToZone.ref m of
    ObjectRef.ChosenCardInGraveyard c -> Just (ChosenCardInGraveyard.count c)
    ObjectRef.ChosenCardInHand c -> Just (ChosenCardInHand.count c)
    _ -> Nothing
  _ -> Nothing

bounded :: Effect -> Bool
bounded e = case picking e of
  Just (HowMany.UpTo _) -> True
  _ -> False

-- | A card there is no need to take, chosen as up to one.
loosen :: Effect -> Maybe Effect
loosen e = case e of
  Effect.MoveToZone m
    | picking e == Just HowMany.one ->
        let upToOne = HowMany.UpTo (Just (Quantity.Literal 1))
         in case MoveToZone.ref m of
              ObjectRef.ChosenCardInGraveyard c -> Just (Effect.MoveToZone m {MoveToZone.ref = ObjectRef.ChosenCardInGraveyard c {ChosenCardInGraveyard.count = upToOne}})
              ObjectRef.ChosenCardInHand c -> Just (Effect.MoveToZone m {MoveToZone.ref = ObjectRef.ChosenCardInHand c {ChosenCardInHand.count = upToOne}})
              _ -> Nothing
  _ -> Nothing

-- | A whole graveyard: "target player's graveyard".
whole :: Grammar Taken
whole =
  let everything graveyards = buried graveyards (Filter.And [])
      slotted = Grammar.embed (everything . ZoneScope.InSlot) (\r -> case r of ObjectRef.EachCardInGraveyard e | ZoneScope.InSlot slot <- EachCardInGraveyard.graveyards e -> Just slot; _ -> Nothing) (Reference.possessed (Grammar.choice [Reference.targetPlayer, Reference.thatPlayer, Reference.defender]))
      graveyard =
        Grammar.choice
          [ Grammar.after slotted " graveyard",
            Grammar.exactly "your graveyard" (everything (related PlayerRelation.You)),
            Grammar.exactly "each opponent's graveyard" (everything (related PlayerRelation.Opponent))
          ]
   in taking Oracle.Filter.Plural False Nothing (Grammar.choice [graveyard, Grammar.before "all cards from " graveyard])

shuffling :: Maybe PlayerRef.PlayerRef -> ObjectRef.ObjectRef -> Effect
shuffling library r = Effect.ShuffleIntoLibrary ShuffleIntoLibrary.MkShuffleIntoLibrary {ShuffleIntoLibrary.library = library, ShuffleIntoLibrary.ref = r, ShuffleIntoLibrary.slot = Nothing}

-- | "Shuffle it into its owner's library" (CR 701.24).
shuffled :: Grammar Effect
shuffled =
  let taken e = case e of
        Effect.ShuffleIntoLibrary x -> Just (ShuffleIntoLibrary.ref x)
        _ -> Nothing
      one = Reference.inSlot (Grammar.choice [Reference.source, Reference.pronoun "it", Reference.targetPermanent Oracle.Filter.Singular, Reference.targetCard PlayerRelation.AnyPlayer Oracle.Filter.Singular])
   in Grammar.embed (shuffling Nothing) taken (Grammar.before "shuffle " (Grammar.after one " into its owner's library"))

-- | What a player shuffles into their library: "shuffles their hand and graveyard
-- into their library", after the verb and its space.
shuffles :: Bool -> PlayerRef.PlayerRef -> Grammar Effect
shuffles third who =
  let your = if third then "their" else "your"
      zones = case who of
        PlayerRef.InSlot slot -> Just (ZoneScope.InSlot slot)
        PlayerRef.Relative relation -> Just (related relation)
        _ -> Nothing
      named graveyards =
        let pile = buried graveyards (Filter.And [])
            hand = ObjectRef.EachCardInHiddenZone EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = HiddenZone.Hand, EachCardInHiddenZone.scope = graveyards, EachCardInHiddenZone.filter = Nothing}
            place = " from " <> your <> " graveyard"
         in [ Grammar.exactly (your <> " graveyard") pile,
              Grammar.exactly (your <> " hand and graveyard") (ObjectRef.AllOf (hand :| [pile])),
              Grammar.exactly (your <> " hand") hand
            ]
              <> fmap (Reference.inSlot . Reference.targetCardIn graveyards Nothing place) numbers
              <> fmap (all_ graveyards place) numbers
   in Grammar.embed
        (shuffling (Just who))
        (\e -> case e of Effect.ShuffleIntoLibrary x -> Just (ShuffleIntoLibrary.ref x); _ -> Nothing)
        (Grammar.after (Grammar.choice (foldMap named zones)) (" into " <> your <> " library"))

-- | "Each player returns all creature cards from their graveyard to the
-- battlefield", each card under its owner's control, who puts it there (CR
-- 110.2a).
returns :: PlayerRef.PlayerRef -> Grammar Effect
returns who =
  let scoped = case who of
        PlayerRef.Relative relation -> [related relation]
        _ -> []
      chosen graveyards = do
        n <- numbers
        [ Grammar.embed
            (\(count, f) -> ObjectRef.ChosenCardInGraveyard ChosenCardInGraveyard.MkChosenCardInGraveyard {ChosenCardInGraveyard.chooser = Chooser.EachInScope, ChosenCardInGraveyard.players = graveyards, ChosenCardInGraveyard.filter = f, ChosenCardInGraveyard.count = count, ChosenCardInGraveyard.total = Nothing, ChosenCardInGraveyard.differentIn = Set.empty})
            (\r -> case r of ObjectRef.ChosenCardInGraveyard c -> Just (ChosenCardInGraveyard.count c, ChosenCardInGraveyard.filter c); _ -> Nothing)
            (Grammar.after (picked n) " from their graveyard")
          ]
      subjects = do
        graveyards <- scoped
        fmap (all_ graveyards " from their graveyard") numbers <> chosen graveyards
      laying status r = moving (MkTaken Oracle.Filter.Plural True Nothing r) Zone.Battlefield LibraryPlacement.defaultValue EntryRiders.defaultValue {EntryRiders.under = EntryController.EachOwner, EntryRiders.tapped = status} Nothing
      laid = laying TapState.Untapped
      held r = moving (MkTaken Oracle.Filter.Plural True Nothing r) Zone.Hand LibraryPlacement.defaultValue EntryRiders.defaultValue Nothing
      to make verb words_ = Grammar.embed make (\e -> case e of Effect.MoveToZone m -> Just (MoveToZone.ref m); _ -> Nothing) (Grammar.before verb (Grammar.after (Grammar.choice subjects) words_))
      -- "Target player exiles a card from their graveyard" (CR 608.2d).
      removed = foldMap picks $ case who of
        PlayerRef.InSlot slot -> [(ZoneScope.InSlot slot, Chooser.BoundInSlot slot)]
        PlayerRef.Relative relation -> [(related relation, Chooser.EachInScope)]
        _ -> []
      picks (graveyards, chooser) = foldMap (\n -> [exhumed graveyards chooser n, handed n]) numbers
      exhumed graveyards chooser n =
        Grammar.embed
          (\(count, f) -> ObjectRef.ChosenCardInGraveyard ChosenCardInGraveyard.MkChosenCardInGraveyard {ChosenCardInGraveyard.chooser = chooser, ChosenCardInGraveyard.players = graveyards, ChosenCardInGraveyard.filter = f, ChosenCardInGraveyard.count = count, ChosenCardInGraveyard.total = Nothing, ChosenCardInGraveyard.differentIn = Set.empty})
          (\r -> case r of ObjectRef.ChosenCardInGraveyard c -> Just (ChosenCardInGraveyard.count c, ChosenCardInGraveyard.filter c); _ -> Nothing)
          (Grammar.after (picked n) " from their graveyard")
      handed n =
        Grammar.embed
          (\(count, f) -> ObjectRef.ChosenCardInHand ChosenCardInHand.MkChosenCardInHand {ChosenCardInHand.player = who, ChosenCardInHand.filter = f, ChosenCardInHand.count = count, ChosenCardInHand.onePer = Nothing})
          (\r -> case r of ObjectRef.ChosenCardInHand c -> Just (ChosenCardInHand.count c, ChosenCardInHand.filter c); _ -> Nothing)
          (Grammar.after (picked n) " from their hand")
      gone r = moving (MkTaken Oracle.Filter.Plural True Nothing r) Zone.Exile LibraryPlacement.defaultValue EntryRiders.defaultValue Nothing
      exiles = Grammar.embed gone (\e -> case e of Effect.MoveToZone m -> Just (MoveToZone.ref m); _ -> Nothing) (Grammar.before "exiles " (Grammar.choice removed))
      tapped = Grammar.embed (laying TapState.Tapped) (\e -> case e of Effect.MoveToZone m -> Just (MoveToZone.ref m); _ -> Nothing) (Grammar.before "returns " (Grammar.after (Grammar.choice subjects) " to the battlefield tapped"))
   in Reference.forgetting (Grammar.choice [exiles, tapped, to laid "returns " " to the battlefield", to laid "puts " " onto the battlefield", to held "returns " " to their hand"])

-- | Whom 'returns' says moves the cards of a reference.
putting :: ObjectRef.ObjectRef -> [PlayerRef.PlayerRef]
putting r =
  let holders z = case z of
        ZoneScope.Scoped (PlayerScope.Related x) -> [PlayerRef.Relative x]
        ZoneScope.InSlot slot -> [PlayerRef.InSlot slot]
        _ -> []
   in case r of
        ObjectRef.EachCardInGraveyard e -> holders (EachCardInGraveyard.graveyards e)
        ObjectRef.ChosenCardInGraveyard c -> holders (ChosenCardInGraveyard.players c)
        ObjectRef.ChosenCardInHand c -> [ChosenCardInHand.player c]
        _ -> []
