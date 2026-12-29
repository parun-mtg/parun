{-# LANGUAGE Safe #-}

-- Offers to cast a card as an ability resolves (CR 608.2g).
module Parun.Oracle.Syntax.Offer where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Casting as Casting
import qualified Parun.Oracle.Syntax.Condition as Condition
import qualified Parun.Oracle.Syntax.Conditional as Conditional
import qualified Parun.Oracle.Syntax.Cost as Syntax.Cost
import qualified Parun.Oracle.Syntax.Exiled as Exiled
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Pile as Pile
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Sentence as Sentence
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CastObligation as CastObligation
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.CastRepetition as CastRepetition
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.EachCardInExiledPile as EachCardInExiledPile
import qualified Parun.Types.EachCardInGraveyard as EachCardInGraveyard
import qualified Parun.Types.EachCardInHiddenZone as EachCardInHiddenZone
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantLookAtExiled as GrantLookAtExiled
import qualified Parun.Types.GrantPlayFromExile as GrantPlayFromExile
import qualified Parun.Types.GrantZone as GrantZone
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.InsteadCost as InsteadCost
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaValuePayment as ManaValuePayment
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OfferCast as OfferCast
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Replace as Replace
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.UpToCasts as UpToCasts
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChangePattern as ZoneChangePattern
import qualified Parun.Types.ZoneChangeR as ZoneChangeR
import qualified Parun.Types.ZoneScope as ZoneScope

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | "You may cast a spell with mana value 3 or less from your hand without paying
-- its mana cost", "you may cast target instant or sorcery card from your
-- graveyard. If that spell would be put into your graveyard, exile it instead"
-- (CR 608.2g, CR 614.1a).
offered :: Grammar [Effect]
offered =
  let slot = SlotName.MkSlotName (Text.pack "spell")
      none = Filter.And []
      -- As a card is cast, what it is asked to be is asked of the spell.
      make ((((verb, (again, (ref, f))), free), spending), away) =
        let offer = (offerOf ref (priced free) {CastOffer.restriction = Monad.guard (f /= none) *> Just f, CastOffer.spending = spending}) {OfferCast.verb = verb, OfferCast.repetition = again}
         in if away then [Effect.OfferCast offer {OfferCast.slot = Just slot}, banished Duration.Indefinite slot] else [Effect.OfferCast offer]
      match es = case es of
        Effect.OfferCast o : rest -> do
          ref <- OfferCast.ref o
          let offer = OfferCast.offer o
              read_ = ((((OfferCast.verb o, (OfferCast.repetition o, (ref, Maybe.fromMaybe none (CastOffer.restriction offer)))), CastOffer.withoutPayingManaCost offer), CastOffer.spending offer), not (Foldable.null rest))
          Monad.guard (make read_ == es)
          Just read_
        _ -> Nothing
      once verb = Grammar.partial (\what -> Just (verb, (CastRepetition.Once, what))) (\(v, (again, what)) -> Monad.guard (v == verb && again == CastRepetition.Once) *> Just what)
      targeted :: Grammar (ObjectRef.ObjectRef, Noun.Conjunct)
      targeted = Grammar.partial (\chosen_ -> Just (ObjectRef.InSlot chosen_, none)) (\(ref, f) -> case ref of ObjectRef.InSlot chosen_ | f == none -> Just chosen_; _ -> Nothing) cardInGraveyard
      alone = Grammar.admitting (\s _ -> Maybe.isNothing (Scope.apiece s)) targeted
      itself :: Grammar (ObjectRef.ObjectRef, Noun.Conjunct)
      -- Elsewhere it is a permission ('Casting.zoned').
      itself = Grammar.admitting (\s _ -> Scope.responding s) (Grammar.exactly (Reference.self <> " from your graveyard") (ObjectRef.InSlot Target.selfSlot, none))
      swapped = Grammar.partial (\(f, ref) -> Just (ref, f)) (\(ref, f) -> Just (f, ref))
      spell = swapped (Grammar.both (Noun.workedOut (Syntax.Cost.articled Noun.Spell)) origin)
      -- "From your hand with mana value less than or equal to that damage".
      after_ =
        Grammar.partial
          (\((ref, f), g) -> Just (ref, Noun.conjunction (Noun.conjuncts f <> [g])))
          (\(ref, f) -> List.unsnoc (Noun.conjuncts f) >>= \(fs, g) -> Just ((ref, Noun.conjunction fs), g))
          (Grammar.both spell (Grammar.before " with " (Noun.workedOut (Grammar.choice [Noun.outnumbered, Noun.measured]))))
      repeated = Grammar.partial (\what -> Just (PermissionVerb.Cast, (CastRepetition.AnyNumber, what))) (\(v, (again, what)) -> Monad.guard (v == PermissionVerb.Cast && again == CastRepetition.AnyNumber) *> Just what)
      several =
        repeated
          (Grammar.before "any number of " (swapped (Grammar.both (Noun.workedOut (Noun.filtered (Noun.phrase Noun.Spell Oracle.Filter.Plural))) origin)))
      deed =
        Grammar.choice
          [ Grammar.both
              (Grammar.choice [once PermissionVerb.Cast (Grammar.before "cast " (Grammar.choice [spell, after_, alone, itself])), once PermissionVerb.Play (Grammar.before "play " alone)])
              (Grammar.choice [Grammar.exactly " without paying its mana cost" True, Grammar.exactly "" False]),
            -- One target for each opponent, each of which may be cast.
            Grammar.both
              (Grammar.admitting (\s _ -> Maybe.isJust (Scope.apiece s)) (repeated (Grammar.before "cast " targeted)))
              (Grammar.exactly " without paying its mana cost" True),
            Grammar.both (Grammar.before "cast " several) (Grammar.choice [Grammar.exactly " without paying their mana costs" True, Grammar.exactly "" False])
          ]
   in Reference.forgetting (Grammar.partial (Just . make) match (Grammar.before "you may " (Grammar.both (Grammar.both deed Pile.spendable) instead)))

-- | Where a spell offered is cast from: a hand, a graveyard, or among the cards
-- of a hand just seen or that the source's own abilities exiled (CR 607.2a).
origin :: Grammar ObjectRef.ObjectRef
origin =
  let hand scope = ObjectRef.EachCardInHiddenZone EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = HiddenZone.Hand, EachCardInHiddenZone.scope = scope, EachCardInHiddenZone.filter = Nothing}
      graveyard scope = ObjectRef.EachCardInGraveyard EachCardInGraveyard.MkEachCardInGraveyard {EachCardInGraveyard.graveyards = scope, EachCardInGraveyard.filter = Filter.And []}
      related = ZoneScope.Scoped . PlayerScope.Related
      linked = Grammar.partial (\((), whose) -> Just (piled whose)) (\r -> Foldable.find ((== r) . piled) [[], [Exiled.owned]] >>= \whose -> Just ((), whose)) (Grammar.both (Grammar.word " from among cards") (Grammar.after Exiled.whose (" exiled with " <> Reference.self)))
      piled whose = ObjectRef.EachCardInExiledPile EachCardInExiledPile.MkEachCardInExiledPile {EachCardInExiledPile.pile = ExiledPile.OwnAbilities, EachCardInExiledPile.filter = Monad.guard (not (Foldable.null whose)) *> Just (Noun.conjunction whose), EachCardInExiledPile.top = False, EachCardInExiledPile.departed = False}
      seen h = case Scope.holder h of
        PlayerRef.InSlot slot | Scope.entire h -> [Grammar.exactly " from among those cards" (hand (ZoneScope.InSlot slot)), Scope.rarely (Grammar.exactly " from their hand" (hand (ZoneScope.InSlot slot)))]
        _ -> []
      theirs slot = Grammar.exactly " from that player's graveyard" (graveyard (ZoneScope.InSlot slot))
      worded s =
        Grammar.choice $
          [ Grammar.exactly " from your hand" (hand (related PlayerRelation.You)),
            Grammar.exactly " from your graveyard" (graveyard (related PlayerRelation.You)),
            Grammar.exactly " from a graveyard" (graveyard (related PlayerRelation.AnyPlayer)),
            linked
          ]
            <> foldMap (pure . theirs) (Scope.person s)
            <> foldMap seen (Scope.hand s)
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting [" from "], Grammar.parse = \s t -> Grammar.parse (worded s) s t, Grammar.render = \s r -> Grammar.render (worded s) s r}

