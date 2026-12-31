{-# LANGUAGE Safe #-}

-- Hands: one revealed or looked at and a card chosen from it (CR 701.20), cards
-- discarded by what they are, a card revealed at random, and a hand searched with
-- a graveyard and a library (CR 701.23).
module Parun.Oracle.Syntax.Hand where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Count as Amount
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Move as Move
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Pile as Pile
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.CandidateScope as CandidateScope
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ChosenCardFromAmong as ChosenCardFromAmong
import qualified Parun.Types.ChosenCardInHand as ChosenCardInHand
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Count as Count
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.EachCardInGraveyard as EachCardInGraveyard
import qualified Parun.Types.EachCardInHiddenZone as EachCardInHiddenZone
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.MoveDuration as MoveDuration
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.OtherCandidates as OtherCandidates
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RandomCard as RandomCard
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SearchDestination as SearchDestination
import qualified Parun.Types.ShuffleIntoLibrary as ShuffleIntoLibrary
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TheseDiscard as TheseDiscard
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneScope as ZoneScope

type Grammar = Reference.Grammar

type Effect = Pile.Effect

-- | The hands of the players named, where a hand can be asked for so.
whose :: PlayerRef.PlayerRef -> Maybe ZoneScope.ZoneScope
whose who = case who of
  PlayerRef.InSlot slot -> Just (ZoneScope.InSlot slot)
  PlayerRef.Relative relation -> Just (ZoneScope.Scoped (PlayerScope.Related relation))
  PlayerRef.HolderOfBound Holder.Controller Hop.Itself slot -> Just (ZoneScope.ControllerOfBound slot Nothing)
  _ -> Nothing

-- | 'whose', undone.
holding :: ZoneScope.ZoneScope -> Maybe PlayerRef.PlayerRef
holding scope = case scope of
  ZoneScope.InSlot slot -> Just (PlayerRef.InSlot slot)
  ZoneScope.Scoped (PlayerScope.Related relation) -> Just (PlayerRef.Relative relation)
  ZoneScope.ControllerOfBound slot Nothing -> Just (PlayerRef.HolderOfBound Holder.Controller Hop.Itself slot)
  _ -> Nothing

-- | The cards in such hands, or those of a description.
cards :: ZoneScope.ZoneScope -> Maybe Noun.Conjunct -> ObjectRef.ObjectRef
cards scope f
  | Maybe.isNothing f, scope == ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You) = ObjectRef.EachCardInYourHand
  | otherwise = hidden scope f

-- | 'cards', with no name of its own for your whole hand.
hidden :: ZoneScope.ZoneScope -> Maybe Noun.Conjunct -> ObjectRef.ObjectRef
hidden scope f = ObjectRef.EachCardInHiddenZone EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = HiddenZone.Hand, EachCardInHiddenZone.scope = scope, EachCardInHiddenZone.filter = f}

-- | Whose hand an effect of 'actions' is about.
actor :: Effect -> [PlayerRef.PlayerRef]
actor e =
  let named ref = case ref of
        ObjectRef.EachCardInHiddenZone c | EachCardInHiddenZone.zone c == HiddenZone.Hand -> foldMap pure (holding (EachCardInHiddenZone.scope c))
        ObjectRef.EachCardInYourHand -> [Reference.you]
        ObjectRef.RandomCard c -> [RandomCard.player c]
        ObjectRef.ChosenCardInHand c -> [ChosenCardInHand.player c]
        _ -> []
   in case e of
        Effect.Reveal r -> named (Reveal.ref r)
        Effect.Discard (Discard.These d) -> named (TheseDiscard.cards d)
        Effect.MoveToZone m -> named (MoveToZone.ref m)
        Effect.ShuffleIntoLibrary x -> foldMap pure (ShuffleIntoLibrary.library x)
        _ -> []

-- | The players who take what each of several may do, as
-- 'Parun.Engine.Binding.mayPlayers' names them.
mayPlayers :: SlotName.SlotName
mayPlayers = SlotName.MkSlotName (Text.pack "thoseWhoMay")

-- | The cards discarded, which "that many" counts.
discardedSlot, fromHandSlot :: SlotName.SlotName
discardedSlot = SlotName.MkSlotName (Text.pack "discarded")
fromHandSlot = SlotName.MkSlotName (Text.pack "fromHand")

discarding :: Maybe SlotName.SlotName -> ObjectRef.ObjectRef -> Effect
discarding slot ref = Effect.Discard (Discard.These TheseDiscard.MkTheseDiscard {TheseDiscard.cards = ref, TheseDiscard.discarded = slot})

discarded :: Effect -> Maybe ObjectRef.ObjectRef
discarded e = case e of
  Effect.Discard (Discard.These d) -> Just (TheseDiscard.cards d)
  _ -> Nothing

