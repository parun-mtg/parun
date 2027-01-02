{-# LANGUAGE Safe #-}

-- What a player does, as an instruction or a statement about someone.
module Parun.Oracle.Syntax.Player where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Cost as Cost
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Predefined as Predefined
import qualified Parun.Oracle.SharedAmount as SharedAmount
import qualified Parun.Oracle.Syntax.Attaching as Attaching
import qualified Parun.Oracle.Syntax.Conjuring as Conjuring
import qualified Parun.Oracle.Syntax.Control as Control
import qualified Parun.Oracle.Syntax.Copying as Copying
import qualified Parun.Oracle.Syntax.Cost as Syntax.Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Doing as Doing
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Hand as Hand
import qualified Parun.Oracle.Syntax.Library as Library
import qualified Parun.Oracle.Syntax.Minting as Minting
import qualified Parun.Oracle.Syntax.Mood as Mood
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Perpetual as Perpetual
import qualified Parun.Oracle.Syntax.PhraseBook as PhraseBook
import qualified Parun.Oracle.Syntax.Picking as Picking
import qualified Parun.Oracle.Syntax.Pile as Pile
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Return as Return
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Searching as Searching
import qualified Parun.Oracle.Syntax.Token as Token
import qualified Parun.Oracle.Syntax.Turn as Turn
import qualified Parun.Types.Amass as Amass
import qualified Parun.Types.AmassKind as AmassKind
import qualified Parun.Types.AnyNumberDiscard as AnyNumberDiscard
import qualified Parun.Types.AnyNumberMatching as AnyNumberMatching
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.Blight as Blight
import qualified Parun.Types.Boon as Boon
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ChosenCardInHand as ChosenCardInHand
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.Cloak as Cloak
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.CountedDiscard as CountedDiscard
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Create as Create
import qualified Parun.Types.CreateCopy as CreateCopy
import qualified Parun.Types.CreateEmblem as CreateEmblem
import qualified Parun.Types.CreatePart as CreatePart
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.Crowned as Crowned
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.Discover as Discover
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.EachCardInHiddenZone as EachCardInHiddenZone
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryAttack as EntryAttack
import qualified Parun.Types.EntryBlock as EntryBlock
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.EntryHost as EntryHost
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.ExtraTurnPlacement as ExtraTurnPlacement
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GainControl as GainControl
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.InitiativeTarget as InitiativeTarget
import qualified Parun.Types.LifeLoss as LifeLoss
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.ManifestDread as ManifestDread
import qualified Parun.Types.Mill as Mill
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.MonarchTarget as MonarchTarget
import qualified Parun.Types.MoveMana as MoveMana
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCounters as PlayerCounters
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerSacrifices as PlayerSacrifices
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Quotient as Quotient
import qualified Parun.Types.RandomCard as RandomCard
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.Sacrificer as Sacrificer
import qualified Parun.Types.Search as Search
import qualified Parun.Types.ShuffleIntoLibrary as ShuffleIntoLibrary
import qualified Parun.Types.SkipPhase as SkipPhase
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Surveil as Surveil
import qualified Parun.Types.TakeExtraTurn as TakeExtraTurn
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TheseDiscard as TheseDiscard
import qualified Parun.Types.TopOfLibrary as TopOfLibrary
import qualified Parun.Types.TopOfLibraryUntil as TopOfLibraryUntil
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneScope as ZoneScope

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

several :: [a] -> Maybe [a]
several = Monad.mfilter ((> 1) . Foldable.length) . Just

-- | What a player does: draws, discards, mills, scries, surveils, gains or loses
-- life, gets counters, becomes the monarch or takes the initiative (CR 121,
-- 701.9, 701.17, 701.22, 701.25, 119, 122, 726, 727).
action :: Mood.Person -> PlayerRef.PlayerRef -> Grammar Effect
action person who =
  let verb base third = case person of
        Mood.Third -> third <> " "
        _ -> base <> " "
      verb_ base third = unspaced base third <> " "
      plain = Number.counted "card" "cards"
      their = if who == Reference.you then "your" else "their"
      cards = Grammar.choice [besides, plain, Count.halfX "cards", manyAndOne, Count.scaled plain, Grammar.before "cards equal to " Count.amount, Scope.rarely (Grammar.before "a number of cards equal to " Count.amount)]
      -- "X cards plus an additional card for each card in your hand".
      besides =
        Grammar.mentioning " plus an additional card for each " $
          Grammar.embed
            (\(n, k) -> Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus n k)))
            (\q -> case q of Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus n k)) -> Just (n, k); _ -> Nothing)
            (Grammar.both plain (Grammar.before " plus an additional card for each " (Count.counting Oracle.Filter.Singular)))
      -- "That many cards plus one".
      manyAndOne = Number.stepped (Grammar.after (Number.thatMuch "that many") " cards")
      -- A draw step's own draw is what another adds to (CR 504.1).
      drawn = Grammar.choice [cards, Scope.rarely (Number.counted "additional card" "additional cards")]
      life = Grammar.choice [Count.scaled (Grammar.after Number.amount " life"), Grammar.after Number.measured " life", Count.halfX "life", Grammar.before "life equal to " Count.amount, Count.halved (Grammar.exactly ("half " <> their <> " life") (Quantity.LifeTotal own))]
      -- Each of several has a life total of their own.
      own = case who of
        PlayerRef.Relative relation | relation /= PlayerRelation.You -> PlayerRef.Candidate
        PlayerRef.EachInSlot _ -> PlayerRef.Candidate
        PlayerRef.EachPlayerExcept _ -> PlayerRef.Candidate
        _ -> who
      half literal zone = Count.halved (Grammar.exactly ("half " <> literal) (Quantity.Count (Count.members zone own (Filter.And []))))
      pair = PlayerQuantity.MkPlayerQuantity who
      draws, discards, mills, blights, scries, surveils, gains, loses, forfeits, randomly, searches, gets :: Grammar Effect
      draws = Grammar.embed (\n -> Effect.Draw Draw.MkDraw {Draw.player = who, Draw.quantity = n, Draw.slot = Nothing, Draw.drawers = Nothing, Draw.counted = Nothing, Draw.among = Nothing, Draw.fromBottom = False}) (\e -> case e of Effect.Draw d -> Just (Draw.quantity d); _ -> Nothing) (Grammar.before (verb "draw" "draws") drawn)
      discards = Grammar.embed (\n -> Effect.Discard (Discard.Counted CountedDiscard.MkCountedDiscard {CountedDiscard.player = who, CountedDiscard.quantity = n, CountedDiscard.discarded = Nothing, CountedDiscard.revealed = False})) (\e -> case e of Effect.Discard (Discard.Counted d) | not (CountedDiscard.revealed d) -> Just (CountedDiscard.quantity d); _ -> Nothing) (Grammar.before (verb "discard" "discards") (Grammar.choice [cards, half ("the cards in " <> their <> " hand") Zone.Hand]))
      mills =
        let milled slot = Grammar.embed (\n -> Effect.Mill Mill.MkMill {Mill.player = who, Mill.quantity = n, Mill.tally = Nothing, Mill.slot = slot}) (\e -> case e of Effect.Mill m -> Just (Mill.quantity m); _ -> Nothing) (Grammar.before (verb "mill" "mills") (Grammar.choice [cards, half (their <> " library") Zone.Library]))
            among :: Grammar Effect
            among = Reference.noting (\_ s -> s {Scope.pile = Just (Pile.heap Scope.Milled who)}) (milled (Just Pile.milledSlot))
         in Grammar.foreseeing (Monad.guard (who == Reference.you) *> [" from among them ", " from among the milled cards", " from among the cards milled this way", " milled this way into ", " milled this way to ", " milled this way onto "]) among (milled Nothing)
      -- CR 701.68a.
      blights = Grammar.embed (\n -> Effect.Blight Blight.MkBlight {Blight.player = who, Blight.quantity = n, Blight.slot = Nothing}) (\e -> case e of Effect.Blight b -> Just (Blight.quantity b); _ -> Nothing) (Grammar.before (verb "blight" "blights") Number.amount)
      scries = Grammar.embed (Effect.Scry . pair) (\e -> case e of Effect.Scry q -> Just (PlayerQuantity.quantity q); _ -> Nothing) (Grammar.choice [Grammar.before (verb "scry" "scries") Number.amount, Scope.rarely (Grammar.before (verb "scry" "scries" <> "a number of cards equal to ") Count.amount)])
      surveils = Grammar.embed (\n -> Effect.Surveil Surveil.MkSurveil {Surveil.player = who, Surveil.quantity = n, Surveil.slot = Nothing}) (\e -> case e of Effect.Surveil v -> Just (Surveil.quantity v); _ -> Nothing) (Grammar.before (verb "surveil" "surveils") Number.amount)
      gains = Grammar.embed (Effect.GainLife . pair) (\e -> case e of Effect.GainLife q -> Just (PlayerQuantity.quantity q); _ -> Nothing) (Grammar.before (verb "gain" "gains") life)
      loses = Grammar.embed (\n -> Effect.LoseLife LifeLoss.MkLifeLoss {LifeLoss.player = who, LifeLoss.quantity = n, LifeLoss.cause = LifeLossCause.ByEffect, LifeLoss.tally = Nothing}) (\e -> case e of Effect.LoseLife l -> Just (LifeLoss.quantity l); _ -> Nothing) (Grammar.before (verb "lose" "loses") life)
      forfeits = Grammar.exactly (verb "lose" "loses" <> "the game") (Effect.LoseGame who)
      -- CR 701.9b.
      randomly =
        Grammar.embed
          (\n -> Effect.Discard (Discard.These TheseDiscard.MkTheseDiscard {TheseDiscard.cards = ObjectRef.RandomCard RandomCard.MkRandomCard {RandomCard.zone = HiddenZone.Hand, RandomCard.player = who, RandomCard.filter = Filter.And [], RandomCard.count = n}, TheseDiscard.discarded = Nothing}))
          (\e -> case e of Effect.Discard (Discard.These d) | ObjectRef.RandomCard c <- TheseDiscard.cards d -> Just (RandomCard.count c); _ -> Nothing)
          (Grammar.before (verb "discard" "discards") (Grammar.after plain " at random"))
      searches = Searching.searched person who
      skips = Turn.skipping (unspaced "skip" "skips") (if who == Reference.you then "your" else "their") who
      investigates, manifests, discovers, incubates, amasses, extra, shuffles, wins, skips :: Grammar Effect
      investigates =
        let clues = Grammar.embed (\n -> Effect.Create (Minting.creating who EntryRiders.defaultValue n Predefined.clue) {Create.investigate = True}) (\e -> case e of Effect.Create c -> Just (Create.quantity c); _ -> Nothing)
            times = Grammar.after (Grammar.choice [Number.thatMuch "that many", Number.x]) " times"
         in Grammar.before (unspaced "investigate" "investigates") $
              clues (Grammar.choice [Grammar.exactly "" (Quantity.Literal 1), Grammar.before " " times, Grammar.before " for each " (Count.counting Oracle.Filter.Singular), Grammar.before " once for each " (Count.counting Oracle.Filter.Singular)])
      unspaced base third = if person == Mood.Third then third else base
      -- What was manifested is a creature (CR 701.40a).
      manifests = Reference.filling "manifested" (\e -> case e of Effect.ManifestDread m -> ManifestDread.slot m; _ -> Nothing) (\slot e -> case e of Effect.ManifestDread m -> Effect.ManifestDread m {ManifestDread.slot = slot}; _ -> e) (\slot _ s -> s {Scope.antecedent = [slot], Scope.called = [], Scope.gathered = Nothing, Scope.plural = False}) $ Grammar.exactly (verb "manifest" "manifests" <> "dread") (Effect.ManifestDread ManifestDread.MkManifestDread {ManifestDread.player = who, ManifestDread.quantity = Quantity.Literal 1, ManifestDread.slot = Nothing})
      -- CR 701.57c.
      discovers = Reference.foretold ["the discovered card"] "discovered" (\e -> case e of Effect.Discover d -> Discover.slot d; _ -> Nothing) (\slot e -> case e of Effect.Discover d -> Effect.Discover d {Discover.slot = slot}; _ -> e) (\_ _ s -> s) $ Grammar.embed (\n -> Effect.Discover Discover.MkDiscover {Discover.player = who, Discover.quantity = n, Discover.slot = Nothing}) (\e -> case e of Effect.Discover d -> Just (Discover.quantity d); _ -> Nothing) (Grammar.before (verb "discover" "discovers") Number.amount)
      -- CR 701.53a.
      incubates =
        Grammar.embed
          (\(n, times) -> Effect.Create (Minting.creating who EntryRiders.defaultValue {EntryRiders.counters = Map.singleton (EntryCounter.unconditional CounterKind.PlusOnePlusOne) n} times Predefined.incubator) {Create.individually = times /= Quantity.Literal 1})
          (\e -> case e of Effect.Create c | [n] <- Map.elems (EntryRiders.counters (Create.riders c)) -> Just (n, Create.quantity c); _ -> Nothing)
          (Grammar.before (verb "incubate" "incubates") (Grammar.both Number.amount (Grammar.choice [Grammar.exactly "" (Quantity.Literal 1), Grammar.before " " (Number.literal Number.times), Grammar.before " " (Grammar.after Number.x " times")])))
      -- CR 701.47a.
      amasses =
        Grammar.embed
          (\(kind, n) -> Effect.Amass Amass.MkAmass {Amass.player = who, Amass.quantity = n, Amass.kind = AmassKind.Army kind Color.Black, Amass.slot = Nothing})
          (\e -> case e of Effect.Amass a | AmassKind.Army kind Color.Black <- Amass.kind a -> Just (kind, Amass.quantity a); _ -> Nothing)
          (Grammar.before (verb "amass" "amasses") (Grammar.both (Grammar.after armies " ") Number.amount))
      armies = Grammar.spelled (Maybe.mapMaybe (\kind -> fmap (\word -> (Oracle.Filter.pluralOf word, kind)) (Subtype.creatureTypeWord kind)) Subtype.everyWorded)
      -- CR 500.7.
      extra = Grammar.exactly (verb "take" "takes" <> "an extra turn after this one") (Effect.TakeExtraTurn TakeExtraTurn.MkTakeExtraTurn {TakeExtraTurn.player = who, TakeExtraTurn.skips = Set.empty, TakeExtraTurn.count = TakeExtraTurn.defaultCount, TakeExtraTurn.after = ExtraTurnPlacement.ThisTurn})
      -- CR 701.24a.
      shuffles = Grammar.choice [Grammar.exactly (unspaced "shuffle" "shuffles") (Effect.Shuffle who), Scope.rarely (Grammar.exactly (verb "shuffle" "shuffles" <> (if who == Reference.you then "your library" else "their library")) (Effect.Shuffle who))]
      wins = Grammar.exactly (verb "win" "wins" <> "the game") (Effect.WinGame who)
      keyworded = [investigates, manifests, discovers, incubates, amasses, extra, shuffles]
      crowned, leading :: [Grammar Effect]
      -- Only one player can be the monarch (CR 726.3) or have the initiative (CR
      -- 727.3).
      crowned = fmap (Grammar.exactly (verb "become" "becomes" <> "the monarch") . Effect.BecomeMonarch . Crowned.MkCrowned Crown.Monarch) $ case who of
        PlayerRef.InSlot slot -> [MonarchTarget.InSlot slot]
        _ -> Monad.guard (who == Reference.you) *> [MonarchTarget.TheController]
      leading = Monad.guard (who == Reference.you) *> [Grammar.exactly "take the initiative" (Effect.TakeTheInitiative InitiativeTarget.TheController)]
      gets = Grammar.before (verb "get" "gets") (Grammar.choice (fmap (tokened who) [minBound .. maxBound]))
      spoken = [gains, loses, draws, discards, mills, blights, scries, surveils, forfeits, wins, randomly, searches, gets, takes, skips] <> Hand.actions verb who <> keyworded <> crowned <> leading
      takes = Grammar.before (verb "gain" "gains" <> "control of ") (Control.controlled who)
      sacrifices, takes :: Grammar Effect
      -- CR 701.21a: the player chooses, whether or not the words say so.
      relinquishing n f = PlayerSacrifices.MkPlayerSacrifices {PlayerSacrifices.players = case who of PlayerRef.InSlot slot -> PlayerRef.EachInSlot slot; _ -> who, PlayerSacrifices.who = Nothing, PlayerSacrifices.filter = f, PlayerSacrifices.also = [], PlayerSacrifices.quantity = n, PlayerSacrifices.permanents = Nothing, PlayerSacrifices.buried = Nothing, PlayerSacrifices.selection = CardSelection.ByChoice}
      sacrifices =
        Grammar.embed
          (Effect.PlayerSacrifices . uncurry relinquishing)
          (\e -> case e of Effect.PlayerSacrifices c -> Just (PlayerSacrifices.quantity c, PlayerSacrifices.filter c); _ -> Nothing)
          (Grammar.admitting (const (\e -> who == Reference.you || (Foldable.notElem (Filter.Not Filter.IsSource) . Noun.conjuncts . snd) e)) . Grammar.before (verb "sacrifice" "sacrifices") $ offered)
      offerings :: Grammar (Quantity.Quantity, Noun.Conjunct)
      offerings =
        Grammar.choice
          [ Grammar.partial (\f -> Just (Quantity.Literal 1, f)) (\(n, f) -> Monad.guard (n == Quantity.Literal 1) *> Just f) (Syntax.Cost.articled Noun.Permanent),
            Grammar.both (Grammar.after Number.manifold " ") (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural))
          ]
      -- "A creature of their choice for each blood counter on ~".
      offered = Grammar.choice [chosenBy offerings, Count.perEach (chosenBy offerings), halving, Scope.rarely qualified]
      -- "Half the permanents they control of their choice, rounded down".
      held = case who of
        PlayerRef.InSlot slot -> Filter.HeldByBound Holder.Controller slot
        _ | who == Reference.you -> Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
        _ -> Filter.HeldByRecipient Holder.Controller
      halving =
        Grammar.partial
          (\(q, ()) -> case q of Quantity.Arithmetic (Arithmetic.Quotient x) | Quantity.Count c <- Quotient.quantity x -> Just (q, Noun.conjunction (List.delete held (Noun.conjuncts (Count.Type.filter c)))); _ -> Nothing)
          (\(q, f) -> case q of Quantity.Arithmetic (Arithmetic.Quotient x) | Quotient.quantity x == owning f -> Just (q, ()); _ -> Nothing)
          (Count.halvedOf (Grammar.partial (\f -> Just (owning f, ())) (\(q, ()) -> case q of Quantity.Count c | f <- Noun.conjunction (List.delete held (Noun.conjuncts (Count.Type.filter c))), owning f == q -> Just f; _ -> Nothing) (Grammar.before "half the " (if who == Reference.you then Grammar.after unheld " you control" else Grammar.after unheld " they control of their choice"))))
      owning f = Quantity.Count (Count.members Zone.Battlefield Count.anyone (Noun.conjunction (Noun.conjuncts f <> [held])))
      unheld = Grammar.admitting (const (not . Foldable.any Noun.isHeld . Noun.conjuncts)) (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural))
      -- "Chooses a permanent they control at random and sacrifices it". One that
      -- can't be sacrificed is not offered (CR 608.2d).
      elected :: Grammar Effect
      elected =
        Grammar.embed
          (\((f, qs), how) -> Effect.PlayerSacrifices (relinquishing (Quantity.Literal 1) (Noun.conjunction (filter (/= Filter.And []) (Noun.conjuncts f) <> qs))) {PlayerSacrifices.selection = how})
          (\e -> case e of Effect.PlayerSacrifices c -> let (qs, fs) = List.partition Noun.isQualifier (Noun.conjuncts (PlayerSacrifices.filter c)) in Just ((Noun.conjunction fs, qs), PlayerSacrifices.selection c); _ -> Nothing)
          ( Grammar.mentioning " and sacrifices it" . Grammar.before "chooses " $
              Grammar.both
                (Grammar.both (Grammar.after (Syntax.Cost.articled Noun.Permanent) " they control") (Noun.qualifiers Noun.Permanent Oracle.Filter.Singular))
                (Grammar.choice [Grammar.exactly " at random and sacrifices it" CardSelection.AtRandom, Scope.rarely (Grammar.exactly " and sacrifices it" CardSelection.ByChoice)])
          )
      -- "A permanent of their choice that shares a card type with it".
      qualified =
        Grammar.partial
          (\(f, qs) -> Monad.guard (not (Foldable.null qs)) *> Just (Quantity.Literal 1, Noun.conjunction (filter (/= Filter.And []) (Noun.conjuncts f) <> qs)))
          (\(n, f) -> Monad.guard (n == Quantity.Literal 1) *> (let (qs, fs) = List.partition Noun.isQualifier (Noun.conjuncts f) in Just (Noun.conjunction fs, qs)))
          (Grammar.both (Grammar.after (Syntax.Cost.articled Noun.Permanent) " of their choice") (Noun.qualifiers Noun.Permanent Oracle.Filter.Singular))
      chosenBy g = if who == Reference.you then g else Grammar.choice [Grammar.after g " of their choice", Scope.rarely g]
      shelved = Monad.guard (person == Mood.Third || who == Reference.you) *> (Library.performs who <> Conjuring.performs verb_ who)
   in Grammar.choice . (<> shelved) $ case person of
        -- "Gain 3 life" is no instruction Oracle text gives; "you gain" is.
        Mood.Imperative -> [sacrifices, draws, discards, mills, blights, scries, surveils, randomly, searches, takes, skips] <> keyworded <> Hand.actions verb who
        Mood.Third -> Return.returns who : sacrifices : elected : Pile.turns person who : spoken
        -- What you may do and act on having done is read as a cost.
        Mood.Second -> Scope.rarely (Reference.laxly sacrifices) : spoken
        Mood.Bare -> spoken <> (case who of PlayerRef.InSlot _ -> [sacrifices]; PlayerRef.HolderOfBound {} -> [Pile.turns person who]; _ -> [])