-- | A target card in a graveyard, there to be cast.
cardInGraveyard :: Grammar SlotName.SlotName
cardInGraveyard = Grammar.choice (Reference.targetCardOfTheirs Oracle.Filter.Singular : fmap (\relation -> Reference.targetCard relation Oracle.Filter.Singular) [PlayerRelation.You, PlayerRelation.Opponent, PlayerRelation.AnyPlayer])

-- | "If that spell would be put into your graveyard, exile it instead", or not.
instead :: Grammar Bool
instead =
  let worded spell = fmap (\whose -> Grammar.exactly (". if " <> spell <> " would be put into " <> whose <> " graveyard, exile it instead") True) ["your", "a", "their"]
   in Grammar.choice (Grammar.exactly "" False : worded "that spell" <> fmap Scope.rarely (worded "a spell cast this way"))

-- | What was cast is exiled rather than put into a graveyard.
banished :: Duration.Duration -> SlotName.SlotName -> Effect
banished duration slot =
  Effect.Replace
    Replace.MkReplace
      { Replace.duration = duration,
        Replace.uses = Uses.Unlimited,
        Replace.origin = ReplacementOrigin.Other,
        Replace.condition = Nothing,
        Replace.effect =
          ReplacementEffect.ZoneChangeR
            ZoneChangeR.MkZoneChangeR
              { ZoneChangeR.matching = ZoneChangePattern.MkZoneChangePattern {ZoneChangePattern.whenDestination = Just Zone.Graveyard, ZoneChangePattern.whoseObject = ControllerRelation.Related PlayerRelation.AnyPlayer, ZoneChangePattern.whatObject = Filter.IsBound slot, ZoneChangePattern.whenDiscarded = Nothing, ZoneChangePattern.causedBy = Nothing, ZoneChangePattern.duringResolution = False},
                ZoneChangeR.destination = Zone.Exile,
                ZoneChangeR.revealing = False,
                ZoneChangeR.shuffling = False,
                ZoneChangeR.position = LibraryPosition.defaultValue,
                ZoneChangeR.optional = False,
                ZoneChangeR.counters = Nothing,
                ZoneChangeR.riders = Seq.empty
              }
      }