moving :: Zone.Zone -> Maybe MoveDuration.MoveDuration -> ObjectRef.ObjectRef -> Effect
moving zone duration ref =
  Effect.MoveToZone
    MoveToZone.MkMoveToZone
      { MoveToZone.ref = ref,
        MoveToZone.zone = zone,
        MoveToZone.riders = EntryRiders.defaultValue,
        MoveToZone.slot = Nothing,
        MoveToZone.origin = Nothing,
        MoveToZone.placement = LibraryPlacement.defaultValue,
        MoveToZone.duration = duration,
        MoveToZone.piling = Piling.Unpiled
      }

moved :: Effect -> Maybe ObjectRef.ObjectRef
moved e = case e of
  Effect.MoveToZone m -> Just (MoveToZone.ref m)
  _ -> Nothing

-- | What a player does with the cards in their hand, given how a verb agrees and
-- whether the player is you.
actions :: (String -> String -> String) -> PlayerRef.PlayerRef -> [Grammar Effect]
actions verb who = do
  -- No scope is that of an owner, who exiles a card of their own choice all the
  -- same.
  (scoped, scope) <- case who of
    PlayerRef.HolderOfBound Holder.Owner Hop.Itself _ -> [(False, ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You))]
    _ -> foldMap (pure . (,) True) (whose who)
  let their = if who == Reference.you then "your" else "their"
      whole = cards scope Nothing
      hand = their <> " hand"
      revealing slot ref = Effect.Reveal Reveal.MkReveal {Reveal.ref = ref, Reveal.slot = slot, Reveal.revealer = Nothing}
      reveals, showing, randomly, described, exiles, blindly, detained, emptied, partly, parading, chosenly, greatest, disposes, banishes :: Grammar Effect
      -- Card data leaves the slot out where nothing reads it.
      reveals =
        exposing True $
          Grammar.partial
            (const (Just (revealing (Just Pile.revealedSlot) whole)))
            (\e -> case e of Effect.Reveal r | e == revealing (Reveal.slot r) whole -> Just (); _ -> Nothing)
            (Grammar.word (verb "reveal" "reveals" <> hand))
      -- "Reveals all cards with mana value 2 or greater in their hand".
      parading =
        exposing False $
          Grammar.embed
            (revealing (Just Pile.revealedSlot) . hidden scope . Just)
            (\e -> case e of Effect.Reveal r | ObjectRef.EachCardInHiddenZone c <- Reveal.ref r -> EachCardInHiddenZone.filter c; _ -> Nothing)
            (Grammar.before (verb "reveal" "reveals" <> "all ") (Grammar.after (Grammar.admitting (const (/= Filter.And [])) (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural))) (" in " <> hand)))
      -- "It" is one hand, and "that card" one card, where one player shows them.
      alone = case who of
        PlayerRef.Relative relation -> relation == PlayerRelation.You
        _ -> True
      -- "Reveals each nonland card in their hand".
      showing =
        exposing False $
          Grammar.partial
            (Just . revealing (Just Pile.revealedSlot) . cards scope . Just)
            (\e -> case e of Effect.Reveal r | ObjectRef.EachCardInHiddenZone c <- Reveal.ref r, Just f <- EachCardInHiddenZone.filter c, e == revealing (Reveal.slot r) (cards scope (Just f)) -> Just f; _ -> Nothing)
            (Grammar.before (verb "reveal" "reveals" <> "each ") (Grammar.closed (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Singular)) (" in " <> hand)))
      exposing whole_ = Reference.noting (\e s -> case e of Effect.Reveal r -> s {Scope.hand = Monad.guard alone *> fmap (\slot -> Scope.MkHand {Scope.shownIn = slot, Scope.holder = who, Scope.entire = whole_, Scope.lookedAt = False}) (Reveal.slot r), Scope.shown = Reveal.slot r}; _ -> s)
      -- "Reveals X cards from their hand", which that player chooses.
      partly =
        exposing False $
          Grammar.embed
            (revealing (Just Pile.revealedSlot) . picked (Filter.And []))
            (\e -> case e of Effect.Reveal r | ObjectRef.ChosenCardInHand c <- Reveal.ref r -> Just (ChosenCardInHand.count c); _ -> Nothing)
            (Grammar.before (verb "reveal" "reveals") (Grammar.choice [exactly (Grammar.after numbered (" cards from " <> hand)), exactly (Grammar.before ("a number of cards from " <> hand <> " equal to ") Amount.amount)]))
      numbered = Grammar.choice [Number.literal Number.several, Number.x]
      exactly = Grammar.partial (Just . HowMany.Exactly) (\n -> case n of HowMany.Exactly q -> Just q; _ -> Nothing)
      -- The card chosen or revealed last.
      last_ = Grammar.admitting (\s slot -> Scope.exposed s == Just (slot, who)) (Grammar.choice [Reference.pronoun "that card", Reference.pronoun "it"])
      disposes = Grammar.embed (discarding Nothing . ObjectRef.InSlot) (\e -> case discarded e of Just (ObjectRef.InSlot slot) -> Just slot; _ -> Nothing) (Grammar.before (verb "discard" "discards") last_)
      banishes = Grammar.embed (moving Zone.Exile Nothing . ObjectRef.InSlot) (\e -> case moved e of Just (ObjectRef.InSlot slot) -> Just slot; _ -> Nothing) (Grammar.before (verb "exile" "exiles") last_)
      random n f = ObjectRef.RandomCard RandomCard.MkRandomCard {RandomCard.zone = HiddenZone.Hand, RandomCard.player = who, RandomCard.filter = f, RandomCard.count = Quantity.Literal n}
      -- "That card" is the one revealed.
      randomly =
        Reference.noting (\e s -> case e of Effect.Reveal r -> maybe s (\slot -> (if alone then Pile.holding Oracle.Filter.Singular slot else id) s {Scope.hand = Nothing, Scope.shown = Just slot, Scope.exposed = Monad.guard alone *> Just (slot, who)}) (Reveal.slot r); _ -> s) $
          Grammar.partial
            (Just . revealing (Just Pile.revealedSlot) . random 1)
            (\e -> case e of Effect.Reveal r | ObjectRef.RandomCard c <- Reveal.ref r, let f = RandomCard.filter c, e == revealing (Reveal.slot r) (random 1 f) -> Just f; _ -> Nothing)
            (Grammar.before (verb "reveal" "reveals") (Grammar.closed (Cost.articled Noun.Card) (" at random from " <> hand)))
      described =
        Grammar.embed
          (discarding Nothing . cards scope . Just)
          (\e -> case discarded e of Just (ObjectRef.EachCardInHiddenZone c) -> EachCardInHiddenZone.filter c; _ -> Nothing)
          (Grammar.before (verb "discard" "discards" <> "all ") (Grammar.admitting (const (/= Filter.And [])) (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural))))
      -- "Discards a nonland card", of their own choice (CR 701.9b).
      chosenly =
        Grammar.embed
          (discarding Nothing . flip picked HowMany.one)
          (discarded Monad.>=> (\r -> case r of ObjectRef.ChosenCardInHand c -> Just (ChosenCardInHand.filter c); _ -> Nothing))
          (Grammar.before (verb "discard" "discards") (Grammar.admitting (const (\f -> f /= Filter.And [] && Foldable.notElem most (Noun.conjuncts f))) (Cost.articled Noun.Card)))
      -- "Discards a card with the greatest mana value among cards in their hand".
      greatest =
        Grammar.embed
          (\f -> discarding Nothing (picked (Noun.conjunction (filter (/= Filter.And []) [f] <> [most])) HowMany.one))
          (discarded Monad.>=> (\r -> case r of ObjectRef.ChosenCardInHand c -> Just (Noun.conjunction (List.delete most (Noun.conjuncts (ChosenCardInHand.filter c)))); _ -> Nothing))
          (Grammar.before (verb "discard" "discards") (Grammar.closed (Cost.articled Noun.Card) (" with the greatest mana value among cards in " <> hand)))
      -- No other a player may take has more.
      most = Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.AtLeast (Operand.OfEachOtherCandidate (OtherCandidates.MkOtherCandidates Measure.ManaValue CandidateScope.EveryCandidate)))
      -- CR 701.24a.
      shuffled = Effect.ShuffleIntoLibrary ShuffleIntoLibrary.MkShuffleIntoLibrary {ShuffleIntoLibrary.library = Just who, ShuffleIntoLibrary.ref = ObjectRef.AllOf (hidden scope Nothing NonEmpty.:| [ObjectRef.EachCardInGraveyard EachCardInGraveyard.MkEachCardInGraveyard {EachCardInGraveyard.graveyards = scope, EachCardInGraveyard.filter = Filter.And []}]), ShuffleIntoLibrary.slot = Nothing}
      picked f n = ObjectRef.ChosenCardInHand ChosenCardInHand.MkChosenCardInHand {ChosenCardInHand.player = who, ChosenCardInHand.filter = f, ChosenCardInHand.count = n, ChosenCardInHand.onePer = Nothing}
      -- "Exiles a card at random from their hand".
      blindly =
        Grammar.exactly (verb "exile" "exiles" <> "a card at random from " <> hand) (moving Zone.Exile Nothing (random 1 (Filter.And [])))
      exiles =
        Grammar.embed
          (\((n, f), down) -> hidden_ down (moving Zone.Exile Nothing (picked f n)))
          (\e -> case e of Effect.MoveToZone m | ObjectRef.ChosenCardInHand c <- MoveToZone.ref m -> Just ((ChosenCardInHand.count c, ChosenCardInHand.filter c), EntryRiders.exiledFaceDown (MoveToZone.riders m)); _ -> Nothing)
          (Grammar.both (Grammar.before (verb "exile" "exiles") (Grammar.after (Grammar.choice [single, Grammar.both (Grammar.after (exactly numbered) " ") (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural))]) (" from " <> hand))) (Grammar.choice [Pile.facing, Grammar.exactly "" False]))
      -- CR 610.3.
      detained =
        Grammar.embed
          (\(n, f) -> moving Zone.Exile (Just (MoveDuration.UntilLeavesTheBattlefield Nothing)) (picked f n))
          (\e -> case e of Effect.MoveToZone m | ObjectRef.ChosenCardInHand c <- MoveToZone.ref m -> Just (ChosenCardInHand.count c, ChosenCardInHand.filter c); _ -> Nothing)
          (Grammar.admitting (\s _ -> Scope.permanent s) (Grammar.before (verb "exile" "exiles") (Grammar.after single (" from " <> hand <> " until " <> Reference.self <> " leaves the battlefield"))))
      -- "Exile all cards from your hand face down".
      emptied =
        Grammar.partial
          (\((), down) -> Just (hidden_ down (moving Zone.Exile Nothing whole)))
          (\e -> case e of Effect.MoveToZone m | hidden_ (EntryRiders.exiledFaceDown (MoveToZone.riders m)) (moving Zone.Exile Nothing whole) == e -> Just ((), EntryRiders.exiledFaceDown (MoveToZone.riders m)); _ -> Nothing)
          (Grammar.both (Grammar.choice [Grammar.word (verb "exile" "exiles" <> "all cards from " <> hand), Scope.rarely (Grammar.word (verb "exile" "exiles" <> "all the cards from " <> hand))]) (Grammar.choice [Pile.facing, Grammar.exactly "" False]))
      hidden_ down e = case e of
        Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.riders = (MoveToZone.riders m) {EntryRiders.exiledFaceDown = down}}
        _ -> e
      single = Grammar.partial (\f -> Just (HowMany.one, f)) (\(n, f) -> Monad.guard (n == HowMany.one) *> Just f) (Cost.articled Noun.Card)
  if scoped
    then
      [ reveals,
        showing,
        randomly,
        Grammar.exactly (verb "discard" "discards" <> hand) (discarding Nothing whole),
        described,
        Move.exiling (Reference.forgetting (Grammar.choice [exiles, blindly, emptied])),
        Reference.forgetting detained,
        partly,
        parading,
        greatest,
        Grammar.exactly (verb "shuffle" "shuffles" <> hand <> " and graveyard into " <> their <> " library") shuffled,
        Reference.forgetting disposes
      ]
        -- What you may discard is a cost ('Payment.gated').
        <> (if who == Reference.you then [] else [Reference.forgetting banishes, chosenly])
    else [Move.exiling (Reference.forgetting (Grammar.choice [exiles, blindly]))]

