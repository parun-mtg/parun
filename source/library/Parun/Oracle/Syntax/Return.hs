{-# LANGUAGE Safe #-}

-- Cards moved out of graveyards and hands (CR 400.7): "return all creature cards
-- from your graveyard to the battlefield tapped", "put a land card from your hand
-- onto the battlefield", "each player returns all creature cards from their
-- graveyard to the battlefield".
module Parun.Oracle.Syntax.Return where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import qualified Data.Functor as Functor
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Doing as Doing
import qualified Parun.Oracle.Syntax.Exiled as Exiled
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Keyword as Syntax.Keyword
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.PhraseBook as PhraseBook
import qualified Parun.Oracle.Syntax.Picking as Picking
import qualified Parun.Oracle.Syntax.Pile as Pile
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.Chooser as Chooser
import qualified Parun.Types.ChosenCardFromAmong as ChosenCardFromAmong
import qualified Parun.Types.ChosenCardInGraveyard as ChosenCardInGraveyard
import qualified Parun.Types.ChosenCardInHand as ChosenCardInHand
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorScope as ColorScope
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.EachCardInExiledPile as EachCardInExiledPile
import qualified Parun.Types.EachCardInGraveyard as EachCardInGraveyard
import qualified Parun.Types.EachCardInHiddenZone as EachCardInHiddenZone
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EnteredZone as EnteredZone
import qualified Parun.Types.EntryAttack as EntryAttack
import qualified Parun.Types.EntryBlock as EntryBlock
import qualified Parun.Types.EntryController as EntryController
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.EntryHost as EntryHost
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.EntryWindow as EntryWindow
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RandomCardInGraveyard as RandomCardInGraveyard
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.Sacrificer as Sacrificer
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TheseDiscard as TheseDiscard
import qualified Parun.Types.Trait as Trait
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
picked number_ = pickedBy (Noun.filtered (Noun.phrase Noun.Card number_)) (Cost.articled Noun.Card) number_

-- | The same of cards described so, and with an article so.
pickedBy :: Grammar Noun.Conjunct -> Grammar Noun.Conjunct -> Oracle.Filter.Number -> Grammar (HowMany.HowMany, Noun.Conjunct)
pickedBy phrase articled number_ =
  let exact = Grammar.embed HowMany.Exactly (\n -> case n of HowMany.Exactly q -> Just q; _ -> Nothing) Number.manifold
      ceiling_ = Grammar.embed (HowMany.UpTo . Just) (\n -> case n of HowMany.UpTo q -> q; _ -> Nothing) (Grammar.before "up to " Number.manifold)
   in case number_ of
        Oracle.Filter.Singular ->
          Grammar.choice
            [ Grammar.partial (\f -> Just (HowMany.one, f)) (\(n, f) -> Monad.guard (n == HowMany.one) *> Just f) articled,
              Grammar.both (Grammar.exactly "up to one " (HowMany.UpTo (Just (Quantity.Literal 1)))) phrase
            ]
        Oracle.Filter.Plural -> Grammar.both (Grammar.after (Grammar.choice [exact, ceiling_, Grammar.exactly "any number of" (HowMany.UpTo Nothing)]) " ") phrase

numbers :: [Oracle.Filter.Number]
numbers = [Oracle.Filter.Singular, Oracle.Filter.Plural]

-- | Cards chosen, at random, or every one, from the graveyards the words after
-- them name.
untargeted :: ZoneScope.ZoneScope -> String -> Oracle.Filter.Number -> [Grammar ObjectRef.ObjectRef]
untargeted graveyards place number_ =
  let chosen different (n, f) =
        ObjectRef.ChosenCardInGraveyard
          ChosenCardInGraveyard.MkChosenCardInGraveyard
            { ChosenCardInGraveyard.chooser = Chooser.TheController,
              ChosenCardInGraveyard.players = graveyards,
              ChosenCardInGraveyard.filter = f,
              ChosenCardInGraveyard.count = n,
              ChosenCardInGraveyard.total = Nothing,
              ChosenCardInGraveyard.differentIn = different
            }
      random (n, f) = ObjectRef.RandomCardInGraveyard RandomCardInGraveyard.MkRandomCardInGraveyard {RandomCardInGraveyard.players = graveyards, RandomCardInGraveyard.filter = f, RandomCardInGraveyard.count = n}
      certain = Grammar.partial (\(n, f) -> case n of HowMany.Exactly q -> Just (q, f); HowMany.UpTo _ -> Nothing) (\(q, f) -> Just (HowMany.Exactly q, f)) (picked number_)
      -- CR 201.2b.
      apart (words_, different) = Grammar.embed (chosen different) (\r -> case r of ObjectRef.ChosenCardInGraveyard c -> Just (ChosenCardInGraveyard.count c, ChosenCardInGraveyard.filter c); _ -> Nothing) (Grammar.after (picked number_) (words_ <> place))
      -- "With total mana value X or less".
      capped =
        Grammar.partial
          (\(p, cap) -> case (chosen Set.empty p, cap) of (ObjectRef.ChosenCardInGraveyard c, Just _) -> Just (ObjectRef.ChosenCardInGraveyard c {ChosenCardInGraveyard.total = cap}); _ -> Nothing)
          (\r -> case r of ObjectRef.ChosenCardInGraveyard c -> Just ((ChosenCardInGraveyard.count c, ChosenCardInGraveyard.filter c), ChosenCardInGraveyard.total c); _ -> Nothing)
          (Grammar.after (Grammar.both (picked number_) Reference.totalled) place)
   in [ apart ("", Set.empty),
        capped,
        apart (" with different names", Set.singleton DifferentIn.Names),
        Grammar.embed random (\r -> case r of ObjectRef.RandomCardInGraveyard c -> Just (RandomCardInGraveyard.count c, RandomCardInGraveyard.filter c); _ -> Nothing) (Grammar.choice [Grammar.after certain (" at random" <> place), Scope.rarely (Grammar.after certain (place <> " at random"))])
      ]

-- | Every card of a description in the graveyards the words after it name.
all_ :: ZoneScope.ZoneScope -> String -> Oracle.Filter.Number -> Grammar ObjectRef.ObjectRef
all_ graveyards place number_ =
  let determiners = case number_ of
        Oracle.Filter.Singular -> ["each "]
        Oracle.Filter.Plural -> ["all "]
      described determiner = Grammar.before determiner (arrived (Grammar.both (Grammar.after (Noun.filtered (Noun.phrase Noun.Card number_)) place) (Noun.putThere number_)))
      arrived = Grammar.partial (\(f, since) -> Just (Noun.conjunction (Noun.conjuncts f <> foldMap pure since))) (fmap (Bifunctor.first Noun.conjunction) . Noun.arrived . Noun.conjuncts)
   in Grammar.embed (buried graveyards) (\r -> case r of ObjectRef.EachCardInGraveyard e -> Just (EachCardInGraveyard.filter e); _ -> Nothing) (Grammar.choice (fmap described determiners))

-- | Cards in graveyards, however an instruction takes them.
fromGraveyards :: Grammar Taken
fromGraveyards =
  let targets = do
        relation <- [PlayerRelation.You, PlayerRelation.Opponent, PlayerRelation.AnyPlayer]
        n <- numbers
        [taking n (relation == PlayerRelation.You) Nothing (Reference.inSlot (Reference.targetCard relation n))]
      -- Not all from one.
      several = do
        (relation, place) <- [(PlayerRelation.AnyPlayer, " from graveyards"), (PlayerRelation.Opponent, " from your opponents' graveyards")]
        [taking Oracle.Filter.Plural False Nothing (Reference.inSlot (Reference.targetCardFrom relation Nothing place Oracle.Filter.Plural))]
      kindred = [taking Oracle.Filter.Plural True Nothing Reference.kindredCards]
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
      -- "All creature cards from target player's graveyard".
      possessed =
        Grammar.embed
          (\(f, slot) -> buried (ZoneScope.InSlot slot) f)
          (\r -> case r of ObjectRef.EachCardInGraveyard e | ZoneScope.InSlot slot <- EachCardInGraveyard.graveyards e, EachCardInGraveyard.filter e /= Filter.And [] -> Just (EachCardInGraveyard.filter e, slot); _ -> Nothing)
          (Grammar.both (Grammar.before "all " (Grammar.after (Grammar.admitting (const (/= Filter.And [])) (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural))) " from ")) (Grammar.after (Reference.possessed (Grammar.choice [Reference.targetPlayer, Reference.thatPlayer, Reference.defender])) " graveyard"))
      -- "Another permanent card", than what you just sacrificed became (CR 400.7).
      another =
        let mine = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
            besides d = Filter.Not (Filter.BeforeMove (Filter.And [Filter.IsBound (Scope.done d), mine]))
            with d =
              Grammar.partial
                (\(n, f) -> Just (n, Noun.conjunction (Noun.conjuncts f <> [besides d])))
                (\(n, f) -> let fs = Noun.conjuncts f in Monad.guard (Foldable.elem (besides d) fs) *> Just (n, Noun.conjunction (List.delete (besides d) fs)))
                (Grammar.partial (\f -> Just (HowMany.one, f)) (\(n, f) -> Monad.guard (n == HowMany.one) *> Just f) (Grammar.before "another " (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Singular))))
            picks (n, f) = ObjectRef.ChosenCardInGraveyard ChosenCardInGraveyard.MkChosenCardInGraveyard {ChosenCardInGraveyard.chooser = Chooser.TheController, ChosenCardInGraveyard.players = related PlayerRelation.You, ChosenCardInGraveyard.filter = f, ChosenCardInGraveyard.count = n, ChosenCardInGraveyard.total = Nothing, ChosenCardInGraveyard.differentIn = Set.empty}
            said d = Grammar.embed picks (\r -> case r of ObjectRef.ChosenCardInGraveyard c -> Just (ChosenCardInGraveyard.count c, ChosenCardInGraveyard.filter c); _ -> Nothing) (Grammar.after (with d) " from your graveyard")
            worded s = Grammar.choice (fmap said (filter (\d -> not (Scope.carded d) && Foldable.elem (Text.pack "sacrificed") (Scope.participles d)) (Scope.deeds s)))
         in taking Oracle.Filter.Singular True Nothing (Reference.forgetting Grammar.MkGrammar {Grammar.opens = Grammar.starting ["another "], Grammar.parse = \s t -> Grammar.parse (worded s) s t, Grammar.render = \s r -> Grammar.render (worded s) s r})
   in Grammar.choice (another : targets <> several <> kindred <> theirs <> others <> every <> [taking Oracle.Filter.Plural False Nothing (Reference.forgetting possessed), itself])