-- | "You may cast target artifact card from your graveyard this turn" (CR
-- 611.2a), and what becomes of the spell.
lent :: Grammar [Effect]
lent =
  let make ((verb, (chosen_, free)), away) =
        let leave = case Pile.permission Duration.UntilEndOfTurn verb (ObjectRef.InSlot chosen_) ManaSpending.AsProduced of
              Effect.GrantPlayFromExile g -> Effect.GrantPlayFromExile g {GrantPlayFromExile.zone = GrantZone.Graveyard, GrantPlayFromExile.alternativeCost = Monad.guard free *> Just (PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost []))}
              e -> e
         in leave : (Monad.guard away *> [banished Duration.UntilEndOfTurn chosen_])
      match es = case es of
        Effect.GrantPlayFromExile g : rest | ObjectRef.InSlot chosen_ <- GrantPlayFromExile.ref g -> Monad.mfilter ((== es) . make) (Just ((GrantPlayFromExile.verb g, (chosen_, Maybe.isJust (GrantPlayFromExile.alternativeCost g))), not (Foldable.null rest)))
        _ -> Nothing
      verbs = Grammar.choice [Grammar.exactly "cast " PermissionVerb.Cast, Grammar.exactly "play " PermissionVerb.Play]
      told = Grammar.both verbs (Grammar.both cardInGraveyard (Grammar.choice [Grammar.exactly " without paying its mana cost" True, Grammar.exactly "" False]))
   in Reference.forgetting . Grammar.partial (Just . make) match $
        Grammar.both (Grammar.choice [Grammar.before "you may " (Grammar.after told " this turn"), Grammar.before "until end of turn, you may " told]) instead