-- | The counters of one kind a player gets (CR 122.1), of which energy and
-- tickets go by their symbols (CR 107.14, CR 107.17).
tokened :: PlayerRef.PlayerRef -> PlayerCounterKind.PlayerCounterKind -> Grammar Effect
tokened who kind =
  let word = Text.unpack (Cost.playerCounterWord kind)
      named = (Number.counted (word <> " counter") (word <> " counters"), "a number of " <> word <> " counters equal to ")
      sigil one = (Grammar.choice [Number.literal (Number.symbols one), Grammar.after (Grammar.choice [Number.thatMuch "that many", Number.x]) (" " <> one)], "an amount of " <> one <> " equal to ")
      (plain, equal) = case kind of
        PlayerCounterKind.Energy -> sigil "{E}"
        PlayerCounterKind.Ticket -> sigil "{TK}"
        PlayerCounterKind.Poison -> named
        PlayerCounterKind.Rad -> named
        PlayerCounterKind.Experience -> named
        PlayerCounterKind.Point -> named
        PlayerCounterKind.Contract -> named
        PlayerCounterKind.Merch -> sigil "\10070"
        PlayerCounterKind.Spark -> named
        PlayerCounterKind.Token -> named
   in Grammar.embed
        (\n -> Effect.GainPlayerCounters PlayerCounters.MkPlayerCounters {PlayerCounters.player = who, PlayerCounters.kind = kind, PlayerCounters.quantity = n, PlayerCounters.also = []})
        (\e -> case e of Effect.GainPlayerCounters c -> Just (PlayerCounters.quantity c); _ -> Nothing)
        (Grammar.choice [Count.scaled plain, plain, Count.halfX (word <> " counters"), Grammar.before equal Count.amount])