-- | "Discards all the cards in their hand, then draws that many cards" (CR
-- 608.2h).
wheels :: PlayerRef.PlayerRef -> Grammar [Effect]
wheels who =
  let scoped = case who of
        PlayerRef.EachInSlot slot -> Just (ZoneScope.InSlot slot)
        _ -> whose who
      count = case who of
        PlayerRef.InSlot _ -> Quantity.BoundCount discardedSlot
        _ | who == Reference.you -> Quantity.BoundCount discardedSlot
        -- Each player's own.
        _ -> Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverBound BoundReading.AsBound discardedSlot, Count.filter = Filter.HeldByRecipient Holder.Owner, Count.aggregation = Aggregation.Members}
      drawn n = Effect.Draw Draw.MkDraw {Draw.player = who, Draw.quantity = n, Draw.slot = Nothing, Draw.drawers = Nothing, Draw.counted = Nothing, Draw.among = Nothing, Draw.fromBottom = False}
      -- Yours is one hand too.
      literal = if who == Reference.you then "discard all the cards in your hand, then draw that many cards" else "discards all the cards in their hand, then draws that many cards"
      stepped k = Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus count (Quantity.Literal k)))
      -- No one draws fewer than no cards (CR 107.1b).
      ways = [("", count), (" plus one", stepped 1), (" minus one", Quantity.Arithmetic (Arithmetic.NonNegative (stepped (-1))))]
      said scope words_ = fmap (\(end, n) -> Grammar.exactly (words_ <> end) [discarding (Just discardedSlot) (cards scope Nothing), drawn n]) ways
   in Grammar.choice (foldMap (\scope -> said scope literal <> fmap Scope.rarely (said scope "discards all cards from their hand, then draws that many cards")) scoped)