-- | Cards another ability of the source has exiled (CR 607.2a).
fromExile :: Grammar Taken
fromExile =
  let chosen (n, f) = ObjectRef.ChosenPermanents (Picking.pick n f) {ChosenPermanents.zone = Zone.Exile}
      match r = case r of
        ObjectRef.ChosenPermanents c | r == chosen (ChosenPermanents.count c, ChosenPermanents.filter c) -> Just (ChosenPermanents.count c, ChosenPermanents.filter c)
        _ -> Nothing
      blindly = Exiled.drawn (Grammar.before "a " (Exiled.piled Oracle.Filter.Singular))
      from n =
        [ taking n False Nothing (Reference.inSlot (Reference.targetCardExiled n)),
          -- Cards you may not look at are taken blindly.
          Grammar.admitting (\s _ -> n == Oracle.Filter.Singular && Scope.veil s == Scope.Unseen) (taking n False Nothing (Reference.forgetting blindly)),
          Grammar.admitting (\s _ -> Scope.veil s /= Scope.Unseen) . taking n False Nothing . Reference.forgetting $ Grammar.embed chosen match (pickedBy (Exiled.described n) (Grammar.choice [Grammar.before "a " (Exiled.described n), Grammar.before "an " (Exiled.described n)]) n),
          taking n False Nothing (Reference.forgetting (Exiled.every n))
        ]
   in Grammar.choice (foldMap from numbers <> [allotted Exiled.blindly])

-- | One card chance picks among them.
allotted :: Grammar ObjectRef.ObjectRef -> Grammar Taken
allotted = taking Oracle.Filter.Singular False Nothing . Reference.forgetting

-- | Cards an instruction before moved: "a creature card put into a graveyard this
-- way".
thisWay :: Grammar Taken
thisWay =
  let one n = Grammar.choice [Doing.taken (picked n), Doing.every n]
      -- "They" are those taken.
      noted = Reference.noting (\t s -> s {Scope.plural = number t == Oracle.Filter.Plural || several (ref t)})
      several r = case r of
        ObjectRef.EachCardFromAmong _ -> True
        _ -> False
   in noted (Reference.forgetting (Grammar.choice ((\n mine -> taking n mine Nothing (one n)) Functor.<$> numbers <*> [False, True])))

-- | The cards in your graveyard with the most votes (CR 701.38b).
voted :: Grammar Taken
voted =
  let carded s = case Scope.poll s of
        Just (Scope.Objects _ nouns) -> Foldable.elem (Text.pack "card") nouns
        _ -> False
   in Reference.forgetting (Grammar.admitting (\s _ -> carded s) (taking Oracle.Filter.Plural True Nothing Reference.polled))

-- | The one such card there may be, which only then is taken, in the last words
-- given.
recovered :: String -> Grammar Taken
recovered final =
  Reference.noting (\_ s -> s {Scope.plural = False}) . Reference.forgetting . Grammar.choice $
    [ taking Oracle.Filter.Singular False Nothing (Doing.recovered final),
      taking Oracle.Filter.Singular True (Just Zone.Graveyard) (Doing.recovered (final <> " from your graveyard"))
    ]