-- | "Each player may discard a card", which each of them chooses to or not (CR
-- 608.2e).
shed :: Grammar Effect
shed =
  let make (who, n) = Effect.Discard (Discard.AnyNumber AnyNumberDiscard.MkAnyNumberDiscard {AnyNumberDiscard.player = who, AnyNumberDiscard.cards = AnyNumberMatching.MkAnyNumberMatching {AnyNumberMatching.filter = Filter.And [], AnyNumberMatching.atMost = Just n}, AnyNumberDiscard.discarded = Nothing})
      match e = case e of
        Effect.Discard (Discard.AnyNumber d) -> fmap ((,) (AnyNumberDiscard.player d)) (AnyNumberMatching.atMost (AnyNumberDiscard.cards d))
        _ -> Nothing
      whom = Grammar.spelled (fmap (Bifunctor.bimap Text.pack PlayerRef.Relative) [("each player", PlayerRelation.AnyPlayer), ("each opponent", PlayerRelation.Opponent), ("each player on your team", PlayerRelation.YourTeam)])
   in Reference.forgetting (Grammar.embed make match (Grammar.both (Grammar.after whom " may discard ") (Grammar.choice [Grammar.exactly "a card" (Quantity.Literal 1), Grammar.before "up to " (Grammar.after (Number.literal Number.several) " cards")])))