-- | A grammar for a hand revealed or looked at.
over :: [String] -> (Scope.Hand -> Grammar a) -> Grammar a
over openings g =
  Grammar.MkGrammar
    { Grammar.opens = Grammar.starting openings,
      Grammar.parse = \s t -> foldMap (\h -> Grammar.parse (g h) s t) (Scope.hand s),
      Grammar.render = \s a -> foldMap (\h -> Grammar.render (g h) s a) (Scope.hand s)
    }

-- | Cards chosen by you among those a slot holds, and what of each.
among :: SlotName.SlotName -> (HowMany.HowMany, Noun.Conjunct) -> ObjectRef.ObjectRef
among slot (n, f) =
  ObjectRef.ChosenCardFromAmong
    ChosenCardFromAmong.MkChosenCardFromAmong
      { ChosenCardFromAmong.slot = slot,
        ChosenCardFromAmong.filter = f,
        ChosenCardFromAmong.count = n,
        ChosenCardFromAmong.total = Nothing,
        ChosenCardFromAmong.onePer = Nothing,
        ChosenCardFromAmong.differentIn = Set.empty,
        ChosenCardFromAmong.chooser = Reference.you,
        ChosenCardFromAmong.pileChooser = Nothing,
        ChosenCardFromAmong.faceUpPile = False,
        ChosenCardFromAmong.selection = CardSelection.ByChoice,
        ChosenCardFromAmong.rest = False
      }