-- | Cards you pick from your hand.
fromHand :: Grammar Taken
fromHand =
  let chosen (n, f) = ObjectRef.ChosenCardInHand ChosenCardInHand.MkChosenCardInHand {ChosenCardInHand.player = Reference.you, ChosenCardInHand.filter = f, ChosenCardInHand.count = n, ChosenCardInHand.onePer = Nothing}
      held n = Grammar.embed chosen (\r -> case r of ObjectRef.ChosenCardInHand c -> Just (ChosenCardInHand.count c, ChosenCardInHand.filter c); _ -> Nothing) (besides n)
      -- "A creature card from your hand that shares a creature type with ...". What
      -- comes before is read once, whether or not that follows.
      besides n =
        let make ((k, f), g) = (k, maybe f (\also -> Noun.conjunction (filter (/= Filter.And []) (Noun.conjuncts f) <> [also])) g)
            apart (k, f) = case List.partition (Maybe.isJust . Noun.likenessOf) (Noun.conjuncts f) of
              ([g], fs) -> [((k, Noun.conjunction fs), Just g)]
              _ -> []
            words_ = Grammar.both (Grammar.after (picked n) " from your hand") (Grammar.choice [Grammar.exactly "" Nothing, Grammar.partial (Just . Just) id (Scope.rarely (Grammar.choice [Noun.akin n, Grammar.before " " PhraseBook.descriptions]))])
         in (Grammar.partial (Just . make) (const Nothing) words_) {Grammar.render = \s x -> Foldable.concatMap (Grammar.render words_ s) ((x, Nothing) : apart x)}
      -- "Put ~ from your hand onto the battlefield", of an ability that functions there.
      itself = taking Oracle.Filter.Singular True (Just Zone.Hand) (Reference.inSlot (Grammar.after Reference.source " from your hand"))
   in Reference.forgetting (Grammar.choice (itself : fmap (\n -> taking n True Nothing (held n)) numbers))

-- | How a card enters the battlefield, after the word: "tapped under its owner's
-- control with a +1/+1 counter on it" (CR 110.2a, CR 122.6a, CR 508.4).
riding :: Bool -> Oracle.Filter.Number -> Grammar Riders
riding mine_ number_ =
  let make (((((tapped, attacking), transformed), under), counters), host) =
        EntryRiders.defaultValue
          { EntryRiders.tapped = tapped,
            EntryRiders.attacking = attacking,
            EntryRiders.transformed = transformed,
            EntryRiders.under = under,
            EntryRiders.counters = Map.fromList (fmap (\(n, kind) -> (EntryCounter.unconditional kind, n)) counters),
            EntryRiders.attachedTo = fmap (EntryHost.Specified False) host
          }
      match r = do
        host <- case EntryRiders.attachedTo r of
          Nothing -> Just Nothing
          Just (EntryHost.Specified False slot) -> Just (Just slot)
          Just (EntryHost.Specified True _) -> Nothing
          Just (EntryHost.Chosen {}) -> Nothing
        let counters = fmap (\(kind, n) -> (n, EntryCounter.kind kind)) (Map.toList (EntryRiders.counters r))
        Just ((parts r, counters), host)
      parts r = (((EntryRiders.tapped r, EntryRiders.attacking r), EntryRiders.transformed r), EntryRiders.under r)
      status =
        Grammar.choice $
          fmap
            (\(words_, tapped, attacking, transformed) -> Grammar.exactly words_ ((tapped, attacking), transformed))
            [ (" tapped and attacking", TapState.Tapped, Just EntryAttack.Chosen, False),
              (" attacking", TapState.Untapped, Just EntryAttack.Chosen, False),
              (" tapped and transformed", TapState.Tapped, Nothing, True),
              (" transformed", TapState.Untapped, Nothing, True),
              (" tapped", TapState.Tapped, Nothing, False),
              ("", TapState.Untapped, Nothing, False)
            ]
            -- CR 701.28a.
            <> [Grammar.exactly " converted" ((TapState.Untapped, Nothing), True)]
      mine = EntryController.Instructed Reference.you
      owners = case number_ of
        Oracle.Filter.Singular -> [" under its owner's control"]
        Oracle.Filter.Plural -> [" under their owners' control", " under their owner's control"]
      controlled =
        Grammar.choice
          ( (if mine_ then [Grammar.exactly "" mine, Scope.rarely (Grammar.exactly " under your control" mine)] else [Grammar.exactly " under your control" mine, Grammar.exactly "" mine])
              <> fmap (\words_ -> Grammar.exactly words_ (EntryController.Stated Nothing)) owners
          )
      on = case number_ of
        Oracle.Filter.Singular -> [" on it"]
        Oracle.Filter.Plural -> [" on each of them", " on them"]
      tallies = Grammar.listed "and" (Grammar.choice [Cost.tallied, Cost.further])
      countered = Grammar.choice (Grammar.exactly "" [] : fmap (Grammar.before " with " . Grammar.after tallies) on)
      -- CR 303.4i, CR 301.5: what an Aura or an Equipment enters attached to, which
      -- the card a creature became is not.
      attached = Grammar.choice [Grammar.exactly "" Nothing, Grammar.partial (Just . Just) id (Grammar.before " attached to " (Grammar.choice [Grammar.admitting (\s slot -> Maybe.isNothing (Scope.departed s) || Foldable.notElem slot Reference.arrivals) Reference.that, Reference.targetPermanent Oracle.Filter.Singular, Reference.targetPlayer]))]
      placed = Grammar.choice [Grammar.both status controlled, Grammar.partial (\(under, how) -> Just (how, under)) (\(how, under) -> Monad.guard (how /= ((TapState.Untapped, Nothing), False)) *> Just (under, how)) (Grammar.both controlled status)]
      plain :: Grammar Riders
      plain = Grammar.embed make match (Grammar.both (Grammar.both placed countered) attached)
      -- CR 509.4.
      guarding =
        Grammar.partial
          (\(r, slot) -> Monad.guard (Maybe.isNothing (EntryRiders.attacking r)) *> Just r {EntryRiders.blocking = Just (EntryBlock.Specified slot)})
          (\r -> case EntryRiders.blocking r of Just (EntryBlock.Specified slot) -> Just (r {EntryRiders.blocking = Nothing}, slot); _ -> Nothing)
          (Grammar.mentioning " blocking " (Grammar.both plain (Grammar.before " blocking " Reference.fought)))
   in Grammar.choice [plain, guarding]

moving :: Taken -> Zone.Zone -> LibraryPlacement.LibraryPlacement -> Riders -> Effect
moving taken zone placement riders =
  Effect.MoveToZone
    MoveToZone.MkMoveToZone
      { MoveToZone.ref = ref taken,
        MoveToZone.zone = zone,
        MoveToZone.riders = riders,
        MoveToZone.slot = Nothing,
        MoveToZone.origin = origin taken,
        MoveToZone.placement = placement,
        MoveToZone.duration = Nothing,
        MoveToZone.piling = Piling.Unpiled
      }

-- | A card put onto the battlefield, which is a new object (CR 400.7) that "it" is
-- by now.
entering :: String -> Taken -> Grammar Effect
entering word taken =
  let rise s = case ref taken of
        ObjectRef.InSlot slot -> s {Scope.risen = Just slot}
        _ -> s
   in Reference.noting (const rise) (moved taken Zone.Battlefield LibraryPlacement.defaultValue (Grammar.before word (riding (yours taken) (number taken))))