-- | 'action', and what is done in a number the words after may ask for: "each
-- opponent loses 3 life. You gain life equal to the life lost this way", "discard
-- any number of cards, then draw that many cards".
tallied :: Mood.Person -> PlayerRef.PlayerRef -> Grammar Effect
tallied person who =
  let one = Foldable.elem person [Mood.Imperative, Mood.Second, Mood.Bare] || (case who of PlayerRef.InSlot _ -> True; _ -> False)
      verb base third = if person == Mood.Third then third else base
      cards = Grammar.choice [Grammar.exactly "cards" (Filter.And []), Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural)]
      shedding f = Effect.Discard (Discard.AnyNumber AnyNumberDiscard.MkAnyNumberDiscard {AnyNumberDiscard.player = who, AnyNumberDiscard.cards = AnyNumberMatching.MkAnyNumberMatching {AnyNumberMatching.filter = f, AnyNumberMatching.atMost = Nothing}, AnyNumberDiscard.discarded = Nothing})
      sheds, offers :: Grammar Effect
      sheds = Grammar.embed shedding (\e -> case e of Effect.Discard (Discard.AnyNumber d) -> Just (AnyNumberMatching.filter (AnyNumberDiscard.cards d)); _ -> Nothing) (Grammar.before (verb "discard any number of " "discards any number of ") cards)
      mine = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
      offering f = Effect.Sacrifice (SacrificeEffect.MkSacrificeEffect (ObjectRef.ChosenPermanents (Picking.pick (HowMany.UpTo Nothing) (Noun.conjunction (Noun.conjuncts f <> [mine])))) Sacrificer.EffectController Nothing Nothing)
      offered e = case e of
        Effect.Sacrifice x | ObjectRef.ChosenPermanents c <- SacrificeEffect.ref x, fs <- Noun.conjuncts (ChosenPermanents.filter c), Foldable.elem mine fs -> Just (Noun.conjunction (List.delete mine fs))
        _ -> Nothing
      phrase = Noun.phrase Noun.Permanent Oracle.Filter.Plural
      offers = Grammar.choice (Monad.guard (who == Reference.you) *> [Grammar.embed offering offered (Grammar.before "sacrifice any number of " (Grammar.choice [described, Grammar.after described " you control"]))])
      described = Noun.filtered (Grammar.choice [Grammar.before "other " (Reference.other phrase), phrase])
      -- "Reveal any number of blue cards in your hand" (CR 701.20a).
      seen = SlotName.MkSlotName (Text.pack "revealed")
      revealing f = Effect.Reveal Reveal.MkReveal {Reveal.ref = ObjectRef.ChosenCardInHand ChosenCardInHand.MkChosenCardInHand {ChosenCardInHand.player = Reference.you, ChosenCardInHand.filter = f, ChosenCardInHand.count = HowMany.UpTo Nothing, ChosenCardInHand.onePer = Nothing}, Reveal.slot = Just seen, Reveal.revealer = Nothing}
      reveals :: [Grammar Effect]
      reveals = Monad.guard (who == Reference.you) *> [Reference.noting (\_ s -> s {Scope.shown = Just seen}) (Grammar.embed revealing (\e -> case e of Effect.Reveal r | ObjectRef.ChosenCardInHand c <- Reveal.ref r -> Just (ChosenCardInHand.filter c); _ -> Nothing) (Grammar.before "reveal any number of " (Grammar.after cards " in your hand")))]
      get e = case e of
        Effect.Discard (Discard.AnyNumber d) -> AnyNumberDiscard.discarded d
        Effect.LoseLife l -> LifeLoss.tally l
        Effect.Sacrifice x | ObjectRef.ChosenPermanents _ <- SacrificeEffect.ref x -> SacrificeEffect.sacrificed x
        _ -> Just (SlotName.MkSlotName Text.empty)
      set slot e = case e of
        Effect.Discard (Discard.AnyNumber d) -> Effect.Discard (Discard.AnyNumber d {AnyNumberDiscard.discarded = slot})
        Effect.LoseLife l -> Effect.LoseLife l {LifeLoss.tally = slot}
        Effect.Sacrifice x -> Effect.Sacrifice x {SacrificeEffect.sacrificed = slot}
        _ -> e
      noted slot e = case e of
        Effect.Discard _ -> Scope.tallying True ("card discarded", "cards discarded") (Quantity.BoundCount slot)
        Effect.LoseLife _ -> \s -> Scope.tallying (Maybe.isNothing (Scope.much s)) ("life lost", "") (Quantity.InSlot slot) s
        _ -> \s -> Foldable.foldr (\names -> Scope.tallying True names (Quantity.InSlot slot)) s (("permanent sacrificed", "permanents sacrificed") : foldMap named (offered e))
      -- "Creature sacrificed this way", of creatures alone.
      named f = case f of
        Filter.HasCardType t -> [(Text.unpack (Oracle.Filter.cardType Oracle.Filter.Singular t) <> " sacrificed", Text.unpack (Oracle.Filter.cardType Oracle.Filter.Plural t) <> " sacrificed")]
        _ -> []
      -- A slot only where later words ask for the number.
      asking name phrases kind g =
        let whole = held False
            held later = Reference.noting uncounted (Reference.filling name (\e -> if kind e then get e else Just (SlotName.MkSlotName Text.empty)) set (\slot e s -> (noted slot e s) {Scope.awaited = if later then Set.insert slot (Scope.awaited s) else Scope.awaited s}) g)
            prompts = Text.isInfixOf (Text.pack "when you discard one or more cards this way")
            asks t = Foldable.any (\w -> Text.isInfixOf (Text.pack w) t) (phrases :: [String])
         in g {Grammar.parse = \s t -> Grammar.parse (if asks t then held (prompts t) else g) s t, Grammar.render = \s e -> if kind e && Maybe.isJust (get e) then Grammar.render whole s e else Grammar.render g s e}
      -- "That many" is of these, and not of what came before them.
      uncounted e s = case e of
        Effect.LoseLife _ -> s
        _ | Maybe.isNothing (get e) -> s {Scope.much = Nothing}
        _ -> s
      losing e = case e of
        Effect.LoseLife _ -> True
        _ -> False
   in Grammar.choice (asking "lost" ["life lost this way", " that much life"] losing (action person who) : reveals <> (Monad.guard one *> [asking "discarded" ["discarded this way", "when you discard one or more cards this way", "that many", "that much"] (const True) sheds, asking "sacrificed" ["sacrificed this way", "that many", "that much"] (const True) offers]))