found :: SlotName.SlotName -> ObjectRef.ObjectRef -> Maybe (HowMany.HowMany, Noun.Conjunct)
found slot r = case r of
  ObjectRef.ChosenCardFromAmong c | r == among slot (ChosenCardFromAmong.count c, ChosenCardFromAmong.filter c) -> Just (ChosenCardFromAmong.count c, ChosenCardFromAmong.filter c)
  _ -> Nothing

-- | "A nonland card from it with mana value 3 or less", or "one of them" where
-- only so many cards were revealed.
oneOf :: Scope.Hand -> Grammar (HowMany.HowMany, Noun.Conjunct)
oneOf h =
  let measures f = case f of
        Filter.Measures _ -> True
        _ -> False
      parted g =
        Grammar.partial
          (\(f, qs) -> Just (Noun.conjunction (Noun.conjuncts f <> qs)))
          (\f -> let (qs, fs) = List.partition measures (Noun.conjuncts f) in Just (Noun.conjunction fs, qs))
          (Grammar.both (Grammar.after g " from it") (Noun.qualifiers Noun.Card Oracle.Filter.Singular))
      lone = Grammar.partial (\f -> Just (HowMany.one, f)) (\(n, f) -> Monad.guard (n == HowMany.one) *> Just f)
      described = Grammar.choice [parted (Cost.articled Noun.Card), Scope.rarely (Grammar.after (Cost.articled Noun.Card) " from it")]
   in lone (if Scope.entire h then described else Grammar.choice (fmap (\w -> Grammar.exactly w (Filter.And [])) ["one of them", "one of those cards", "a card from among those cards"]))

-- | "You choose a nonland card from it. That player discards that card": the
-- choice and what is done with what is chosen are one instruction. After "you
-- may" there is no "you".
choose :: Bool -> Grammar Effect
choose offered =
  let exact = Grammar.partial (Just . HowMany.Exactly) (\n -> case n of HowMany.Exactly q -> Just q; _ -> Nothing)
      limit = Grammar.partial (Just . HowMany.UpTo . Just) (\n -> case n of HowMany.UpTo q -> q; _ -> Nothing)
      numbered = Grammar.choice [Number.literal Number.several, Number.x]
      many :: Grammar (HowMany.HowMany, Noun.Conjunct)
      many = Grammar.both (Grammar.after (Grammar.choice [exact numbered, limit (Grammar.before "up to " numbered)]) " ") (Grammar.after (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural)) " from it")
      ending :: String -> Grammar ()
      ending those =
        let said (joint, who) = Grammar.word (joint <> who <> " " <> (if who == "they" then "discard " else "discards ") <> those)
         in Grammar.choice (fmap said [(". ", "that player"), (", then ", "that player")] <> fmap (Scope.rarely . said) (do joint <- [". ", ", then ", " and "]; who <- ["that player", "they", "the player"]; Monad.guard (joint == " and " || who /= "that player"); pure (joint, who)))
      -- Exiling it is yours to do or that player's, which is the same.
      exiling = fmap (<> "exile that card") [". ", " and ", ", then "] <> [". that player exiles that card", " and exile it"]
      done make match g joints = Grammar.embed make match (Grammar.partial (Just . fst) (\a -> Just (a, ())) (Grammar.both g joints))
      taking h =
        let slot = Scope.shownIn h
            one = oneOf h
            opened
              | offered = Grammar.word "choose "
              | Scope.lookedAt h = Grammar.choice [Grammar.word "choose ", Scope.rarely (Grammar.word "you choose ")]
              | otherwise = Grammar.choice [Grammar.word "you choose ", Scope.rarely (Grammar.word "choose ")]
         in Grammar.partial (Just . snd) (\e -> Just ((), e)) . Grammar.both opened $
              Grammar.choice
                [ done (discarding Nothing . among slot) (discarded Monad.>=> found slot) one (ending "that card"),
                  done (discarding Nothing . among slot) (discarded Monad.>=> found slot) many (ending "those cards"),
                  done (moving Zone.Exile Nothing . among slot) (moved Monad.>=> found slot) one (Grammar.choice (fmap Grammar.word exiling)),
                  done (moving Zone.Exile (Just (MoveDuration.UntilLeavesTheBattlefield Nothing)) . among slot) (moved Monad.>=> found slot) one (Grammar.choice (fmap (\w -> Grammar.word (w <> " until " <> Reference.self <> " leaves the battlefield")) (take 2 exiling)))
                ]
   in Reference.noting (\_ s -> s {Scope.hand = Nothing}) (Reference.forgetting (Grammar.admitting (\s _ -> fmap Scope.holder (Scope.hand s) /= Just Reference.you) (Move.exiling (over ["choose ", "you choose "] taking))))