-- | "You may look at that card for as long as it remains exiled", "you may look at
-- and play those cards for as long as they remain exiled" (CR 406.3).
viewed :: Grammar [Effect]
viewed =
  let looks ref = Effect.GrantLookAtExiled GrantLookAtExiled.MkGrantLookAtExiled {GrantLookAtExiled.cards = ref, GrantLookAtExiled.player = Reference.you, GrantLookAtExiled.followsExiler = False}
      plays (ref, (duration, spending)) = [looks ref, Pile.permission duration PermissionVerb.Play ref spending]
      seen es = case es of
        [Effect.GrantLookAtExiled l] -> Monad.mfilter ((== es) . pure . looks) (Just (GrantLookAtExiled.cards l))
        _ -> Nothing
      played es = case es of
        [Effect.GrantLookAtExiled l, Effect.GrantPlayFromExile g] -> Monad.mfilter ((== es) . plays) (Just (GrantLookAtExiled.cards l, (GrantPlayFromExile.duration g, GrantPlayFromExile.spending g)))
        _ -> Nothing
      exiled = Grammar.admitting (\s _ -> fmap Scope.act (Scope.pile s) == Just Scope.Exiled || Maybe.isJust (Scope.exiled s))
      -- What was exiled from a hand is named as a move's card is.
      named number = Grammar.choice [Pile.ofNumber number Pile.allowed, Reference.inSlot (Reference.banished (number == Oracle.Filter.Plural) (case number of Oracle.Filter.Singular -> ["it", "that card"]; Oracle.Filter.Plural -> ["them", "those cards"]))]
      remaining number = case number of
        Oracle.Filter.Singular -> " for as long as it remains exiled"
        Oracle.Filter.Plural -> " for as long as they remain exiled"
      nothing = Grammar.exactly "" ManaSpending.AsProduced
      spent number = do
        what <- case number of
          Oracle.Filter.Singular -> ["it", "that spell"]
          Oracle.Filter.Plural -> ["them", "those spells"]
        [Grammar.exactly (", and mana of any type can be spent to cast " <> what) ManaSpending.AnyType, Grammar.exactly (", and you may spend mana as though it were mana of any color to cast " <> what) (ManaSpending.AnyColor ManaFilter.Any)]
      worded number =
        [ Grammar.partial (Just . pure . looks) seen (Grammar.before "you may look at " (Grammar.after (exiled (named number)) (remaining number))),
          Grammar.partial (Just . plays) played $
            Grammar.both
              (Grammar.before "you may look at and play " (exiled (named number)))
              (Grammar.both (Grammar.choice [Grammar.exactly (remaining number) Duration.Indefinite, Grammar.exactly " this turn" Duration.UntilEndOfTurn]) (Grammar.choice (nothing : spent number)))
        ]
   in Grammar.choice (foldMap worded [Oracle.Filter.Singular, Oracle.Filter.Plural])

-- | "Copy that card. You may cast the copy without paying its mana cost" (CR
-- 707.12): what was just exiled, or what the source's own abilities exiled.
copying :: Grammar Effect
copying =
  let make ((ref, again), free) = Effect.OfferCast (offerOf ref (priced free)) {OfferCast.copied = True, OfferCast.repetition = again}
      match e = case e of
        Effect.OfferCast o | OfferCast.copied o -> fmap (\ref -> ((ref, OfferCast.repetition o), CastOffer.withoutPayingManaCost (OfferCast.offer o))) (OfferCast.ref o)
        _ -> Nothing
      one = Grammar.embed (\r -> (r, CastRepetition.Once)) (\(r, again) -> Monad.guard (again == CastRepetition.Once) *> Just r) . Reference.inSlot . Reference.banished False
      pile = ObjectRef.EachCardInExiledPile EachCardInExiledPile.MkEachCardInExiledPile {EachCardInExiledPile.pile = ExiledPile.OwnAbilities, EachCardInExiledPile.filter = Nothing, EachCardInExiledPile.top = False, EachCardInExiledPile.departed = False}
      linked = Grammar.admitting (\s _ -> Maybe.isNothing (Scope.exiled s))
      cards =
        Grammar.choice
          [ one ["it"],
            Scope.rarely (one ["that card", "the exiled card"]),
            -- Each card such an ability has exiled is copied (CR 607.3).
            linked (Grammar.exactly "the exiled card" (pile, CastRepetition.AnyNumber)),
            linked (Grammar.exactly ("a card exiled with " <> Reference.self) (pile, CastRepetition.Once))
          ]
      joints = Grammar.choice (Grammar.word ". you may" : fmap (Scope.rarely . Grammar.word) [", then you may", ", and you may", ". if you do, you may"])
      cost = Grammar.choice [Grammar.exactly " without paying its mana cost" True, Grammar.exactly "" False]
   in Reference.forgetting . Grammar.embed make match . Grammar.before "copy " $
        Grammar.both (Grammar.partial (Just . fst) (Just . flip (,) ()) (Grammar.both cards joints)) (Grammar.before " cast the copy" cost)