-- | "Return target creature card from your graveyard to the battlefield. That
-- creature is a black Zombie in addition to its other colors and types", which it
-- is as it enters (CR 611.2e).
garbed :: Grammar Effect -> Grammar Effect
garbed g =
  let -- "It's an artifact", and nothing else it was: its other card types are gone
      -- (CR 205.1a).
      changed kind = Seq.singleton (Modification.CardType ChangeMode.Replace kind)
      recast (e, kind) = case e of
        Effect.MoveToZone m
          | MoveToZone.zone m == Zone.Battlefield,
            Foldable.null (EntryRiders.characteristics (MoveToZone.riders m)) ->
              Just (Effect.MoveToZone m {MoveToZone.riders = (MoveToZone.riders m) {EntryRiders.characteristics = changed kind}})
        _ -> Nothing
      uncast e = case e of
        Effect.MoveToZone m | [Modification.CardType ChangeMode.Replace kind] <- Foldable.toList (EntryRiders.characteristics (MoveToZone.riders m)) -> Just (Effect.MoveToZone m {MoveToZone.riders = (MoveToZone.riders m) {EntryRiders.characteristics = Seq.empty}}, kind)
        _ -> Nothing
      replaced = Grammar.partial recast uncast (Grammar.both g (Grammar.before ". it's " (Grammar.spelled [(Text.pack "an artifact", CardType.Artifact), (Text.pack "an enchantment", CardType.Enchantment)])))
      make (e, ((), (hues, kind))) = case e of
        Effect.MoveToZone m
          | MoveToZone.zone m == Zone.Battlefield,
            Foldable.null (EntryRiders.characteristics (MoveToZone.riders m)) ->
              Just (Effect.MoveToZone m {MoveToZone.riders = (MoveToZone.riders m) {EntryRiders.characteristics = Seq.fromList ((Monad.guard (not (Foldable.null hues)) *> [Modification.Colors ColorScope.AsCharacteristic ChangeMode.InAddition (Set.fromList hues)]) <> [Modification.CreatureSubtype ChangeMode.InAddition kind])}})
        _ -> Nothing
      match e = case e of
        Effect.MoveToZone m | Just worn <- dress (Foldable.toList (EntryRiders.characteristics (MoveToZone.riders m))) -> Just (Effect.MoveToZone m {MoveToZone.riders = (MoveToZone.riders m) {EntryRiders.characteristics = Seq.empty}}, ((), worn))
        _ -> Nothing
      dress ms = case ms of
        [Modification.CreatureSubtype ChangeMode.InAddition kind] -> Just ([], kind)
        [Modification.Colors _ _ hues, Modification.CreatureSubtype _ kind] -> Just (Set.toList hues, kind)
        _ -> Nothing
      subject = Grammar.choice [Grammar.word "that creature is ", Scope.rarely (Grammar.word "it's "), Scope.rarely (Grammar.word "each of those creatures is ")]
      kinds = Grammar.spelled (Maybe.mapMaybe (\kind -> fmap (\w -> (w, kind)) (Subtype.creatureTypeWord kind)) Subtype.everyWorded)
      articled = Grammar.spelled (Maybe.mapMaybe (\kind -> fmap (\w -> (Prose.article w <> Text.pack " " <> w, kind)) (Subtype.creatureTypeWord kind)) Subtype.everyWorded)
      plainly = Grammar.partial (\kind -> Just ([], kind)) (\(hues, kind) -> Monad.guard (Foldable.null hues) *> Just kind) (Grammar.after articled " in addition to its other types")
      described = Grammar.choice [plainly, hued]
      hued = Grammar.both (Grammar.before "a " (Grammar.after (Grammar.listed "and" (Grammar.spelled (fmap (\c -> (Oracle.Filter.color c, c)) Color.five))) " ")) (Grammar.after kinds " in addition to its other colors and types")
      dressed = Grammar.partial make match (Grammar.both g (Grammar.before ". " (Grammar.both subject described)))
   in Grammar.choice [Grammar.mentioning " in addition to its other " dressed, Grammar.mentioning ". it's an " replaced, g]

-- | "Each player exiles all creature cards from their graveyard, then sacrifices
-- all creatures they control, then puts all cards they exiled this way onto the
-- battlefield", each done by all of them before the next (CR 608.2e, CR 101.4).
renewed :: Grammar [Effect]
renewed =
  let slot = SlotName.MkSlotName (Text.pack "exiled")
      every = related PlayerRelation.AnyPlayer
      moves ref_ zone from to riders = Effect.MoveToZone MoveToZone.MkMoveToZone {MoveToZone.ref = ref_, MoveToZone.zone = zone, MoveToZone.riders = riders, MoveToZone.slot = to, MoveToZone.origin = Just from, MoveToZone.placement = LibraryPlacement.defaultValue, MoveToZone.duration = Nothing, MoveToZone.piling = Piling.Unpiled}
      make (f, g) =
        [ moves (buried every f) Zone.Exile Zone.Graveyard (Just slot) EntryRiders.defaultValue,
          Effect.Sacrifice (SacrificeEffect.MkSacrificeEffect (ObjectRef.EachMatching (Noun.conjunction (Noun.conjuncts g <> [Filter.IsInZone Zone.Battlefield]))) Sacrificer.PermanentController Nothing Nothing),
          moves (ObjectRef.InSlot slot) Zone.Battlefield Zone.Exile Nothing EntryRiders.defaultValue {EntryRiders.under = EntryController.EachOwner}
        ]
      match es = case es of
        [Effect.MoveToZone m, Effect.Sacrifice x, _]
          | ObjectRef.EachCardInGraveyard c <- MoveToZone.ref m,
            ObjectRef.EachMatching g <- SacrificeEffect.ref x ->
              Just (EachCardInGraveyard.filter c, Noun.conjunction (List.delete (Filter.IsInZone Zone.Battlefield) (Noun.conjuncts g)))
        _ -> Nothing
      described kind = Noun.filtered (Noun.phrase kind Oracle.Filter.Plural)
   in Reference.forgetting . Grammar.embed make match . Grammar.mentioning " they exiled this way onto the battlefield" . Grammar.before "each player exiles all " $
        Grammar.both (Grammar.after (described Noun.Card) " from their graveyard, then sacrifices all ") (Grammar.after (described Noun.Permanent) " they control, then puts all cards they exiled this way onto the battlefield")

-- | "Each player discards their hand and returns to their hand each card they exiled
-- this way", of the hands exiled before.
regained :: Grammar [Effect]
regained =
  let everywhere = related PlayerRelation.AnyPlayer
      hands = ObjectRef.EachCardInHiddenZone EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = HiddenZone.Hand, EachCardInHiddenZone.scope = everywhere, EachCardInHiddenZone.filter = Nothing}
      back slot = ObjectRef.EachCardInExiledPile EachCardInExiledPile.MkEachCardInExiledPile {EachCardInExiledPile.pile = ExiledPile.OwnAbilities, EachCardInExiledPile.filter = Just (Filter.IsBound slot), EachCardInExiledPile.top = False, EachCardInExiledPile.departed = False}
      make slot =
        [ Effect.Discard (Discard.These TheseDiscard.MkTheseDiscard {TheseDiscard.cards = hands, TheseDiscard.discarded = Nothing}),
          moving (MkTaken Oracle.Filter.Plural False Nothing (back slot)) Zone.Hand LibraryPlacement.defaultValue EntryRiders.defaultValue
        ]
      worded slot = Reference.noting (const (Reference.reading slot)) (Grammar.exactly "each player discards their hand and returns to their hand each card they exiled this way" (make slot))
      named s = Grammar.choice (foldMap (pure . worded . fst) (Scope.exiled s))
   in Reference.forgetting Grammar.MkGrammar {Grammar.opens = Grammar.starting ["each player "], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s es -> Grammar.render (named s) s es}

moved :: Taken -> Zone.Zone -> LibraryPlacement.LibraryPlacement -> Grammar Riders -> Grammar Effect
moved taken zone placement =
  Grammar.embed
    (moving taken zone placement)
    (\e -> case e of Effect.MoveToZone m -> Just (MoveToZone.riders m); _ -> Nothing)