-- | "Exile a nonland card from it", of a hand looked at, after "you may".
plucked :: Grammar Effect
plucked =
  let lone h = Scope.entire h && Scope.lookedAt h && Scope.holder h /= Reference.you
      taking h = Grammar.embed (moving Zone.Exile Nothing . among (Scope.shownIn h)) (moved Monad.>=> found (Scope.shownIn h)) (Grammar.admitting (\_ _ -> lone h) (Grammar.before "exile " (oneOf h)))
   in Reference.noting (\_ s -> s {Scope.hand = Nothing}) (Reference.forgetting (Move.exiling (over ["exile "] taking)))

-- | "Choose a nonland card from it", after "you may" and before "if you do": the
-- choice is what is taken or not, and what is done comes after it.
option :: Grammar Effect
option = picks ["choose "]

-- | "You choose one of them. That card perpetually gains ...", where nothing moves
-- it.
elected :: Grammar Effect
elected =
  let g = Grammar.admitting (\s _ -> fmap Scope.holder (Scope.hand s) /= Just Reference.you) (picks ["you choose ", "choose "])
      changed (_, _, rest) = Text.isPrefixOf (Text.pack ". that card perpetually ") rest
   in g {Grammar.parse = \s t -> Monad.mfilter changed (Grammar.parse g s t)}

-- | One of a hand's cards chosen after one of these words, the first preferred.
picks :: [String] -> Grammar Effect
picks openings =
  let slot = SlotName.MkSlotName (Text.pack "chosen")
      make h c = Effect.BindObjects BindObjects.MkBindObjects {BindObjects.objects = among (Scope.shownIn h) c, BindObjects.slot = slot, BindObjects.act = Nothing}
      match h e = case e of
        Effect.BindObjects b -> found (Scope.shownIn h) (BindObjects.objects b)
        _ -> Nothing
      -- Known by the slot the choice goes in, and whose hand that was.
      shown h = Reference.noting (\e s -> case e of Effect.BindObjects b -> Pile.holding Oracle.Filter.Singular (BindObjects.slot b) s {Scope.hand = Nothing, Scope.exposed = Just (BindObjects.slot b, Scope.holder h)}; _ -> s)
      worded h = Grammar.choice (take 1 (said h) <> fmap Scope.rarely (drop 1 (said h)))
      said h = fmap (\w -> Grammar.before w (oneOf h)) openings
   in over openings (\h -> shown h (Grammar.partial (Just . make h) (match h) (worded h)))

-- | "Choose one of them", of cards revealed from a hand, before "that card
-- perpetually gains" says what is done with it.
singled :: Grammar Effect
singled = Grammar.whereSaid [". that card perpetually "] option

-- | "That card has the chosen name", "it's a land card": what is asked of a card
-- just revealed.
condition :: Grammar Condition.Condition
condition =
  let asked slot f = Condition.Compares (Compares.MkCompares (Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverBound BoundReading.AsBound slot, Count.filter = f, Count.aggregation = Aggregation.Members}) Comparison.AtLeast (Quantity.Literal 1))
      described slot =
        Grammar.embed
          (asked slot)
          (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) -> Just (Count.filter n); _ -> Nothing)
          (Grammar.choice [Grammar.before "that card has the " Noun.chosenName, Grammar.before "it's " (Cost.articled Noun.Card)])
      named s = Grammar.choice (foldMap (pure . described . fst) (Scope.exposed s))
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["that card has ", "it's "], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s c -> Grammar.render (named s) s c}