-- | One thing a player does, or several run together: "mill two cards, draw two
-- cards, then discard two cards".
performed :: Grammar [Modification.Modification Ability] -> Mood.Person -> PlayerRef.PlayerRef -> Grammar [Effect]
performed quotation person who =
  let g = Doing.kept (tallied person who)
      -- One "create" is one instruction, however many kinds it lists (CR 608.2f),
      -- its kinds entering alike.
      make ((tapped, attacking), (n, c) :| more) = Effect.Create (Minting.creating who EntryRiders.defaultValue {EntryRiders.tapped = tapped, EntryRiders.attacking = attacking} n c) {Create.also = fmap (uncurry CreatePart.MkCreatePart) more}
      alike ks = do
        (_, (tapped, _)) :| _ <- NonEmpty.nonEmpty ks
        Monad.guard (Foldable.all ((== tapped) . fst . snd) ks)
        fmap ((,) tapped) (NonEmpty.nonEmpty (fmap (fmap snd) ks))
      created :: Grammar Effect
      created =
        Grammar.admitting (\s _ -> not (Scope.tokened s)) $
          Grammar.embed
            make
            (\e -> case e of Effect.Create c -> Just ((EntryRiders.tapped (Create.riders c), EntryRiders.attacking (Create.riders c)), fmap (\part -> (CreatePart.quantity part, CreatePart.card part)) (Create.parts c)); _ -> Nothing)
            (Grammar.choice [forEach charging, Grammar.partial (\(tapped, ks) -> Just ((tapped, Nothing), ks)) (\((tapped, attacking), ks) -> Monad.guard (Maybe.isNothing attacking) *> Just (tapped, ks)) minted, charging])
      -- "A Royal Role token attached to target creature" (CR 303.4i).
      hosted =
        Grammar.partial
          (\(e, slot) -> case e of Effect.Create c | Foldable.null (Create.also c), Create.quantity c == Quantity.Literal 1 -> Just (Effect.Create (attachedTo (Just (EntryHost.Specified False slot)) c)); _ -> Nothing)
          (\e -> case e of Effect.Create c | Just (EntryHost.Specified False slot) <- EntryRiders.attachedTo (Create.riders c) -> Just (Effect.Create (attachedTo Nothing c), slot); _ -> Nothing)
          (Grammar.mentioning " attached to " (Grammar.both created Attaching.entering))
      -- "That's blocking target creature attacking you" (CR 509.4).
      guarding =
        Grammar.partial
          (\(e, slot) -> case e of Effect.Create c | Maybe.isNothing (EntryRiders.attacking (Create.riders c)) -> Just (Effect.Create (against (Just (EntryBlock.Specified slot)) c)); _ -> Nothing)
          (\e -> case e of Effect.Create c | Just (EntryBlock.Specified slot) <- EntryRiders.blocking (Create.riders c) -> Just (Effect.Create (against Nothing c), slot); _ -> Nothing)
          (Grammar.mentioning " blocking " (Grammar.both created (Grammar.before " that's blocking " (Grammar.choice [Reference.fought, Reference.targetPermanent Oracle.Filter.Singular]))))
      against attacker c = c {Create.riders = (Create.riders c) {EntryRiders.blocking = attacker}}
      attachedTo host c = c {Create.riders = (Create.riders c) {EntryRiders.attachedTo = host}}
      -- CR 508.4.
      charging =
        Grammar.mentioning "attacking" $
          Grammar.choice
            [ Grammar.partial
                (\((tapped, ks), whom) -> Monad.guard (tapped == TapState.Untapped) *> Just ((TapState.Tapped, Just whom), ks))
                (\((tapped, whom), ks) -> Monad.guard (tapped == TapState.Tapped) *> fmap ((,) (TapState.Untapped, ks)) whom)
                (thatAre "tapped and attacking"),
              Grammar.partial
                (\((tapped, ks), whom) -> Monad.guard (tapped == TapState.Untapped) *> Just ((tapped, Just whom), ks))
                (\((tapped, whom), ks) -> Monad.guard (tapped == TapState.Untapped) *> fmap ((,) (tapped, ks)) whom)
                (thatAre "attacking"),
              -- "Create a tapped 1/1 white Soldier creature token that's attacking."
              Scope.rarely (Grammar.partial (\((tapped, ks), whom) -> Monad.guard (tapped == TapState.Tapped) *> Just ((tapped, Just whom), ks)) (\((tapped, whom), ks) -> Monad.guard (tapped == TapState.Tapped) *> fmap ((,) (tapped, ks)) whom) (thatAre "attacking"))
            ]
      thatAre how = Grammar.both (Grammar.choice [Grammar.admitting (const single) (Grammar.after minted (" that's " <> how)), Grammar.admitting (const (not . single)) (Grammar.after minted (" that are " <> how))]) charged
      charged = Grammar.choice [Grammar.exactly "" EntryAttack.Chosen, Grammar.embed EntryAttack.ThatPlayer (\a -> case a of EntryAttack.ThatPlayer slot -> Just slot; _ -> Nothing) (Grammar.before " " Reference.thatPlayer), Grammar.embed EntryAttack.UnderPlayer (\a -> case a of EntryAttack.UnderPlayer slot -> Just slot; _ -> Nothing) (Grammar.before " " (Grammar.after Reference.thatPlayer " or a planeswalker they control"))]
      -- "That's tapped and attacking for each creature card in your graveyard".
      forEach = Grammar.partial (\(q, (how, c)) -> Just (how, (q, c) :| [])) (\(how, ks) -> case ks of (q, c) :| [] -> Just (q, (how, c)); _ -> Nothing) . Count.perEach . Grammar.partial (\(how, ks) -> case ks of (n, c) :| [] -> Just (n, (how, c)); _ -> Nothing) (\(n, (how, c)) -> Just (how, (n, c) :| []))
      -- "Draws cards equal to the number of cards in their hand, then discards that
      -- many cards", counted once (CR 608.2h).
      once (a, b) = do
        q <- SharedAmount.stated [a]
        Monad.guard (SharedAmount.stated [b] == Just q && SharedAmount.standing q)
        Just (SharedAmount.bind SharedAmount.counted q [a, b])
      twice es = case SharedAmount.unbind es of
        Just (q, [a, b]) | SharedAmount.stated [a] == Just q, SharedAmount.stated [b] == Just q -> Just (a, b)
        _ -> Nothing
      single (_, (n, _) :| more) = n == Quantity.Literal 1 && Foldable.null more
      minted =
        Grammar.partial alike (\(tapped, ks) -> Just (fmap (fmap ((,) tapped)) (NonEmpty.toList ks))) (Grammar.listed "and" (Token.tokens quotation))
      -- Card data names no player where it is you.
      whose = if who == Reference.you then PlayerRef.Relative PlayerRelation.You else who
      emblem :: Grammar Effect
      emblem = Grammar.embed (\c -> Effect.CreateEmblem CreateEmblem.MkCreateEmblem {CreateEmblem.card = c, CreateEmblem.player = whose}) (\e -> case e of Effect.CreateEmblem c -> Just (CreateEmblem.card c); _ -> Nothing) (Token.emblem quotation)
   in Grammar.choice
        [ Grammar.only g,
          if person == Mood.Third then PhraseBook.deeds who else Grammar.choice [],
          -- CR 106.4.
          Grammar.only (Grammar.exactly (if person == Mood.Third then "loses all unspent mana" else "lose all unspent mana") (Effect.MoveMana MoveMana.MkMoveMana {MoveMana.from = who, MoveMana.to = Nothing, MoveMana.tally = Nothing})),
          Grammar.before (if person == Mood.Third then "gains control of " else "gain control of ") (Control.seized who),
          Grammar.choice (Monad.guard (person == Mood.Third || person == Mood.Imperative) *> [Hand.wheels who]),
          Grammar.embed (uncurry (:)) List.uncons (Grammar.both (if person == Mood.Third then Pile.turns person who else Grammar.choice []) (Grammar.before ", then " Pile.puts)),
          Searching.buries person who,
          Searching.conceals person who,
          Searching.conceded person who,
          Searching.relinquished person who,
          Searching.sorted person who,
          Grammar.before (if person == Mood.Third then "gets " else "get ") (Reference.forgetting (Grammar.only emblem)),
          Grammar.before (if person == Mood.Third then "gets " else "get ") (Reference.forgetting (Grammar.only (Perpetual.boon quotation who))),
          Grammar.choice (Monad.guard (person == Mood.Imperative) *> [Reference.forgetting (Grammar.only (Perpetual.notedBoon quotation))]),
          Grammar.before (if person == Mood.Third then "creates " else "create ") (Grammar.only (Minting.minting (Reference.forgetting (Grammar.choice [created, hosted, guarding])))),
          Grammar.before (if person == Mood.Third then "creates " else "create ") (Grammar.only (Minting.minting (Reference.forgetting (Grammar.choice [Copying.duplicate quotation who, Copying.entitled who])))),
          Grammar.choice (Monad.guard (person == Mood.Bare) *> [Grammar.only (Copying.spell quotation who)]),
          Grammar.choice (Monad.guard (person == Mood.Imperative) *> [Grammar.only (Minting.minting (Reference.forgetting (Copying.mirrored quotation who)))]),
          Grammar.expecting (Grammar.verbatim ", then ") (Grammar.partial several several (Grammar.listed ", then" g)),
          Grammar.whereSaid [", then discard"] (Grammar.partial once twice (Grammar.both (Reference.stating pure g) (Grammar.before ", then " g))),
          Grammar.expecting (Grammar.verbatim " and ") (Grammar.partial several several (Grammar.listed "and" g)),
          Grammar.expecting (Grammar.verbatim ", then ") . Grammar.partial (Monad.mfilter ((> 2) . Foldable.length) . Just) (Monad.mfilter ((> 2) . Foldable.length) . Just) $ Grammar.separated (Grammar.word ", then ") g
        ]