-- | An offer to cast one of those cards as this resolves (CR 608.2g).
offerOf :: ObjectRef.ObjectRef -> CastOffer.CastOffer -> OfferCast.OfferCast
offerOf whence offer = OfferCast.MkOfferCast {OfferCast.ref = Just whence, OfferCast.outsideTheGame = False, OfferCast.caster = Reference.you, OfferCast.optionality = CastObligation.Optional, OfferCast.verb = PermissionVerb.Cast, OfferCast.offer = offer, OfferCast.repetition = CastRepetition.Once, OfferCast.copied = False, OfferCast.controlWhileResolving = False, OfferCast.slot = Nothing}

-- | Cast for its cost, or without paying its mana cost.
priced :: Bool -> CastOffer.CastOffer
priced free = CastOffer.MkCastOffer {CastOffer.transformed = False, CastOffer.withoutPayingManaCost = free, CastOffer.payingInstead = Nothing, CastOffer.payingManaValue = Nothing, CastOffer.spending = ManaSpending.AsProduced, CastOffer.restriction = Nothing, CastOffer.offeredBy = Nothing, CastOffer.faceDown = Nothing, CastOffer.payableFromSpent = False, CastOffer.reduction = 0, CastOffer.additionalMana = Nothing}

-- | What is paid to cast what is offered (CR 118.9).
data Fee
  = -- | Its own cost.
    Whole
  | -- | Nothing.
    Free
  | -- | A cost the offer states.
    Stated (Cost.Type.Cost Keyword.Keyword)
  | -- | As much of something as its mana value.
    Valued ManaValuePayment.ManaValuePayment
  deriving (Eq, Show)

-- | An offer to cast so.
paying :: Fee -> CastOffer.CastOffer
paying fee = case fee of
  Whole -> priced False
  Free -> priced True
  Stated cost -> (priced False) {CastOffer.payingInstead = Just (InsteadCost.Stated cost)}
  Valued kind -> (priced False) {CastOffer.payingManaValue = Just kind}

-- | " without paying its mana cost", " by discarding a card rather than paying
-- its mana cost".
fees :: Oracle.Filter.Number -> Grammar Fee
fees number =
  let many = number == Oracle.Filter.Plural
      rather = if many then " rather than paying their mana costs" else " rather than paying its mana cost"
      done = Grammar.embed (\cs -> Stated Cost.Type.MkCost {Cost.Type.mana = Just (ManaCost.MkManaCost []), Cost.Type.components = cs}) (\fee -> case fee of Stated c | Cost.Type.mana c == Just (ManaCost.MkManaCost []) -> Just (Cost.Type.components c); _ -> Nothing) (Grammar.before " by " (Grammar.after Casting.components rather))
      mana = Grammar.embed (\k -> Stated Cost.Type.MkCost {Cost.Type.mana = Just k, Cost.Type.components = []}) (\fee -> case fee of Stated c | Foldable.null (Cost.Type.components c) -> Cost.Type.mana c; _ -> Nothing) (Grammar.before " by paying " (Grammar.after Syntax.Cost.mana rather))
      valued kind much = [Grammar.exactly (" by paying " <> much <> " equal to its mana value" <> rather) (Valued kind), Scope.rarely (Grammar.exactly (" by paying " <> much <> " equal to the spell's mana value" <> rather) (Valued kind))]
   in Grammar.choice $
        [ Grammar.exactly "" Whole,
          Grammar.exactly (if many then " without paying their mana costs" else " without paying its mana cost") Free,
          done,
          mana
        ]
          <> valued ManaValuePayment.Life "life"
          <> valued ManaValuePayment.Energy "an amount of {E}"