-- | Where else a card is put.
elsewhere :: Taken -> String -> (Zone.Zone, LibraryPlacement.LibraryPlacement) -> Grammar Effect
elsewhere taken literal (zone, placement) =
  let -- "That card" is one in exile, which another slot holds.
      called s = if zone == Zone.Exile then s {Scope.called = []} else s
   in Reference.noting (const called) (moved taken zone placement (Grammar.exactly literal EntryRiders.defaultValue))

-- | Whether the description says the cards in exile are yours.
kept :: Taken -> Bool
kept taken = case ref taken of
  ObjectRef.ChosenPermanents c -> Foldable.elem Exiled.owned (Noun.conjuncts (ChosenPermanents.filter c))
  ObjectRef.EachCardInExiledPile p -> Foldable.any (Foldable.elem Exiled.owned . Noun.conjuncts) (EachCardInExiledPile.filter p)
  _ -> False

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
        _ | kept taken -> [" to your hand"]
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
        ObjectRef.InSlot _ | yours taken -> Scope.rarely
        _ -> id
      put taken = Grammar.choice (own taken (entering " onto the battlefield" taken) : (Monad.guard (yours taken) *> [own taken (elsewhere taken " into your hand" (Zone.Hand, LibraryPlacement.defaultValue))]) <> library taken)
      -- Of cards in exile, whose owners may be several.
      restored taken =
        Grammar.choice $
          entering " onto the battlefield" taken : do
            (zone, one, many) <- [(Zone.Hand, "hand", "hands"), (Zone.Graveyard, "graveyard", "graveyards")]
            words_ <- case number taken of
              _ | kept taken -> [" into your " <> one]
              Oracle.Filter.Singular -> [" into its owner's " <> one]
              Oracle.Filter.Plural -> [" into their owners' " <> many, " into their owner's " <> one]
            [elsewhere taken words_ (zone, LibraryPlacement.defaultValue)]
      exiled taken = elsewhere taken "" (Zone.Exile, LibraryPlacement.defaultValue)
      from :: Grammar Taken -> (Taken -> Grammar Effect) -> Grammar Effect
      from taken = Grammar.depending taken told
      laid = entering " onto the battlefield"
      moves =
        Grammar.choice
          [ Grammar.before "return " (from fromGraveyards returned),
            Grammar.before "put " (from fromGraveyards put),
            Grammar.before "put " (from fromHand laid),
            Grammar.before "return " (from fromExile returned),
            Grammar.before "return " (from namesakes returned),
            alike,
            Grammar.before "return " (from fromExile (\taken -> elsewhere taken (case number taken of Oracle.Filter.Singular -> " to its owner's graveyard"; Oracle.Filter.Plural -> " to their owners' graveyards") (Zone.Graveyard, LibraryPlacement.defaultValue))),
            -- "Choose a card at random exiled with ~ and put that card into its
            -- owner's hand".
            Grammar.choice (fmap (\(joint, heard) -> heard (Grammar.before "choose " (from (allotted (Grammar.after Exiled.blindly joint)) restored))) [(" and put that card", id), (" and put it", Scope.rarely), (". put that card", Scope.rarely)]),
            Grammar.before "put " (from fromExile restored),
            Grammar.before "exile " (from (Grammar.choice [fromGraveyards, whole]) exiled),
            Grammar.before "return " (from thisWay returned),
            Grammar.before "return " (from voted returned),
            Grammar.before "put " (from thisWay laid),
            Grammar.before "exile " (from thisWay exiled),
            from (recovered "return it") returned,
            from (recovered "put it") laid,
            Scope.rarely foremost,
            -- Said no other way.
            Reference.forgetting . Grammar.choice $ fmap (first "return to your hand " Zone.Hand . fallen " in your graveyard that you cycled or discarded this turn" (interredThisTurn Set.empty True)) numbers,
            -- A card chosen in your graveyard, or the source where its ability
            -- functions there.
            Grammar.before "return " (from chosen returned),
            Scope.rarely (Grammar.before "put " (from chosen put)),
            Grammar.before "return " (from remaining returned),
            Grammar.before "put " (from remaining (Grammar.choice . library)),
            Grammar.exactly "put your commander into your hand from the command zone" (moving commander Zone.Hand LibraryPlacement.defaultValue EntryRiders.defaultValue),
            Grammar.before "put " (from (taking Oracle.Filter.Singular True Nothing (Reference.forgetting (Grammar.exactly "a commander you own from the command zone" (ref commander)))) laid),
            Grammar.exactly "exile all graveyards" Effect.ExileAllGraveyards,
            Grammar.exactly "exile all opponents' graveyards" (moving (MkTaken Oracle.Filter.Plural False Nothing (buried (related PlayerRelation.Opponent) (Filter.And []))) Zone.Exile LibraryPlacement.defaultValue EntryRiders.defaultValue),
            Grammar.exactly "exile all cards from all graveyards" Effect.ExileAllGraveyards
          ]
      interred s slot = Scope.interred s == Just (slot, True) && Scope.adrift s /= Just slot && Maybe.isNothing (Scope.exiled s)
      said n literals = taking n True Nothing (Reference.inSlot (Grammar.admitting interred (Grammar.choice (fmap (Reference.anaphor n) literals))))
      -- What a player chose in a graveyard, not yours.
      elected s slot = Scope.interred s == Just (slot, False) && Foldable.notElem slot (Scope.targeted s) && Scope.adrift s /= Just slot
      picked_ n literals = taking n False Nothing (Reference.inSlot (Grammar.admitting elected (Grammar.choice (fmap (Reference.anaphor n) literals))))
      chosen =
        Grammar.choice
          [ picked_ Oracle.Filter.Singular ["that card"],
            picked_ Oracle.Filter.Plural ["those cards"],
            taking Oracle.Filter.Plural True Nothing (Reference.inSlot (Grammar.admitting (\s slot -> interred s slot && Foldable.notElem slot (Scope.targeted s)) (Reference.anaphor Oracle.Filter.Plural "each card chosen this way"))),
            said Oracle.Filter.Singular ["it", "that card"],
            said Oracle.Filter.Plural ["them", "those cards"],
            Scope.rarely (said Oracle.Filter.Plural ["the chosen cards"]),
            Scope.rarely (taking Oracle.Filter.Singular True Nothing (Reference.inSlot (Grammar.after (Grammar.admitting interred (Reference.pronoun "that card")) " from your graveyard"))),
            taking Oracle.Filter.Singular True (Just Zone.Graveyard) (Reference.inSlot (Grammar.admitting (\s _ -> Foldable.all Maybe.isNothing [Scope.departed s, Scope.adrift s, fmap fst (Scope.exiled s)]) Reference.source))
          ]
      -- "Return to your hand all creature cards in your graveyard that were put
      -- there this turn", saying first where they go.
      foremost =
        Reference.forgetting . Grammar.choice $
          foldMap (\n -> [first "return to your hand " Zone.Hand (mine n), first "return to the battlefield " Zone.Battlefield (mine n), first "put onto the battlefield under your control " Zone.Battlefield (anyones n)]) numbers
      first literal zone r = Grammar.embed (\x -> moving (MkTaken Oracle.Filter.Plural True Nothing x) zone LibraryPlacement.defaultValue EntryRiders.defaultValue) (\e -> case e of Effect.MoveToZone m -> Just (MoveToZone.ref m); _ -> Nothing) (Grammar.before literal r)
      mine n = Grammar.choice [fallen (verb n <> " put into your graveyard from the battlefield this turn") (interredThisTurn (Set.singleton Zone.Battlefield) False) n, all_ (related PlayerRelation.You) " in your graveyard" n, Reference.inSlot (Reference.targetCardFrom PlayerRelation.You Nothing " in your graveyard" n)]
      verb n = case n of
        Oracle.Filter.Singular -> " that was"
        Oracle.Filter.Plural -> " that were"
      anyones n = Grammar.choice [all_ (related PlayerRelation.AnyPlayer) " in all graveyards" n, all_ (related PlayerRelation.Opponent) " in your opponents' graveyards" n]
      -- "You may put up to two" is a choice of how many.
      counted wanted = Grammar.admitting (const ((== wanted) . bounded)) moves
   in case manner of
        Pile.Told -> moves
        Pile.Offered -> counted False
        Pile.Allowed -> Grammar.choice [Grammar.before "you may " (Grammar.choice [counted True, Reference.laxly (Grammar.partial loosen (const Nothing) (counted False))]), gleaned]