-- | "Each player may discard their hand and draw seven cards", those who do
-- (CR 608.2d).
together :: Grammar [Effect]
together =
  let make n = [discarding (Just discardedSlot) (cards (ZoneScope.InSlot mayPlayers) Nothing), Effect.Draw Draw.MkDraw {Draw.player = PlayerRef.EachInSlot mayPlayers, Draw.quantity = n, Draw.slot = Nothing, Draw.drawers = Nothing, Draw.counted = Nothing, Draw.among = Nothing, Draw.fromBottom = False}]
      match es = case es of
        [_, Effect.Draw d] -> Just (Draw.quantity d)
        _ -> Nothing
   in Grammar.embed make match (Grammar.before "each player may discard their hand and draw " (Grammar.choice [Number.counted "card" "cards", Grammar.before "cards equal to " Amount.amount]))

-- | "You choose a nonland card from that player's graveyard or hand and exile
-- it", the hand revealed before (CR 701.20a).
either_ :: Grammar Effect
either_ =
  let make slot (who, f) = moving Zone.Exile Nothing (ObjectRef.OneAmong CardSelection.ByChoice (ObjectRef.AllOf (ObjectRef.EachCardInGraveyard EachCardInGraveyard.MkEachCardInGraveyard {EachCardInGraveyard.graveyards = ZoneScope.InSlot who, EachCardInGraveyard.filter = f} NonEmpty.:| [ObjectRef.EachCardFromAmong EachCardFromAmong.MkEachCardFromAmong {EachCardFromAmong.slot = slot, EachCardFromAmong.filter = f}])))
      match e = case moved e of
        Just (ObjectRef.OneAmong _ (ObjectRef.AllOf (ObjectRef.EachCardInGraveyard c NonEmpty.:| _))) | ZoneScope.InSlot who <- EachCardInGraveyard.graveyards c -> Just (who, EachCardInGraveyard.filter c)
        _ -> Nothing
      flipped = Grammar.partial (\(f, who) -> Just (who, f)) (\(who, f) -> Just (f, who))
      from h = Grammar.embed (make (Scope.shownIn h)) match (Grammar.before "you choose " (flipped (Grammar.both (Grammar.after (Cost.articled Noun.Card) " from ") (Grammar.after Reference.thatPlayer "'s graveyard or hand and exile it"))))
   in Move.exiling $ Reference.forgetting Grammar.MkGrammar {Grammar.opens = Grammar.starting ["you choose "], Grammar.parse = \s t -> foldMap (\h -> Grammar.parse (from h) s t) (Scope.hand s), Grammar.render = \s e -> foldMap (\h -> Grammar.render (from h) s e) (Scope.hand s)}

-- | "Search target player's graveyard, hand, and library for all cards with that
-- name and exile them. Then that player shuffles" (CR 701.23a, CR 701.24b), and
-- what that player may draw for it.
purge :: Grammar [Effect]
purge =
  let sought (who, ((n, upTo), f)) kept =
        Effect.Search
          Search.MkSearch
            { Search.searcher = Reference.you,
              Search.owner = who,
              Search.zones = Set.fromList [Zone.Library, Zone.Hand, Zone.Graveyard],
              Search.outsideTheGame = False,
              Search.quantity = n,
              Search.filter = f,
              Search.descriptions = Seq.empty,
              Search.upTo = upTo,
              Search.destination = SearchDestination.Exile,
              Search.counters = Map.empty,
              Search.under = Nothing,
              Search.subject = Nothing,
              Search.slot = Nothing,
              Search.handSlot = kept,
              Search.librarySlot = Nothing,
              Search.differentIn = Set.empty,
              Search.exactly = False,
              Search.andOr = False,
              Search.portion = Nothing,
              Search.selection = CardSelection.ByChoice,
              Search.total = Nothing,
              Search.sharing = Nothing
            }
      asked e = case e of
        Effect.Search x -> Just (Search.owner x, ((Search.quantity x, Search.upTo x), Search.filter x))
        _ -> Nothing
      drawn who = Effect.Draw Draw.MkDraw {Draw.player = who, Draw.quantity = Quantity.BoundCount fromHandSlot, Draw.slot = Nothing, Draw.drawers = Nothing, Draw.counted = Nothing, Draw.among = Nothing, Draw.fromBottom = False}
      make (search, draws) = if draws then [sought search (Just fromHandSlot), drawn (fst search)] else [sought search Nothing]
      match es = case es of
        [e] -> fmap (\search -> (search, False)) (asked e)
        [e, _] -> fmap (\search -> (search, True)) (asked e)
        _ -> Nothing
      -- "Up to" says no more where a name is asked for (CR 701.23b).
      ceiling_ isUpTo = Grammar.partial (\n -> Just (Just (Quantity.Literal n), isUpTo)) (\(n, upTo) -> case n of Just (Quantity.Literal k) | upTo == isUpTo -> Just k; _ -> Nothing) (Grammar.before "up to " Number.several)
      amount :: Grammar (Maybe Quantity.Quantity, Bool)
      amount =
        Grammar.choice
          [ Grammar.exactly "all" (Nothing, False),
            Grammar.exactly "any number of" (Nothing, True),
            ceiling_ False,
            Reference.laxly (ceiling_ True)
          ]
      described =
        Grammar.choice
          [ Grammar.before " cards with that " Noun.settledName,
            Scope.rarely (Grammar.before " cards with the " Noun.chosenName),
            Grammar.before " cards with the same name as " namesake
          ]
      ended :: Grammar Bool
      ended =
        Grammar.choice
          [ Grammar.exactly ". then that player shuffles" False,
            Grammar.exactly ". that player shuffles, then draws a card for each card exiled from their hand this way" True
          ]
      owner = Grammar.after (Grammar.choice [Reference.possessed targeted, Reference.possessed Reference.holder, Reference.possessed that]) " graveyard, hand, and library for "
      slotted = Grammar.embed PlayerRef.InSlot (\p -> case p of PlayerRef.InSlot slot -> Just slot; _ -> Nothing)
      targeted = slotted Reference.targetPlayer
      that = slotted Reference.thatPlayer
   in Reference.forgetting . Grammar.embed make match . Grammar.before "search " $
        Grammar.both (Grammar.both owner (Grammar.both amount (Grammar.after described " and exile them"))) ended