-- | "Cast that card without paying its mana cost", "cast up to two spells from
-- among them without paying their mana costs" (CR 608.2g), after "you may".
casting :: Grammar Effect
casting =
  let make (verb, (((again, ref), f), fee)) = Effect.OfferCast (offerOf ref (paying fee) {CastOffer.restriction = f}) {OfferCast.verb = verb, OfferCast.repetition = again}
      match e = case e of
        Effect.OfferCast o -> do
          ref <- OfferCast.ref o
          let offer = OfferCast.offer o
              fee
                | CastOffer.withoutPayingManaCost offer = Free
                | Just (InsteadCost.Stated cost) <- CastOffer.payingInstead offer = Stated cost
                | Just kind <- CastOffer.payingManaValue offer = Valued kind
                | otherwise = Whole
          Monad.mfilter ((== e) . make) (Just (OfferCast.verb o, (((OfferCast.repetition o, ref), CastOffer.restriction offer), fee)))
        _ -> Nothing
      verbs = Grammar.choice [Grammar.exactly "cast " PermissionVerb.Cast, Grammar.exactly "play " PermissionVerb.Play]
      once = Grammar.partial (\ref -> Just (CastRepetition.Once, ref)) (\(again, ref) -> Monad.guard (again == CastRepetition.Once) *> Just ref)
      card = Grammar.choice [Pile.ofNumber Oracle.Filter.Singular Pile.held, Reference.inSlot Reference.culled, Reference.inSlot (Reference.banished False ["that card", "it"]), Scope.rarely (Reference.inSlot (Reference.banished False ["the exiled card"]))]
      limited =
        Grammar.choice
          [ Grammar.exactly "" Nothing,
            Grammar.partial (Just . Just) id (Grammar.before " if " (Grammar.choice (Grammar.before "it's " (Noun.workedOut (Syntax.Cost.articled Noun.Spell)) : described "its " <> fmap Scope.rarely (described "that spell's " <> described "the spell's "))))
          ]
      described whose = [Grammar.before whose (Noun.measuredBy " is "), Grammar.before whose (Noun.workedOut (Noun.surpassed " is "))]
      -- "That card without paying its mana cost if it's an instant spell".
      single = Grammar.partial (\((what, fee), f) -> Just ((what, f), fee)) (\((what, f), fee) -> Just ((what, fee), f)) (Grammar.both (Grammar.both (once card) (fees Oracle.Filter.Singular)) limited)
      several = Grammar.choice (fmap (\number -> Grammar.both (Grammar.choice [amongst number, Reference.laxly (Grammar.partial narrowed (const Nothing) (amongst number))]) (fees number)) [Oracle.Filter.Singular, Oracle.Filter.Plural])
      -- Card data may say of the cards what is said of the spell.
      narrowed ((again, r), f) = case (r, f) of
        (ObjectRef.EachCardFromAmong e, Just g) -> Just ((again, ObjectRef.EachCardFromAmong e {EachCardFromAmong.filter = g}), Nothing)
        _ -> Nothing
      -- What the source exiled, as "hideaway" does (CR 702.75a).
      hidden = Grammar.partial (\again -> Just ((again, hoard), Nothing)) (\((again, ref), f) -> Monad.guard (ref == hoard && Maybe.isNothing f) *> Just again)
      hoard = ObjectRef.EachCardInExiledPile (EachCardInExiledPile.MkEachCardInExiledPile ExiledPile.OwnAbilities Nothing False False)
      hideaway = Grammar.admitting (\s _ -> Maybe.isNothing (Scope.pile s) && Maybe.isNothing (Scope.exiled s) && Maybe.isNothing (Scope.culled s))
      piled =
        Grammar.choice
          [ Grammar.both (Grammar.choice [hidden (hideaway (Grammar.exactly "the exiled card" CastRepetition.AnyNumber)), Reference.laxly (Scope.rarely (hidden (hideaway (Grammar.exactly "the exiled card" CastRepetition.Once)))), hidden (Grammar.exactly ("a card exiled with " <> Reference.self) CastRepetition.Once)]) (fees Oracle.Filter.Singular),
            Grammar.both (hidden (Grammar.exactly ("any number of cards exiled with " <> Reference.self) CastRepetition.AnyNumber)) (fees Oracle.Filter.Plural)
          ]
   in Grammar.embed make match (Grammar.both verbs (Grammar.choice [single, several, piled]))