-- | It came to be in a graveyard this turn, from there or discarded (CR 701.9a).
interredThisTurn :: Set.Set Zone.Zone -> Bool -> Noun.Conjunct
interredThisTurn from discarded = Filter.EnteredThisTurn EnteredZone.MkEnteredZone {EnteredZone.from = from, EnteredZone.to = Zone.Graveyard, EnteredZone.window = EntryWindow.ThisTurn, EnteredZone.under = Nothing, EnteredZone.discarded = discarded}

-- | "Turn the exiled card face up. If it's a creature card, put it onto the
-- battlefield under your control", of what another ability of the source exiled
-- (CR 607.2a).
unveiled :: Grammar [Effect]
unveiled =
  Reference.forgetting . Grammar.exactly "turn the exiled card face up. if it's a creature card, put it onto the battlefield under your control" $
    [ Effect.TurnFaceUp (PhraseBook.exiledWith Nothing),
      PhraseBook.moving Zone.Battlefield (PhraseBook.exiledWith (Just (Filter.HasCardType CardType.Creature))) Nothing LibraryPlacement.defaultValue
    ]

-- | Every card of a description in your graveyard, with what the words after it
-- say of when it was put there.
fallen :: String -> Noun.Conjunct -> Oracle.Filter.Number -> Grammar ObjectRef.ObjectRef
fallen literal arrival number_ =
  let determiner = case number_ of
        Oracle.Filter.Singular -> "each "
        Oracle.Filter.Plural -> "all "
      yours_ fs = buried (related PlayerRelation.You) (Noun.conjunction (fs <> [arrival]))
      match r = case r of
        ObjectRef.EachCardInGraveyard e | fs <- Noun.conjuncts (EachCardInGraveyard.filter e), Foldable.elem arrival fs -> Just (filter (/= arrival) fs)
        _ -> Nothing
   in Grammar.embed yours_ match (Grammar.before determiner (Grammar.after (Noun.phrase Noun.Card number_) literal))

-- | "Return two of them at random to the battlefield", "an opponent chooses one
-- of them. Return that card to your hand", of cards targeted in your graveyard,
-- those not taken being "the other" after; or "an opponent chooses two of them.
-- Leave the chosen cards in your graveyard and put the rest into your hand" (CR
-- 608.2d).
divided :: Grammar Effect
divided =
  let them = Grammar.admitting (\s slot -> Scope.interred s == Just (slot, True) && Scope.adrift s /= Just slot && Maybe.isNothing (Scope.exiled s)) (Reference.pronouns "them")
      count = Grammar.choice [Grammar.exactly "one" 1, Number.several]
      some = Grammar.both (Grammar.after count " of ") them
      take_ zone change (n, slot) = moving (MkTaken Oracle.Filter.Plural True Nothing (ObjectRef.ChosenCardFromAmong (change (Pile.amongst slot (HowMany.Exactly (Quantity.Literal n)) (Filter.And []))))) zone LibraryPlacement.defaultValue EntryRiders.defaultValue
      match e = case e of
        Effect.MoveToZone m | ObjectRef.ChosenCardFromAmong c <- MoveToZone.ref m, HowMany.Exactly (Quantity.Literal n) <- ChosenCardFromAmong.count c -> Just (n, ChosenCardFromAmong.slot c)
        _ -> Nothing
      opposed c = c {ChosenCardFromAmong.chooser = PlayerRef.Relative PlayerRelation.Opponent}
      parted = Reference.noting (\e s -> maybe s (\(_, slot) -> s {Scope.worded = [([Text.pack "the other"], slot)], Scope.antecedent = [], Scope.called = []}) (match e))
   in Grammar.choice
        [ parted (Grammar.embed (take_ Zone.Battlefield (\c -> c {ChosenCardFromAmong.selection = CardSelection.AtRandom})) match (Grammar.before "return " (Grammar.after some " at random to the battlefield"))),
          parted (Grammar.embed (take_ Zone.Hand opposed) match (Grammar.before "an opponent chooses " (Grammar.after (Grammar.admitting (const ((== 1) . fst)) some) ". return that card to your hand"))),
          Reference.forgetting (Grammar.embed (take_ Zone.Hand (\c -> (opposed c) {ChosenCardFromAmong.rest = True})) match (Grammar.before "an opponent chooses " (Grammar.after (Grammar.admitting (const ((> 1) . fst)) some) ". leave the chosen cards in your graveyard and put the rest into your hand")))
        ]

-- | "The other", of two parts of the cards in your graveyard 'divided' took one
-- of: the one still there.
remaining :: Grammar Taken
remaining =
  let there s = Foldable.any (Foldable.elem (Text.pack "the other") . fst) (Scope.worded s) && Foldable.any snd (Scope.interred s)
   in taking Oracle.Filter.Singular True (Just Zone.Graveyard) (Reference.inSlot (Grammar.admitting (\s _ -> there s) Reference.asWorded))

-- | "Target creature card and all other cards with the same name as that card
-- from your graveyard" (CR 201.2a).
namesakes :: Grammar Taken
namesakes =
  let target = Reference.targetCardFrom PlayerRelation.You Nothing "" Oracle.Filter.Singular
      others = Grammar.before " and all other " (Grammar.after (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural)) " from your graveyard")
      make (slot, f) = buried (related PlayerRelation.You) (Filter.Or [Filter.IsBound slot, f])
      named (slot, f) = Foldable.elem (Just (Anchor.Bound Nothing slot)) (fmap Noun.namesakeOf (Noun.conjuncts f))
   in taking Oracle.Filter.Plural True Nothing . Reference.forgetting $
        Grammar.embed make (\r -> case r of ObjectRef.EachCardInGraveyard e | Filter.Or [Filter.IsBound slot, f] <- EachCardInGraveyard.filter e -> Just (slot, f); _ -> Nothing) (Grammar.admitting (const named) (Grammar.both target others))