-- | "Search your hand and library for any number of cards with the same name,
-- exile them, then shuffle", the name being that of a card just exiled.
weed :: Grammar Effect
weed =
  let own s = foldMap (\(slot, several) -> Monad.guard (not several) *> [slot]) (Scope.exiled s)
      make slot =
        Effect.Search
          Search.MkSearch
            { Search.searcher = Reference.you,
              Search.owner = Reference.you,
              Search.zones = Set.fromList [Zone.Library, Zone.Hand],
              Search.outsideTheGame = False,
              Search.quantity = Nothing,
              Search.filter = Filter.Shares Trait.Name (Anchor.Bound Nothing slot),
              Search.descriptions = Seq.empty,
              Search.upTo = True,
              Search.destination = SearchDestination.Exile,
              Search.counters = Map.empty,
              Search.under = Nothing,
              Search.subject = Nothing,
              Search.slot = Nothing,
              Search.handSlot = Just fromHandSlot,
              Search.librarySlot = Nothing,
              Search.differentIn = Set.empty,
              Search.exactly = False,
              Search.andOr = False,
              Search.portion = Nothing,
              Search.selection = CardSelection.ByChoice,
              Search.total = Nothing,
              Search.sharing = Nothing
            }
      match e = case e of
        Effect.Search x | Filter.Shares Trait.Name (Anchor.Bound Nothing slot) <- Search.filter x, make slot == e -> Just slot
        _ -> Nothing
      g = Grammar.word "search your hand and library for any number of cards with the same name, exile them, then shuffle"
      weeded s = s {Scope.filled = Set.insert fromHandSlot (Scope.filled s), Scope.unread = Set.insert fromHandSlot (Scope.unread s)}
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> do
            slot <- Attempt.each (own s)
            fmap (\((), after, rest) -> (make slot, weeded after, rest)) (Grammar.parse g s t),
          Grammar.render = \s e -> do
            slot <- foldMap pure (match e)
            Monad.guard (Foldable.elem slot (own s))
            fmap (fmap weeded) (Grammar.render g s ())
        }

-- | "That land", by what the words before said it was: the name it shares (CR
-- 201.2).
namesake :: Grammar Noun.Conjunct
namesake =
  let nouns s = case Scope.called s <> Maybe.mapMaybe word (Set.toList (Scope.bearer s)) of
        [] -> [Text.pack "permanent"]
        ts -> ts
      word f = case f of
        Filter.HasCardType t -> Just (Oracle.Filter.cardType Oracle.Filter.Singular t)
        _ -> Nothing
      named s = Grammar.choice (fmap (\noun -> Reference.pronoun ("that " <> Text.unpack noun)) (nouns s))
      g = Grammar.MkGrammar {Grammar.opens = Grammar.starting ["that "], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s slot -> Grammar.render (named s) s slot}
   in Grammar.embed
        (Filter.Shares Trait.Name . Anchor.Bound Nothing)
        (\f -> case f of Filter.Shares _ (Anchor.Bound _ slot) -> Just slot; _ -> Nothing)
        g