-- | Whom one of 'action''s effects is about.
actor :: Effect -> [PlayerRef.PlayerRef]
actor e = case e of
  Effect.Draw d -> [Draw.player d]
  Effect.Discard (Discard.Counted d) -> [CountedDiscard.player d]
  Effect.Discard (Discard.AnyNumber d) -> [AnyNumberDiscard.player d]
  Effect.Mill m -> [Mill.player m]
  Effect.Blight b -> [Blight.player b]
  Effect.Scry q -> [PlayerQuantity.player q]
  Effect.Surveil v -> [Surveil.player v]
  Effect.GainLife q -> [PlayerQuantity.player q]
  Effect.LoseLife l -> [LifeLoss.player l]
  Effect.LoseGame p -> [p]
  Effect.Discard (Discard.These d) | ObjectRef.RandomCard c <- TheseDiscard.cards d -> [RandomCard.player c]
  Effect.Search x -> [Search.searcher x]
  Effect.Create c -> [Create.creator c]
  Effect.CreateCopy c -> [CreateCopy.creator c]
  Effect.CreateEmblem c -> [if CreateEmblem.player c == PlayerRef.Relative PlayerRelation.You then Reference.you else CreateEmblem.player c]
  Effect.MoveMana m -> [MoveMana.from m]
  Effect.PlayerSacrifices c -> [case PlayerSacrifices.players c of PlayerRef.EachInSlot slot -> PlayerRef.InSlot slot; p -> p]
  Effect.GainPlayerCounters c -> [PlayerCounters.player c]
  Effect.BecomeMonarch c -> case Crowned.player c of
    MonarchTarget.InSlot slot -> [PlayerRef.InSlot slot]
    MonarchTarget.TheController -> [Reference.you]
    MonarchTarget.ControllerOfSource -> []
    MonarchTarget.Nobody -> []
  Effect.ManifestDread m -> [ManifestDread.player m]
  Effect.Discover d -> [Discover.player d]
  Effect.Amass a -> [Amass.player a]
  Effect.TakeExtraTurn t -> [TakeExtraTurn.player t]
  Effect.SkipPhase k -> [SkipPhase.player k]
  Effect.Shuffle p -> [p]
  Effect.WinGame p -> [p]
  Effect.GainControl g -> [GainControl.to g]
  Effect.Reveal r | who@(_ : _) <- atop (Reveal.ref r) -> who
  Effect.MoveToZone m | who@(_ : _) <- atop (MoveToZone.ref m) <> Return.putting (MoveToZone.ref m) -> who
  Effect.ShuffleIntoLibrary x -> Foldable.toList (ShuffleIntoLibrary.library x)
  Effect.Cloak x -> [Cloak.player x]
  Effect.ArmDelayedTrigger a -> foldMap (pure . Boon.player) (ArmDelayedTrigger.boon a)
  _ | who@(_ : _) <- Conjuring.actor e -> who
  _ -> Hand.actor e

-- | Whose the cards are.
atop :: ObjectRef.ObjectRef -> [PlayerRef.PlayerRef]
atop r = case r of
  ObjectRef.TopOfLibrary t -> [TopOfLibrary.player t]
  ObjectRef.TopOfLibraryUntil t -> [TopOfLibraryUntil.player t]
  ObjectRef.ChosenCardInHand c -> [ChosenCardInHand.player c]
  ObjectRef.EachCardInHiddenZone c -> case EachCardInHiddenZone.scope c of
    ZoneScope.InSlot slot -> [PlayerRef.InSlot slot]
    ZoneScope.Scoped (PlayerScope.Related relation) -> [PlayerRef.Relative relation]
    _ -> []
  _ -> []