-- | "Exile target nonland card from a graveyard, all other cards from graveyards
-- with the same name as that card, and all permanents with that name", the target
-- having its own name.
alike :: Grammar Effect
alike =
  let named slot = Filter.Shares Trait.Name (Anchor.Bound Nothing slot)
      everywhere slot = ObjectRef.AllOf (buried (related PlayerRelation.AnyPlayer) (named slot) NonEmpty.:| [ObjectRef.EachMatching (named slot)])
      gone slot = moving (MkTaken Oracle.Filter.Plural False Nothing (everywhere slot)) Zone.Exile LibraryPlacement.defaultValue EntryRiders.defaultValue
   in Reference.forgetting . Grammar.embed gone (\e -> case e of Effect.MoveToZone m | ObjectRef.AllOf (_ NonEmpty.:| [ObjectRef.EachMatching (Filter.Shares _ (Anchor.Bound Nothing slot))]) <- MoveToZone.ref m -> Just slot; _ -> Nothing) $
        Grammar.before "exile " (Grammar.after (Reference.targetCard PlayerRelation.AnyPlayer Oracle.Filter.Singular) ", all other cards from graveyards with the same name as that card, and all permanents with that name")

-- | "You may exile a creature or planeswalker card from each graveyard": one or
-- none out of each.
gleaned :: Grammar Effect
gleaned =
  let make f = moving (MkTaken Oracle.Filter.Plural False Nothing (each f)) Zone.Exile LibraryPlacement.defaultValue EntryRiders.defaultValue
      each f = ObjectRef.ChosenCardInGraveyard ChosenCardInGraveyard.MkChosenCardInGraveyard {ChosenCardInGraveyard.chooser = Chooser.TheControllerInEach, ChosenCardInGraveyard.players = related PlayerRelation.AnyPlayer, ChosenCardInGraveyard.filter = f, ChosenCardInGraveyard.count = HowMany.UpTo (Just (Quantity.Literal 1)), ChosenCardInGraveyard.total = Nothing, ChosenCardInGraveyard.differentIn = Set.empty}
   in Reference.forgetting . Grammar.embed make (\e -> case e of Effect.MoveToZone m | ObjectRef.ChosenCardInGraveyard c <- MoveToZone.ref m -> Just (ChosenCardInGraveyard.filter c); _ -> Nothing) $
        Grammar.before "you may exile " (Grammar.after (Cost.articled Noun.Card) " from each graveyard")

-- | "Your commander", in the command zone, and one of them where there are two
-- (CR 903.3).
commander :: Taken
commander =
  MkTaken
    { number = Oracle.Filter.Singular,
      yours = True,
      origin = Nothing,
      ref = ObjectRef.ChosenPermanents (Picking.pick (HowMany.Exactly (Quantity.Literal 1)) Noun.commander) {ChosenPermanents.zone = Zone.Command}
    }

-- | How many cards a player picks as a move happens.
picking :: Effect -> Maybe HowMany.HowMany
picking e = case e of
  Effect.MoveToZone m -> case MoveToZone.ref m of
    ObjectRef.ChosenCardInGraveyard c -> Just (ChosenCardInGraveyard.count c)
    ObjectRef.ChosenCardInHand c -> Just (ChosenCardInHand.count c)
    ObjectRef.ChosenCardFromAmong c -> Just (ChosenCardFromAmong.count c)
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
              ObjectRef.ChosenCardFromAmong c -> Just (Effect.MoveToZone m {MoveToZone.ref = ObjectRef.ChosenCardFromAmong c {ChosenCardFromAmong.count = upToOne}})
              _ -> Nothing
  _ -> Nothing

-- | A whole graveyard: "target player's graveyard".
whole :: Grammar Taken
whole =
  let everything graveyards = buried graveyards (Filter.And [])
      slotted = Grammar.embed (everything . ZoneScope.InSlot) (\r -> case r of ObjectRef.EachCardInGraveyard e | ZoneScope.InSlot slot <- EachCardInGraveyard.graveyards e -> Just slot; _ -> Nothing) (Reference.possessed (Grammar.choice [Reference.targetPlayer, Reference.thatPlayer, Reference.defender]))
      -- "Its controller's", of what has left.
      possessed =
        Grammar.partial
          (\p -> case p of PlayerRef.HolderOfBound Holder.Controller Hop.Itself slot -> Just (everything (ZoneScope.ControllerOfBound slot Nothing)); _ -> Nothing)
          (\r -> case r of ObjectRef.EachCardInGraveyard e | ZoneScope.ControllerOfBound slot Nothing <- EachCardInGraveyard.graveyards e -> Just (PlayerRef.HolderOfBound Holder.Controller Hop.Itself slot); _ -> Nothing)
          Reference.possessor
      graveyard =
        Grammar.choice
          [ Grammar.after slotted " graveyard",
            Grammar.after possessed " graveyard",
            Grammar.exactly "your graveyard" (everything (related PlayerRelation.You)),
            Grammar.exactly "each opponent's graveyard" (everything (related PlayerRelation.Opponent))
          ]
   in taking Oracle.Filter.Plural False Nothing (Grammar.choice [graveyard, Grammar.before "all cards from " graveyard])