-- | "Any number of spells from among them", "an instant or sorcery spell from
-- among those cards", of those looked at, revealed, exiled or milled.
amongst :: Oracle.Filter.Number -> Grammar ((CastRepetition.CastRepetition, ObjectRef.ObjectRef), Maybe Noun.Conjunct)
amongst number =
  let none = Filter.And []
      among kind pile = do
        Monad.guard (Scope.left pile /= Just 1 && Scope.sought pile == (Monad.guard (kind /= none) *> Just kind))
        Just (ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong (Scope.cards pile) kind))
      make pile ((again, f), kind) = fmap (\ref -> ((again, ref), Monad.guard (f /= none) *> Just f)) (among kind pile)
      match pile ((again, ref), f) = case ref of
        ObjectRef.EachCardFromAmong e | among (EachCardFromAmong.filter e) pile == Just ref -> Just ((again, Maybe.fromMaybe none f), EachCardFromAmong.filter e)
        _ -> Nothing
      -- An offer has no source to measure a spell against.
      spells = Noun.workedOut (Noun.filtered (Noun.phrase Noun.Spell Oracle.Filter.Plural))
      capped = Grammar.partial (\n -> Just (CastRepetition.UpTo UpToCasts.MkUpToCasts {UpToCasts.casts = Quantity.Literal n, UpToCasts.total = Nothing})) (\again -> case again of CastRepetition.UpTo c | Quantity.Literal n <- UpToCasts.casts c, Maybe.isNothing (UpToCasts.total c) -> Just n; _ -> Nothing)
      many = case number of
        Oracle.Filter.Singular -> [Grammar.both (Grammar.exactly "" CastRepetition.Once) (Noun.workedOut (Syntax.Cost.articled Noun.Spell))]
        Oracle.Filter.Plural ->
          [ Grammar.both (Grammar.exactly "any number of " CastRepetition.AnyNumber) spells,
            Grammar.both (capped (Grammar.before "up to " (Grammar.after Number.several " "))) spells,
            Scope.rarely (Grammar.both (Grammar.exactly "" CastRepetition.AnyNumber) spells)
          ]
      done act = Grammar.admitting (\s _ -> fmap Scope.act (Scope.pile s) == Just act)
      cards = Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural)
      whence =
        Grammar.choice $
          [ Grammar.exactly " from among them" none,
            Scope.rarely (Grammar.exactly " from among those cards" none),
            Grammar.before " from among those " described,
            Scope.rarely (done Scope.Exiled (Grammar.before " from among the " (Grammar.after described " exiled this way")))
          ]
            <> fmap (\(act, literal) -> Scope.rarely (done act (Grammar.exactly literal none))) [(Scope.Exiled, " from among the exiled cards"), (Scope.Exiled, " from among cards exiled this way"), (Scope.Revealed, " from among the revealed cards"), (Scope.Revealed, " from among cards revealed this way")]
      described = Grammar.admitting (const (/= none)) cards
      plain = Grammar.both (Grammar.choice many) whence
      -- "From among them with mana value less than or equal to that damage".
      after_ =
        Grammar.partial
          (\(((again, f), kind), g) -> Just ((again, Noun.conjunction (filter (/= none) (Noun.conjuncts f) <> [g])), kind))
          (\((again, f), kind) -> List.unsnoc (Noun.conjuncts f) >>= \(fs, g) -> Just (((again, Noun.conjunction fs), kind), g))
          (Grammar.both plain (Grammar.before " with " (Noun.workedOut (Grammar.choice [Noun.outnumbered, Noun.measured]))))
   in Reference.forgetting (Pile.from make match (\_ pile -> pile {Scope.parted = True, Scope.left = Nothing, Scope.sought = Nothing}) (Grammar.choice [plain, after_]))

-- | "You may cast that card without paying its mana cost."
freely :: Grammar (Clause.Clause Card.Card Ability)
freely = Grammar.embed (Sentence.clause Optionality.Mandatory Nothing . pure) (\c -> case Sentence.effects c of [e] -> Just e; _ -> Nothing) (Grammar.before "you may " casting)

-- | "You may play the exiled card without paying its mana cost if ..."
provided :: Grammar (Clause.Clause Card.Card Ability)
provided = Grammar.partial (\(c, x) -> Just c {Clause.condition = Just x}) (\c -> fmap ((,) c {Clause.condition = Nothing}) (Clause.condition c)) (Grammar.both freely (Grammar.before " if " (Reference.sourceAlone Condition.resolving)))

-- | "If you don't, ...", of the offer at the place given.
declined :: Natural.Natural -> Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability)
declined place sentences =
  Conditional.refusing place . Grammar.before ". if you don't" . Grammar.choice $
    [ Grammar.before ", " sentences,
      Scope.rarely (Grammar.before " cast it, " sentences),
      Scope.rarely (Grammar.before " cast that card, " sentences),
      Scope.rarely (Grammar.before " cast that card this way, " sentences)
    ]