-- | "Each player returns all creature cards from their graveyard to the
-- battlefield", each card under its owner's control, who puts it there (CR
-- 110.2a).
returns :: PlayerRef.PlayerRef -> Grammar Effect
returns who =
  let scoped = case who of
        PlayerRef.Relative relation -> [related relation]
        PlayerRef.EachInSlot slot -> [ZoneScope.InSlot slot]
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
      laying status r = moving (MkTaken Oracle.Filter.Plural True Nothing r) Zone.Battlefield LibraryPlacement.defaultValue EntryRiders.defaultValue {EntryRiders.under = EntryController.EachOwner, EntryRiders.tapped = status}
      laid = laying TapState.Untapped
      held r = moving (MkTaken Oracle.Filter.Plural True Nothing r) Zone.Hand LibraryPlacement.defaultValue EntryRiders.defaultValue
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
      gone r = moving (MkTaken Oracle.Filter.Plural True Nothing r) Zone.Exile LibraryPlacement.defaultValue EntryRiders.defaultValue
      -- "Target opponent exiles a creature they control".
      yielded = case who of
        PlayerRef.InSlot slot ->
          let choosing s = s {Scope.chooser = Just slot}
              theirs = Filter.HeldByBound Holder.Controller slot
              picks_ = Grammar.admitting (const (Foldable.elem theirs . Noun.conjuncts . snd)) Picking.numbers
              after_ g = g {Grammar.parse = \s t -> fmap (\(r, after, rest) -> (r, after {Scope.chooser = Scope.chooser s}, rest)) (Grammar.parse g (choosing s) t), Grammar.render = \s r -> fmap (fmap (\after -> after {Scope.chooser = Scope.chooser s})) (Grammar.render g (choosing s) r)}
           in [after_ (Grammar.embed (\(n, f) -> ObjectRef.ChosenPermanents (Picking.pick n f) {ChosenPermanents.chooser = PlayerRef.EachInSlot slot}) (\r -> case r of ObjectRef.ChosenPermanents c -> Just (ChosenPermanents.count c, ChosenPermanents.filter c); _ -> Nothing) picks_)]
        _ -> []
      exiles = Grammar.embed gone (\e -> case e of Effect.MoveToZone m -> Just (MoveToZone.ref m); _ -> Nothing) (Grammar.before "exiles " (Grammar.choice (removed <> yielded)))
      tapped = Grammar.embed (laying TapState.Tapped) (\e -> case e of Effect.MoveToZone m -> Just (MoveToZone.ref m); _ -> Nothing) (Grammar.before "returns " (Grammar.after (Grammar.choice subjects) " to the battlefield tapped"))
      -- What the source's own abilities exiled of each player's (CR 607.2a).
      linked = do
        Monad.guard (who == PlayerRef.Relative PlayerRelation.AnyPlayer)
        let pile = ObjectRef.EachCardInExiledPile (EachCardInExiledPile.MkEachCardInExiledPile ExiledPile.OwnAbilities Nothing False False)
            all_exiled = Grammar.choice [Grammar.word ("all cards they own exiled with " <> Reference.self), Exiled.itselfAfter "all cards they own"]
        [ Grammar.partial (const (Just (laid pile))) (\e -> Monad.guard (e == laid pile) *> Just ()) (Grammar.before "returns to the battlefield " all_exiled),
          Scope.rarely (Grammar.partial (const (Just (held pile))) (\e -> Monad.guard (e == held pile) *> Just ()) (Grammar.before "returns to their hand " all_exiled))
          ]
      -- "Returns each commander they control from the battlefield to the command
      -- zone".
      recalled = case who of
        PlayerRef.InSlot slot ->
          let theirs = Filter.HeldByBound Holder.Controller slot
              back f = moving (MkTaken Oracle.Filter.Plural False (Just Zone.Battlefield) (ObjectRef.EachMatching (Noun.conjunction (Noun.conjuncts f <> [theirs])))) Zone.Command LibraryPlacement.defaultValue EntryRiders.defaultValue
           in [ Grammar.embed
                  back
                  (\e -> case e of Effect.MoveToZone m | ObjectRef.EachMatching f <- MoveToZone.ref m -> Just (Noun.conjunction (List.delete theirs (Noun.conjuncts f))); _ -> Nothing)
                  (Grammar.before "returns each " (Grammar.after (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Singular)) " they control from the battlefield to the command zone"))
              ]
        _ -> []
      -- "Puts a creature card of their choice from their graveyard onto the
      -- battlefield under your control", which is then "that creature".
      surrendered = case who of
        PlayerRef.InSlot slot ->
          let chosenBy r = moving (MkTaken Oracle.Filter.Singular True Nothing r) Zone.Battlefield LibraryPlacement.defaultValue EntryRiders.defaultValue
              get e = case e of
                Effect.MoveToZone m -> MoveToZone.slot m
                _ -> Nothing
              set into e = case e of
                Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.slot = into}
                _ -> e
              arrived into _ s = s {Scope.antecedent = [into], Scope.arrived = Just into, Scope.called = [], Scope.gathered = Nothing, Scope.plural = False}
              one =
                Grammar.partial
                  (\(count, f) -> Monad.guard (count == HowMany.one) *> Just (ObjectRef.ChosenCardInGraveyard ChosenCardInGraveyard.MkChosenCardInGraveyard {ChosenCardInGraveyard.chooser = Chooser.BoundInSlot slot, ChosenCardInGraveyard.players = ZoneScope.InSlot slot, ChosenCardInGraveyard.filter = f, ChosenCardInGraveyard.count = count, ChosenCardInGraveyard.total = Nothing, ChosenCardInGraveyard.differentIn = Set.empty}))
                  (\r -> case r of ObjectRef.ChosenCardInGraveyard c -> Just (ChosenCardInGraveyard.count c, ChosenCardInGraveyard.filter c); _ -> Nothing)
                  (Grammar.after (picked Oracle.Filter.Singular) " of their choice from their graveyard")
           in [Reference.filling "put" get set arrived . Reference.forgetting $ Grammar.embed chosenBy (\e -> case e of Effect.MoveToZone m -> Just (MoveToZone.ref m); _ -> Nothing) (Grammar.before "puts " (Grammar.after one " onto the battlefield under your control"))]
        _ -> []
   in Grammar.choice . (<> surrendered) . pure $ Reference.forgetting (Grammar.choice (linked <> recalled <> [exiles, tapped, to laid "returns " " to the battlefield", to laid "puts " " onto the battlefield", to held "returns " " to their hand"]))

-- | Whom 'returns' says moves the cards of a reference.
putting :: ObjectRef.ObjectRef -> [PlayerRef.PlayerRef]
putting r =
  let holders z = case z of
        ZoneScope.Scoped (PlayerScope.Related x) -> [PlayerRef.Relative x]
        ZoneScope.InSlot slot -> [PlayerRef.InSlot slot]
        _ -> []
   in case r of
        ObjectRef.EachCardInGraveyard e -> holders (EachCardInGraveyard.graveyards e)
        -- Each of several, in a graveyard of their own.
        ObjectRef.ChosenCardInGraveyard c | ZoneScope.InSlot slot <- ChosenCardInGraveyard.players c, ChosenCardInGraveyard.chooser c == Chooser.EachInScope -> [PlayerRef.EachInSlot slot]
        ObjectRef.ChosenCardInGraveyard c -> holders (ChosenCardInGraveyard.players c)
        ObjectRef.EachCardInExiledPile _ -> [PlayerRef.Relative PlayerRelation.AnyPlayer]
        ObjectRef.ChosenPermanents c | PlayerRef.EachInSlot slot <- ChosenPermanents.chooser c -> [PlayerRef.InSlot slot]
        -- Permanents that player controls.
        ObjectRef.EachMatching f -> foldMap (\g -> case g of Filter.HeldByBound Holder.Controller slot -> [PlayerRef.InSlot slot]; _ -> []) (Noun.conjuncts f)
        _ -> []

-- | "Put those cards onto the battlefield under your control. They're black Zombies
-- in addition to their other colors and types and they gain decayed", which they
-- are and have as they enter (CR 611.2e).
arrayed :: Grammar Effect -> Grammar Effect
arrayed g =
  let make (e, ((hues, kind), k)) = case e of
        Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.riders = (MoveToZone.riders m) {EntryRiders.characteristics = Seq.fromList [Modification.Colors ColorScope.AsCharacteristic ChangeMode.InAddition (Set.fromList hues), Modification.CreatureSubtype ChangeMode.InAddition kind, Modification.GainKeyword k]}}
        _ -> e
      match e = case e of
        Effect.MoveToZone m | [Modification.Colors _ _ hues, Modification.CreatureSubtype _ kind, Modification.GainKeyword k] <- Foldable.toList (EntryRiders.characteristics (MoveToZone.riders m)) -> Just (Effect.MoveToZone m {MoveToZone.riders = (MoveToZone.riders m) {EntryRiders.characteristics = Seq.empty}}, ((Set.toList hues, kind), k))
        _ -> Nothing
      color = Grammar.spelled (fmap (\c -> (Oracle.Filter.color c, c)) Color.five)
      kinds = Grammar.spelled (Maybe.mapMaybe (\kind -> fmap (\w -> (Oracle.Filter.pluralOf w, kind)) (Subtype.creatureTypeWord kind)) Subtype.everyWorded)
      worn = Grammar.both (Grammar.both (Grammar.after (Grammar.listed "and" color) " ") (Grammar.after kinds " in addition to their other colors and types and they gain ")) Syntax.Keyword.keyword
   in Grammar.choice [Grammar.mentioning " in addition to their other colors and types" (Grammar.embed make match (Grammar.both g (Grammar.before ". they're " worn))), g]
