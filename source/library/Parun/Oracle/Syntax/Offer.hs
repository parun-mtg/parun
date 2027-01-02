{-# LANGUAGE Safe #-}

-- Offers to cast a card as an ability resolves (CR 608.2g).
module Parun.Oracle.Syntax.Offer where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Casting as Casting
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Condition as Condition
import qualified Parun.Oracle.Syntax.Conditional as Conditional
import qualified Parun.Oracle.Syntax.Cost as Syntax.Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.CounterWord as CounterWord
import qualified Parun.Oracle.Syntax.Exiled as Exiled
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Hand as Hand
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.PhraseBook as PhraseBook
import qualified Parun.Oracle.Syntax.Picking as Picking
import qualified Parun.Oracle.Syntax.Pile as Pile
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Sentence as Sentence
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.BoundMeasure as BoundMeasure
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastObligation as CastObligation
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.CastRepetition as CastRepetition
import qualified Parun.Types.ChoosePermanents as ChoosePermanents
import qualified Parun.Types.ChooseQuality as ChooseQuality
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.EachCardInExiledPile as EachCardInExiledPile
import qualified Parun.Types.EachCardInGraveyard as EachCardInGraveyard
import qualified Parun.Types.EachCardInHiddenZone as EachCardInHiddenZone
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.ForEachNumber as ForEachNumber
import qualified Parun.Types.GrantLookAtExiled as GrantLookAtExiled
import qualified Parun.Types.GrantPlayFromExile as GrantPlayFromExile
import qualified Parun.Types.GrantZone as GrantZone
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.IfTaken as IfTaken
import qualified Parun.Types.InsteadCost as InsteadCost
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaValuePayment as ManaValuePayment
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OfferCast as OfferCast
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.Parity as Parity
import qualified Parun.Types.ParityOperand as ParityOperand
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.QualityChooser as QualityChooser
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Replace as Replace
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TotalCap as TotalCap
import qualified Parun.Types.Trait as Trait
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
      make ((((verb, (again, (ref, f))), fee), spending), away) =
        let offer = (offerOf ref (paying fee) {CastOffer.restriction = Monad.guard (f /= none) *> Just f, CastOffer.spending = spending}) {OfferCast.verb = verb, OfferCast.repetition = again}
         in case away of
              Just (zone, kind) -> [Effect.OfferCast offer {OfferCast.slot = Just slot}, banished zone Duration.Indefinite (Noun.conjunction (Filter.IsBound slot : filter (/= none) (Noun.conjuncts kind)))]
              Nothing -> [Effect.OfferCast offer]
      match es = case es of
        Effect.OfferCast o : rest -> do
          ref <- OfferCast.ref o
          let offer = OfferCast.offer o
              kindOf e = case e of
                Effect.Replace r | ReplacementEffect.ZoneChangeR z <- Replace.effect r -> [(ZoneChangeR.destination z, Noun.conjunction (filter (/= Filter.IsBound slot) (Noun.conjuncts (ZoneChangePattern.whatObject (ZoneChangeR.matching z)))))]
                _ -> []
              read_ = ((((OfferCast.verb o, (OfferCast.repetition o, (ref, Maybe.fromMaybe none (CastOffer.restriction offer)))), charged offer), CastOffer.spending offer), Maybe.listToMaybe (Foldable.concatMap kindOf rest))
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
      spell = swapped (Grammar.both ranked origin)
      -- "From your hand with mana value less than or equal to that damage".
      after_ =
        Grammar.partial
          (\((ref, f), g) -> Just (ref, Noun.conjunction (Noun.conjuncts f <> [g])))
          (\(ref, f) -> List.unsnoc (Noun.conjuncts f) >>= \(fs, g) -> Just ((ref, Noun.conjunction fs), g))
          (Grammar.both spell (Grammar.before " with " (Noun.workedOut (Grammar.choice [Noun.outnumbered, Noun.measured]))))
      -- "Up to two spells with total mana value 6 or less".
      capped =
        Grammar.partial
          (\((n, (f, most)), ref) -> Just (PermissionVerb.Cast, (CastRepetition.UpTo UpToCasts.MkUpToCasts {UpToCasts.casts = Quantity.Literal n, UpToCasts.total = fmap (TotalCap.MkTotalCap (Quantity.Measure Measure.ManaValue) . Quantity.Literal) most}, (ref, f))))
          ( \(v, (again, (ref, f))) -> case again of
              CastRepetition.UpTo c
                | v == PermissionVerb.Cast,
                  Quantity.Literal n <- UpToCasts.casts c -> case UpToCasts.total c of
                    Nothing -> Just ((n, (f, Nothing)), ref)
                    Just (TotalCap.MkTotalCap (Quantity.Measure Measure.ManaValue) (Quantity.Literal most)) -> Just ((n, (f, Just most)), ref)
                    _ -> Nothing
              _ -> Nothing
          )
          (Grammar.both (Grammar.before "up to " (Grammar.both (Grammar.after Number.several " ") (Grammar.both (Noun.workedOut (Noun.filtered (Noun.phrase Noun.Spell Oracle.Filter.Plural))) (Grammar.choice [Grammar.exactly "" Nothing, Grammar.partial (Just . Just) id (Grammar.before " with total mana value " (Grammar.after Grammar.digits " or less"))])))) origin)
      repeated = Grammar.partial (\what -> Just (PermissionVerb.Cast, (CastRepetition.AnyNumber, what))) (\(v, (again, what)) -> Monad.guard (v == PermissionVerb.Cast && again == CastRepetition.AnyNumber) *> Just what)
      several =
        repeated
          (Grammar.before "any number of " (swapped (Grammar.both (Noun.workedOut (Noun.filtered (Noun.phrase Noun.Spell Oracle.Filter.Plural))) origin)))
      -- "Any number of spells from among cards exiled with ~ with total mana value X
      -- or less".
      within =
        Grammar.partial
          (\((f, ref), most) -> Just (PermissionVerb.Cast, (CastRepetition.WithinTotal (TotalCap.MkTotalCap (Quantity.Measure Measure.ManaValue) most), (ref, f))))
          (\(v, (again, (ref, f))) -> case again of CastRepetition.WithinTotal (TotalCap.MkTotalCap (Quantity.Measure Measure.ManaValue) most) | v == PermissionVerb.Cast -> Just ((f, ref), most); _ -> Nothing)
          (Grammar.both (Grammar.before "any number of " (Grammar.both (Noun.workedOut (Noun.filtered (Noun.phrase Noun.Spell Oracle.Filter.Plural))) origin)) (Grammar.before " with total mana value " (Grammar.after (Grammar.choice [Number.x, Grammar.embed Quantity.Literal (\q -> case q of Quantity.Literal n -> Just n; _ -> Nothing) Grammar.digits]) " or less")))
      deed =
        Grammar.choice
          [ Grammar.both
              (Grammar.choice [once PermissionVerb.Cast (Grammar.before "cast " (Grammar.choice [spell, after_, alone, itself])), once PermissionVerb.Play (Grammar.before "play " alone)])
              (fees Oracle.Filter.Singular),
            -- One target for each opponent, each of which may be cast.
            Grammar.both
              (Grammar.admitting (\s _ -> Maybe.isJust (Scope.apiece s)) (repeated (Grammar.before "cast " targeted)))
              (Grammar.exactly " without paying its mana cost" Free),
            Grammar.both (Grammar.before "cast " (Grammar.choice [several, capped, within])) (fees Oracle.Filter.Plural)
          ]
   in Reference.forgetting (Grammar.partial (Just . make) match (Grammar.before "you may " (Grammar.both (Grammar.both deed Pile.spendable) afterwards)))

-- | "A permanent spell", "a spell with equal or lesser mana value": than the
-- spell cast or countered before, whatever else has been named since.
ranked :: Grammar Noun.Conjunct
ranked =
  let plain = Noun.workedOut (Syntax.Cost.articled Noun.Spell)
      than s = take 1 (filter (\slot -> slot == Trigger.castSpell || Foldable.elem slot (Scope.spells s)) (Scope.befallen s <> Scope.antecedent s))
      lesser slot = fmap (\(words_, comparison) -> Grammar.exactly (words_ <> " mana value") [measure comparison slot]) [("lesser", Comparison.LessThan), ("equal or lesser", Comparison.AtMost)]
      measure comparison slot = Filter.Measures (Measures.MkMeasures Measure.ManaValue comparison (Operand.OfBound (BoundMeasure.MkBoundMeasure slot Measure.ManaValue)))
      kin slot = Filter.Shares (Trait.CardType Nothing) (Anchor.Bound Nothing slot)
      sharing slot = Grammar.partial (\fs -> Just (fs <> [kin slot])) (\fs -> Monad.guard (Foldable.elem (kin slot) fs) *> Just (List.delete (kin slot) fs)) (Grammar.after (Grammar.choice (lesser slot)) " that shares a card type with it")
      against slot f = case f of
        Filter.Measures (Measures.MkMeasures _ _ (Operand.OfBound (BoundMeasure.MkBoundMeasure other _))) -> other == slot
        _ -> f == kin slot
      than_ slot =
        Grammar.partial
          (\(f, gs) -> Just (Noun.conjunction (filter (/= Filter.And []) (Noun.conjuncts f) <> gs)))
          (\f -> let (gs, fs) = List.partition (against slot) (Noun.conjuncts f) in Monad.guard (not (Foldable.null gs)) *> Just (Noun.conjunction fs, gs))
          (Grammar.both plain (Grammar.before " with " (Grammar.choice (sharing slot : lesser slot))))
      worded s = Grammar.choice (plain : fmap than_ (than s))
   in Grammar.MkGrammar {Grammar.opens = Grammar.opens plain, Grammar.parse = \s t -> Grammar.parse (worded s) s t, Grammar.render = \s f -> Grammar.render (worded s) s f}

-- | Where a spell offered is cast from: a hand, a graveyard, or among the cards
-- of a hand just seen or that the source's own abilities exiled (CR 607.2a).
origin :: Grammar ObjectRef.ObjectRef
origin =
  let hand scope = ObjectRef.EachCardInHiddenZone EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = HiddenZone.Hand, EachCardInHiddenZone.scope = scope, EachCardInHiddenZone.filter = Nothing}
      graveyard scope = ObjectRef.EachCardInGraveyard EachCardInGraveyard.MkEachCardInGraveyard {EachCardInGraveyard.graveyards = scope, EachCardInGraveyard.filter = Filter.And []}
      related = ZoneScope.Scoped . PlayerScope.Related
      linked = Grammar.partial (\((), whose) -> Just (piled whose)) (\r -> Foldable.find ((== r) . piled) [[], [Exiled.owned]] >>= \whose -> Just ((), whose)) (Grammar.both (Grammar.word " from among cards") (Grammar.partial (Just . fst) (\whose -> Just (whose, ())) (Grammar.both Exiled.whose (Grammar.choice [Grammar.word (" exiled with " <> Reference.self), Exiled.itself]))))
      piled whose = ObjectRef.EachCardInExiledPile EachCardInExiledPile.MkEachCardInExiledPile {EachCardInExiledPile.pile = ExiledPile.OwnAbilities, EachCardInExiledPile.filter = Monad.guard (not (Foldable.null whose)) *> Just (Noun.conjunction whose), EachCardInExiledPile.top = False, EachCardInExiledPile.departed = False}
      seen h = case Scope.holder h of
        PlayerRef.InSlot slot | Scope.entire h -> [Grammar.exactly " from among those cards" (hand (ZoneScope.InSlot slot)), Scope.rarely (Grammar.exactly " from their hand" (hand (ZoneScope.InSlot slot)))]
        _ -> []
      theirs slot = Grammar.exactly " from that player's graveyard" (graveyard (ZoneScope.InSlot slot))
      worded s =
        Grammar.choice $
          [ Grammar.exactly " from your hand" (hand (related PlayerRelation.You)),
            Grammar.exactly " from your hand or graveyard" (ObjectRef.AllOf (hand (related PlayerRelation.You) NonEmpty.:| [graveyard (related PlayerRelation.You)])),
            Grammar.exactly " from your graveyard and/or hand" (ObjectRef.AllOf (graveyard (related PlayerRelation.You) NonEmpty.:| [hand (related PlayerRelation.You)])),
            Grammar.exactly " from your graveyard" (graveyard (related PlayerRelation.You)),
            Grammar.exactly " from a graveyard" (graveyard (related PlayerRelation.AnyPlayer)),
            linked,
            Grammar.exactly " from among face-up cards your opponents own from exile" (ObjectRef.EachCard (Filter.And [Filter.IsInZone Zone.Exile, Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.Opponent), Filter.Not Filter.IsExiledFaceDown]))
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
   in Grammar.choice (Grammar.exactly "" False : worded "that spell" <> fmap Scope.rarely (worded "a spell cast this way" <> worded "a spell cast from your graveyard this way"))

-- | "If that spell would be put into a graveyard, put it on the bottom of its
-- owner's library instead".
bottomed :: Grammar ()
bottomed = Grammar.word ". if that spell would be put into a graveyard, put it on the bottom of its owner's library instead"

-- | 'instead', of whichever of the spells it says, or not, and where it goes.
afterwards :: Grammar (Maybe (Zone.Zone, Noun.Conjunct))
afterwards =
  let every = Filter.And []
      kindly = Grammar.before ". if " (Grammar.after (Syntax.Cost.articled Noun.Spell) " cast this way would be put into your graveyard, exile it instead")
   in Grammar.choice
        [ Grammar.partial (\away -> Just (Monad.guard away *> Just (Zone.Exile, every))) (\kind -> case kind of Nothing -> Just False; Just f -> Monad.guard (f == (Zone.Exile, every)) *> Just True) instead,
          Scope.rarely (Grammar.exactly ". if those spells would be put into your graveyard, exile them instead" (Just (Zone.Exile, every))),
          Grammar.partial (\() -> Just (Just (Zone.Library, every))) (\kind -> Monad.guard (kind == Just (Zone.Library, every)) *> Just ()) bottomed,
          Grammar.partial (Just . Just . (,) Zone.Exile) (\kind -> case kind of Just (Zone.Exile, f) | f /= every -> Just f; _ -> Nothing) (Grammar.admitting (const (/= every)) kindly)
        ]

-- | What was cast is put there, a library's bottom, rather than into a graveyard.
banished :: Zone.Zone -> Duration.Duration -> Noun.Conjunct -> Effect
banished zone duration what =
  Effect.Replace
    Replace.MkReplace
      { Replace.duration = duration,
        Replace.uses = Uses.Unlimited,
        Replace.origin = ReplacementOrigin.Other,
        Replace.condition = Nothing,
        Replace.effect =
          ReplacementEffect.ZoneChangeR
            ZoneChangeR.MkZoneChangeR
              { ZoneChangeR.matching = ZoneChangePattern.MkZoneChangePattern {ZoneChangePattern.whenDestination = Just Zone.Graveyard, ZoneChangePattern.whoseObject = ControllerRelation.Related PlayerRelation.AnyPlayer, ZoneChangePattern.whatObject = what, ZoneChangePattern.whenDiscarded = Nothing, ZoneChangePattern.causedBy = Nothing, ZoneChangePattern.duringResolution = False},
                ZoneChangeR.destination = zone,
                ZoneChangeR.revealing = False,
                ZoneChangeR.shuffling = False,
                ZoneChangeR.position = LibraryPosition.defaultValue,
                ZoneChangeR.optional = False,
                ZoneChangeR.counters = Nothing,
                ZoneChangeR.riders = Seq.empty
              }
      }

-- | "You may cast target artifact card from your graveyard this turn", or "it",
-- the source (CR 611.2a), and what becomes of the spell.
lent :: Grammar [Effect]
lent =
  let make ((verb, (chosen_, free)), away) =
        let leave = case Pile.permission Duration.UntilEndOfTurn verb (ObjectRef.InSlot chosen_) ManaSpending.AsProduced of
              Effect.GrantPlayFromExile g -> Effect.GrantPlayFromExile g {GrantPlayFromExile.zone = GrantZone.Graveyard, GrantPlayFromExile.alternativeCost = Monad.guard free *> Just (PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost []))}
              e -> e
         in leave : (Monad.guard away *> [banished Zone.Exile Duration.UntilEndOfTurn (Filter.IsBound chosen_)])
      match es = case es of
        Effect.GrantPlayFromExile g : rest | ObjectRef.InSlot chosen_ <- GrantPlayFromExile.ref g -> Monad.mfilter ((== es) . make) (Just ((GrantPlayFromExile.verb g, (chosen_, Maybe.isJust (GrantPlayFromExile.alternativeCost g))), not (Foldable.null rest)))
        _ -> Nothing
      verbs = Grammar.choice [Grammar.exactly "cast " PermissionVerb.Cast, Grammar.exactly "play " PermissionVerb.Play]
      itself = Grammar.after (Grammar.admitting (const (== Target.selfSlot)) (Reference.pronoun "it")) " from your graveyard"
      told = Grammar.both verbs (Grammar.both (Grammar.choice [cardInGraveyard, itself]) (Grammar.choice [Grammar.exactly " without paying its mana cost" True, Grammar.exactly "" False]))
   in Reference.forgetting . Grammar.partial (Just . make) match $
        Grammar.both (Grammar.choice [Grammar.before "you may " (Grammar.after told " this turn"), Grammar.before "until end of turn, you may " told]) instead

-- | "You may cast it this turn, and mana of any type can be spent to cast that
-- spell. If that spell would be put into a graveyard, exile it instead", of a card
-- exiled, which the replacement waits to be cast (CR 614.1a).
released :: Grammar [Effect]
released =
  let spell slot = Filter.And [Filter.IsBound slot, Filter.IsInZone Zone.Stack]
      make (e, zone) = case e of
        Effect.GrantPlayFromExile g | ObjectRef.InSlot slot <- GrantPlayFromExile.ref g, GrantPlayFromExile.zone g == GrantZone.Exile -> Just [e, banished zone (GrantPlayFromExile.duration g) (spell slot)]
        _ -> Nothing
      match es = case es of
        [e, Effect.Replace r] | ReplacementEffect.ZoneChangeR z <- Replace.effect r -> Monad.mfilter ((== Just es) . make) (Just (e, ZoneChangeR.destination z))
        _ -> Nothing
      away = Grammar.choice [Grammar.partial (\gone -> Monad.guard gone *> Just Zone.Exile) (\zone -> Monad.guard (zone == Zone.Exile) *> Just True) instead, Grammar.partial (\() -> Just Zone.Library) (\zone -> Monad.guard (zone == Zone.Library) *> Just ()) bottomed]
   in Reference.forgetting (Grammar.partial make match (Grammar.both Pile.permitted away))

-- | "Exile it instead of putting it into a graveyard as it resolves", of a spell
-- (CR 608.2n, CR 614.1a), or "you may".
diverted :: Grammar Effect
diverted =
  let make (optional, slot) = case banished Zone.Exile Duration.Indefinite (Filter.IsBound slot) of
        Effect.Replace r | ReplacementEffect.ZoneChangeR z <- Replace.effect r -> Effect.Replace r {Replace.effect = ReplacementEffect.ZoneChangeR z {ZoneChangeR.optional = optional, ZoneChangeR.matching = (ZoneChangeR.matching z) {ZoneChangePattern.duringResolution = True}}}
        e -> e
      match e = case e of
        Effect.Replace r | ReplacementEffect.ZoneChangeR z <- Replace.effect r, Filter.IsBound slot <- ZoneChangePattern.whatObject (ZoneChangeR.matching z) -> Just (ZoneChangeR.optional z, slot)
        _ -> Nothing
      spell = Grammar.choice [Grammar.admitting (\s _ -> Foldable.elem (Text.pack "spell") (Scope.called s)) (Reference.pronoun "it"), Reference.thatSpell]
      place = Grammar.choice (Grammar.word "a graveyard" : fmap (Scope.rarely . Grammar.word) ["its owner's graveyard"])
      told = Grammar.partial (Just . fst) (\slot -> Just (slot, ())) (Grammar.both (Grammar.before "exile " (Grammar.after spell " instead of putting it into ")) (Grammar.after place " as it resolves"))
   in Grammar.embed make match (Grammar.both (Grammar.choice [Grammar.exactly "" False, Grammar.exactly "you may " True]) told)

-- | "Choose a card exiled with ~", after which "that card" is it (CR 607.2a).
singled :: Grammar Effect
singled =
  let slot = SlotName.MkSlotName (Text.pack "chosen")
      make f = Effect.ChoosePermanents ChoosePermanents.MkChoosePermanents {ChoosePermanents.permanents = (Picking.pick HowMany.one f) {ChosenPermanents.zone = Zone.Exile}, ChoosePermanents.slot = slot, ChoosePermanents.pileChooser = Nothing, ChoosePermanents.rest = Nothing, ChoosePermanents.linked = False, ChoosePermanents.act = Nothing, ChoosePermanents.secret = False}
      match e = case e of
        Effect.ChoosePermanents p -> Just (ChosenPermanents.filter (ChoosePermanents.permanents p))
        _ -> Nothing
      -- A choice nothing after it speaks of is no choice.
      named _ s = (Pile.holding Oracle.Filter.Singular slot s) {Scope.exiled = Just (slot, False), Scope.filled = Set.insert slot (Scope.filled s), Scope.unread = Set.insert slot (Scope.unread s)}
   in Reference.noting named (Grammar.embed make match (Grammar.before "choose " (Grammar.choice (fmap (\article -> Grammar.before article (Exiled.described Oracle.Filter.Singular)) ["a ", "an "]))))

-- | "Choose a creature card exiled with ~", which another ability calls "the last
-- chosen card" (CR 607.2d).
remembered :: Grammar Effect
remembered =
  let make f = Effect.ChooseQuality ChooseQuality.MkChooseQuality {ChooseQuality.quality = ChosenQuality.ExiledCard ExiledPile.OwnAbilities f, ChooseQuality.linked = True, ChooseQuality.secret = False, ChooseQuality.chooser = QualityChooser.Player Reference.you, ChooseQuality.among = Nothing}
      match e = case e of
        Effect.ChooseQuality q | ChosenQuality.ExiledCard _ f <- ChooseQuality.quality q -> Just f
        _ -> Nothing
   in Grammar.embed make match (Grammar.before "choose " (Grammar.choice (fmap (\article -> Grammar.before article (Exiled.kinds Oracle.Filter.Singular)) ["a ", "an "])))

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
      spentAfter number = Grammar.choice (nothing : spent number <> fmap (uncurry Grammar.exactly) Pile.separately)
      worded number =
        [ Grammar.partial (Just . pure . looks) seen (Grammar.before "you may look at " (Grammar.after (exiled (named number)) (remaining number))),
          Grammar.partial (Just . plays) played $
            Grammar.both
              (Grammar.before "you may look at and play " (exiled (named number)))
              (Grammar.both (Grammar.choice [Grammar.exactly (remaining number) Duration.Indefinite, Grammar.exactly " this turn" Duration.UntilEndOfTurn]) (spentAfter number))
        ]
   in Grammar.choice (foldMap worded [Oracle.Filter.Singular, Oracle.Filter.Plural])

-- | "Copy that card. You may cast the copy without paying its mana cost" (CR
-- 707.12): what was just exiled, or what the source's own abilities exiled.
copying :: Grammar Effect
copying =
  let make ((ref, again), fee) = Effect.OfferCast (offerOf ref (paying fee)) {OfferCast.copied = True, OfferCast.repetition = again}
      match e = case e of
        Effect.OfferCast o | OfferCast.copied o -> fmap (\ref -> ((ref, OfferCast.repetition o), charged (OfferCast.offer o))) (OfferCast.ref o)
        _ -> Nothing
      one = Grammar.embed (\r -> (r, CastRepetition.Once)) (\(r, again) -> Monad.guard (again == CastRepetition.Once) *> Just r) . Reference.inSlot . Reference.banished False
      pile = ObjectRef.EachCardInExiledPile EachCardInExiledPile.MkEachCardInExiledPile {EachCardInExiledPile.pile = ExiledPile.OwnAbilities, EachCardInExiledPile.filter = Nothing, EachCardInExiledPile.top = False, EachCardInExiledPile.departed = False}
      linked = Grammar.admitting (\s _ -> Maybe.isNothing (Scope.exiled s))
      cards =
        Grammar.choice
          [ one ["it"],
            Scope.rarely (one ["that card", "the exiled card"]),
            -- Each card such an ability has exiled is copied (CR 607.3).
            linked (Grammar.admitting (\s _ -> Maybe.isNothing (Scope.outcast s) && Maybe.isNothing (Scope.adrift s)) (Grammar.exactly "the exiled card" (pile, CastRepetition.AnyNumber))),
            granted,
            linked (Grammar.exactly ("a card exiled with " <> Reference.self) (pile, CastRepetition.Once))
          ]
      -- The one card the words around this quotation exiled.
      granted =
        let named s = Grammar.choice (foldMap (\slot -> [Grammar.exactly "the exiled card" (ObjectRef.AtGrant (ObjectRef.InSlot slot), CastRepetition.Once)]) (Scope.outcast s))
         in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["the exiled card"], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s r -> Grammar.render (named s) s r}
      joints = Grammar.choice (Grammar.word ". you may" : fmap (Scope.rarely . Grammar.word) [", then you may", ", and you may", ". if you do, you may"])
      -- "Copy each card exiled with ~. You may cast any number of the copies".
      several =
        Grammar.both (Grammar.both (Grammar.after (Grammar.choice [Grammar.exactly ("each card exiled with " <> Reference.self) pile, laden, Reference.inSlot (Reference.banished True ["them", "those cards", "those exiled cards"]), Reference.inSlot spent]) ". you may cast ") numbered) (fees Oracle.Filter.Plural)
      -- Those a cost exiled.
      spent =
        let worded s = Grammar.choice (foldMap (\(words_, slot) -> Monad.guard (words_ == Text.pack "the exiled cards") *> [Grammar.exactly "those exiled cards" slot]) (Scope.yielded s))
         in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["those exiled cards"], Grammar.parse = \s t -> Grammar.parse (worded s) s t, Grammar.render = \s slot -> Grammar.render (worded s) s slot}
      -- "Each exiled card you own with a kick counter on it".
      laden =
        Grammar.partial
          (\f -> Just (ObjectRef.EachCard (Filter.And [Exiled.owned, Filter.IsInZone Zone.Exile, f])))
          (\r -> case r of ObjectRef.EachCard (Filter.And [a, b, f]) | a == Exiled.owned, b == Filter.IsInZone Zone.Exile -> Just f; _ -> Nothing)
          (Grammar.before "each exiled card you own with " (CounterWord.borne Oracle.Filter.Singular))
      numbered =
        Grammar.choice
          [ Grammar.exactly "any number of the copies" CastRepetition.AnyNumber,
            Scope.rarely (Grammar.exactly "the copies" CastRepetition.AnyNumber),
            Grammar.partial (\n -> Just (CastRepetition.UpTo UpToCasts.MkUpToCasts {UpToCasts.casts = Quantity.Literal n, UpToCasts.total = Nothing})) (\again -> case again of CastRepetition.UpTo c | Quantity.Literal n <- UpToCasts.casts c, Maybe.isNothing (UpToCasts.total c) -> Just n; _ -> Nothing) (Grammar.before "up to " (Grammar.after Number.several " of the copies"))
          ]
      -- "For each card exiled this way, copy it, and you may cast the copy".
      apiece =
        let cards_ = Reference.inSlot . flip Reference.banished ["for each card exiled this way, copy it, and you may cast the copy"]
         in Grammar.both (Grammar.partial (\ref -> Just (ref, CastRepetition.AnyNumber)) (\(ref, again) -> Monad.guard (again == CastRepetition.AnyNumber) *> Just ref) (Grammar.choice (fmap cards_ [False, True]))) (fees Oracle.Filter.Singular)
      -- One card copied so many times is as many offers.
      over :: Grammar Effect
      over =
        Grammar.embed
          (\((ref, n), fee) -> Effect.ForEachNumber ForEachNumber.MkForEachNumber {ForEachNumber.upTo = n, ForEachNumber.slot = SlotName.MkSlotName (Text.pack "copy"), ForEachNumber.body = Seq.singleton (make ((ref, CastRepetition.Once), fee)), ForEachNumber.payGate = Nothing, ForEachNumber.individually = True})
          (\e -> case e of Effect.ForEachNumber x | [offer] <- Foldable.toList (ForEachNumber.body x) -> match offer >>= \((ref, _), fee) -> Just ((ref, ForEachNumber.upTo x), fee); _ -> Nothing)
          (Grammar.both (Grammar.both (Reference.inSlot (Reference.banished False ["that card", "it"])) (Grammar.before " " (Grammar.after (Grammar.choice [Grammar.exactly "twice" (Quantity.Literal 2), Grammar.after (Number.literal Number.several) " times", Grammar.before "X times, where X is " Count.amount]) ". you may cast the copies"))) (fees Oracle.Filter.Plural))
   in Reference.forgetting . Grammar.choice $
        [ Grammar.before "copy " . Grammar.choice $
            [ Grammar.embed make match (Grammar.both (Grammar.partial (Just . fst) (Just . flip (,) ()) (Grammar.both cards joints)) (Grammar.before " cast the copy" (fees Oracle.Filter.Singular))),
              Grammar.embed make match several,
              over
            ],
          Grammar.embed make match apiece
        ]

-- | "Choose an instant or sorcery card exiled this way and copy it three times.
-- You may cast the copies without paying their mana costs": an offer for each copy
-- of the one chosen (CR 707.12).
elected :: Grammar Effect
elected =
  let slot = SlotName.MkSlotName (Text.pack "chosen")
      offer fee = Effect.OfferCast (offerOf (ObjectRef.InSlot slot) (paying fee)) {OfferCast.copied = True}
      make from (f, (n, fee)) =
        Effect.ForEach
          ForEach.MkForEach
            { ForEach.ref = Hand.among from (HowMany.one, f),
              ForEach.members = LoopMembers.Every,
              ForEach.slot = slot,
              ForEach.body = Seq.fromList (List.genericReplicate n (offer fee)),
              ForEach.individually = True,
              ForEach.payGate = Nothing,
              ForEach.outcomes = Map.empty,
              ForEach.order = LoopOrder.Apnap
            }
      match from e = case e of
        Effect.ForEach x | Effect.OfferCast o : _ <- Foldable.toList (ForEach.body x) -> fmap (\(_, f) -> (f, (toInteger (Seq.length (ForEach.body x)), charged (OfferCast.offer o)))) (Hand.found from (ForEach.ref x))
        _ -> Nothing
      copies =
        Grammar.choice
          [ one (Grammar.before ". you may cast the copy" (fees Oracle.Filter.Singular)),
            Grammar.both (Grammar.before " " (Grammar.choice [Grammar.exactly "twice" 2, Grammar.after Number.several " times"])) (Grammar.before ". you may cast the copies" (fees Oracle.Filter.Plural))
          ]
      one = Grammar.partial (Just . (,) 1) (\(n, fee) -> Monad.guard (n == (1 :: Integer)) *> Just fee)
      -- Exiled off a library, or from elsewhere.
      from_ s = foldMap (\p -> Monad.guard (Scope.act p == Scope.Exiled) *> [Scope.cards p]) (Scope.pile s) <> foldMap (pure . fst) (Scope.exiled s)
      worded from = Grammar.embed (make from) (match from) (Grammar.before "choose " (Grammar.both (Grammar.choice [Grammar.after (Syntax.Cost.articled Noun.Card) " exiled this way", Scope.rarely (Grammar.after (Syntax.Cost.articled Noun.Card) " from among them")]) (Grammar.before " and copy it" copies)))
      heard from = Reference.noting (const (Reference.reading from)) (worded from)
      ways s = Grammar.choice (fmap heard (ListUtils.nubOrd (from_ s)))
   in Reference.forgetting Grammar.MkGrammar {Grammar.opens = Grammar.starting ["choose "], Grammar.parse = \s t -> Grammar.parse (ways s) s t, Grammar.render = \s e -> Grammar.render (ways s) s e}

-- | An offer to cast one of those cards as this resolves (CR 608.2g).
offerOf :: ObjectRef.ObjectRef -> CastOffer.CastOffer -> OfferCast.OfferCast
offerOf whence offer = OfferCast.MkOfferCast {OfferCast.ref = Just whence, OfferCast.outsideTheGame = Nothing, OfferCast.caster = Reference.you, OfferCast.optionality = CastObligation.Optional, OfferCast.verb = PermissionVerb.Cast, OfferCast.offer = offer, OfferCast.repetition = CastRepetition.Once, OfferCast.copied = False, OfferCast.controlWhileResolving = False, OfferCast.handingChoices = False, OfferCast.targeting = Nothing, OfferCast.slot = Nothing}

-- | Cast for its cost, or without paying its mana cost.
priced :: Bool -> CastOffer.CastOffer
priced free = CastOffer.MkCastOffer {CastOffer.transformed = False, CastOffer.withoutPayingManaCost = free, CastOffer.payingInstead = Nothing, CastOffer.payingManaValue = Nothing, CastOffer.spending = ManaSpending.AsProduced, CastOffer.restriction = Nothing, CastOffer.offeredBy = Nothing, CastOffer.faceDown = Nothing, CastOffer.payableFromSpent = False, CastOffer.reduction = 0, CastOffer.additionalMana = Nothing, CastOffer.x = Nothing, CastOffer.additionalModes = 0, CastOffer.withoutExtraTurns = False}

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

-- | What an offer to cast is paid with, 'paying' undone.
charged :: CastOffer.CastOffer -> Fee
charged offer
  | CastOffer.withoutPayingManaCost offer = Free
  | Just (InsteadCost.Stated cost) <- CastOffer.payingInstead offer = Stated cost
  | Just kind <- CastOffer.payingManaValue offer = Valued kind
  | otherwise = Whole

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
          Monad.mfilter ((== e) . make) (Just (OfferCast.verb o, (((OfferCast.repetition o, ref), CastOffer.restriction offer), charged offer)))
        _ -> Nothing
      verbs = Grammar.choice [Grammar.exactly "cast " PermissionVerb.Cast, Grammar.exactly "play " PermissionVerb.Play]
      -- What was exiled face down, whatever has been done with the rest since.
      concealed =
        let worded s = Grammar.choice (foldMap (\(slot, many) -> Monad.guard (not many) *> [Grammar.exactly "the exiled card" (ObjectRef.InSlot slot)]) (Scope.hidden s))
         in Reference.noting (\r s -> case r of ObjectRef.InSlot slot -> Pile.holding Oracle.Filter.Singular slot s; _ -> s) Grammar.MkGrammar {Grammar.opens = Grammar.starting ["the exiled card"], Grammar.parse = \s t -> Grammar.parse (worded s) s t, Grammar.render = \s r -> Grammar.render (worded s) s r}
      once = Grammar.partial (\ref -> Just (CastRepetition.Once, ref)) (\(again, ref) -> Monad.guard (again == CastRepetition.Once) *> Just ref)
      card = Grammar.choice [Pile.ofNumber Oracle.Filter.Singular Pile.held, Reference.inSlot Reference.culled, concealed, Reference.inSlot (Reference.banished False ["that card", "it"]), Scope.rarely (Reference.inSlot (Reference.banished False ["the exiled card"])), paid]
      -- What was exiled to pay the cost (CR 400.7j).
      paid = Grammar.admitting (\s _ -> Scope.banishing s && Maybe.isNothing (Scope.exiled s)) (Grammar.exactly "it" (ObjectRef.InSlot Target.exiledSlot))
      limited =
        Grammar.choice
          [ Grammar.exactly "" Nothing,
            Grammar.partial (Just . Just) id (Grammar.before " if " (Grammar.choice (Grammar.before "it's " ranked : fmap Scope.rarely (described "that spell's " <> described "the spell's "))))
          ]
      described whose = [Grammar.before whose (Noun.measuredBy " is "), Grammar.before whose (Noun.workedOut (Noun.surpassed " is "))]
      -- "If its mana value is odd" is asked of the card, whose value a split card's
      -- halves share (CR 709.4b) and an adventurer card's Adventure does not change (CR 716.4).
      carded =
        Grammar.partial
          (\((ref, fee), f) -> case ref of ObjectRef.InSlot slot -> Just (((CastRepetition.Once, ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong slot f False)), Nothing), fee); _ -> Nothing)
          (\(((again, ref), f), fee) -> case ref of ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong slot g False) | again == CastRepetition.Once, Maybe.isNothing f -> Just ((ObjectRef.InSlot slot, fee), g); _ -> Nothing)
          (Grammar.both (Grammar.both card (fees Oracle.Filter.Singular)) (Grammar.before " if its mana value is " (Grammar.choice (fmap (\(word, parity) -> Grammar.exactly word (Filter.MeasureParity Measure.ManaValue (ParityOperand.Printed parity))) [("odd", Parity.Odd), ("even", Parity.Even)]))))
      -- "That card without paying its mana cost if it's an instant spell".
      single = Grammar.partial (\((what, fee), f) -> Just ((what, f), fee)) (\((what, f), fee) -> Just ((what, fee), f)) (Grammar.both (Grammar.both (once card) (fees Oracle.Filter.Singular)) limited)
      several = Grammar.choice (fmap (\number -> Grammar.both (Grammar.choice [amongst number, Reference.laxly (Grammar.partial narrowed (const Nothing) (amongst number))]) (fees number)) [Oracle.Filter.Singular, Oracle.Filter.Plural])
      -- Card data may say of the cards what is said of the spell.
      narrowed ((again, r), f) = case (r, f) of
        (ObjectRef.EachCardFromAmong e, Just g) -> Just ((again, ObjectRef.EachCardFromAmong e {EachCardFromAmong.filter = g}), Nothing)
        _ -> Nothing
      -- What the source exiled, as "hideaway" does (CR 702.75a).
      hidden = Grammar.partial (\again -> Just ((again, hoard), Nothing)) (\((again, ref), f) -> Monad.guard (ref == hoard && Maybe.isNothing f) *> Just again)
      -- One of them, where there are two (CR 903.3).
      commander :: Grammar ((CastRepetition.CastRepetition, ObjectRef.ObjectRef), Maybe Noun.Conjunct)
      commander = Grammar.exactly "your commander from the command zone" ((CastRepetition.Once, ObjectRef.EachCard (Filter.And [Filter.IsCommander, Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You), Filter.IsInZone Zone.Command])), Nothing)
      hoard = ObjectRef.EachCardInExiledPile (EachCardInExiledPile.MkEachCardInExiledPile ExiledPile.OwnAbilities Nothing False False)
      hideaway = Grammar.admitting (\s _ -> Maybe.isNothing (Scope.pile s) && Maybe.isNothing (Scope.exiled s) && Maybe.isNothing (Scope.culled s))
      piled =
        Grammar.choice
          [ Grammar.both (Grammar.choice [hidden (hideaway (Grammar.exactly "the exiled card" CastRepetition.AnyNumber)), Reference.laxly (Scope.rarely (hidden (hideaway (Grammar.exactly "the exiled card" CastRepetition.Once)))), hidden (Grammar.exactly ("a card exiled with " <> Reference.self) CastRepetition.Once), commander]) (fees Oracle.Filter.Singular),
            Grammar.both (hidden (Grammar.exactly ("any number of cards exiled with " <> Reference.self) CastRepetition.AnyNumber)) (fees Oracle.Filter.Plural)
          ]
   in Grammar.embed make match (Grammar.both verbs (Grammar.choice [single, carded, several, piled]))

-- | "Cast any number of cards exiled with ~ without paying their mana costs",
-- none of which need be cast.
wholesale :: Grammar Effect
wholesale = Grammar.admitting (const (\e -> case e of Effect.OfferCast o | Just (ObjectRef.EachCardInExiledPile _) <- OfferCast.ref o -> OfferCast.repetition o == CastRepetition.AnyNumber; _ -> False)) (Grammar.mentioning "any number of cards exiled with " casting)

-- | "That player may cast that card without paying its mana cost", of whoever's
-- library it was of.
conceded :: Grammar Effect
conceded =
  let whom s = Monad.mfilter (/= Reference.you) (fmap Scope.whose (Scope.pile s))
      -- "The exiled card's owner may cast that card": whatever of theirs the source
      -- exiled (CR 607.3).
      exiler = PlayerRef.OwnersOfExiledBy ExiledPile.OwnAbilities Target.selfSlot
      hoard = ObjectRef.EachCardInExiledPile (EachCardInExiledPile.MkEachCardInExiledPile ExiledPile.OwnAbilities Nothing False False)
      returned :: Grammar Effect
      returned =
        Grammar.embed
          (\fee -> Effect.OfferCast (offerOf hoard (paying fee)) {OfferCast.caster = exiler, OfferCast.repetition = CastRepetition.AnyNumber})
          (\e -> case e of Effect.OfferCast o -> Just (charged (OfferCast.offer o)); _ -> Nothing)
          (Grammar.partial (\(_, fee) -> Just fee) (Just . (,) exiler) (Grammar.both (Grammar.after (Grammar.admitting (const (== exiler)) Reference.exiler) " may cast that card") (fees Oracle.Filter.Singular)))
      by who = Grammar.partial (casts who) (\e -> case e of Effect.OfferCast o | OfferCast.caster o == who -> casts Reference.you e; _ -> Nothing)
      casts who e = case e of
        Effect.OfferCast o -> Just (Effect.OfferCast o {OfferCast.caster = who})
        _ -> Nothing
      -- A card they drafted into their hand.
      drafted :: Scope.Scope -> [Grammar Effect]
      drafted s = do
        Monad.guard (Maybe.isNothing (Scope.pile s))
        who <- foldMap pure (Scope.person s)
        slot <- foldMap pure (Scope.loosed s)
        [Reference.noting (\_ x -> x {Scope.unread = Set.delete slot (Scope.unread x), Scope.loosed = Nothing}) (Grammar.exactly "they may cast that card without paying its mana cost" (Effect.OfferCast (PhraseBook.freely (ObjectRef.InSlot slot)) {OfferCast.caster = PlayerRef.InSlot who}))]
      worded s = Grammar.choice (returned : drafted s <> foldMap (\slot -> [by (PlayerRef.InSlot slot) (Grammar.before "that opponent may " casting)]) (Scope.person s) <> foldMap (\who -> [by who (Grammar.before "that player may " casting), Scope.rarely (by who (Grammar.before "they may " casting))]) (whom s))
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["that player may ", "that opponent may ", "they may ", "the exiled card's owner may "], Grammar.parse = \s t -> Grammar.parse (worded s) s t, Grammar.render = \s e -> Grammar.render (worded s) s e}

-- | "Put the exiled card into your hand if it wasn't cast this way", of a card
-- exiled face down: a card cast is no longer there (CR 400.7).
uncast :: Grammar Effect
uncast =
  let left slot = Pile.putting (ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong slot (Filter.IsInZone Zone.Exile) False)) (Zone.Hand, (TapState.Untapped, LibraryPlacement.defaultValue))
      worded s = Grammar.choice (foldMap (\(slot, many) -> Monad.guard (not many) *> [Grammar.exactly "put the exiled card into your hand if it wasn't cast this way" (left slot)]) (Scope.hidden s))
   in Reference.forgetting Grammar.MkGrammar {Grammar.opens = Grammar.verbatim "put the exiled card into your hand if it wasn't cast this way", Grammar.parse = \s t -> Grammar.parse (worded s) s t, Grammar.render = \s e -> Grammar.render (worded s) s e}

-- | "Any number of spells from among them", "an instant or sorcery spell from
-- among those cards", of those looked at, revealed, exiled or milled.
amongst :: Oracle.Filter.Number -> Grammar ((CastRepetition.CastRepetition, ObjectRef.ObjectRef), Maybe Noun.Conjunct)
amongst number =
  let none = Filter.And []
      among kind pile = do
        Monad.guard (Scope.left pile /= Just 1 && Scope.sought pile == (Monad.guard (kind /= none) *> Just kind))
        Just (ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong (Scope.cards pile) kind False))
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

-- | What both faces of one card say, so that no phrase of 'PhraseBook' may: a
-- card taken from a damaged player's library, castable while a Wolf or Werewolf
-- of yours has attacked this turn (CR 508.1a, CR 608.2i).
raided :: Grammar [Effect]
raided =
  let attacked = PhraseBook.recorded (EventShape.AttackerDeclared AttackWindow.ThisTurn) [Filter.Or [Filter.HasSubtype (Subtype.Listed ListedSubtype.Wolf), Filter.HasSubtype (Subtype.Listed ListedSubtype.Werewolf)], PhraseBook.yours]
      taken = PhraseBook.seeking (PlayerRef.InSlot Trigger.thatPlayer) (Filter.Not (Filter.HasCardType CardType.Land)) (Quantity.Literal 1)
   in Grammar.exactly
        "exile a nonland card from their library at random. during any turn you attacked with a Wolf or Werewolf, you may cast that card and mana of any type can be spent to cast it"
        [ PhraseBook.placing taken Zone.Exile (Just PhraseBook.exiled) EntryRiders.defaultValue,
          Effect.GrantPlayFromExile (PhraseBook.granting (ObjectRef.InSlot PhraseBook.exiled)) {GrantPlayFromExile.verb = PermissionVerb.Cast, GrantPlayFromExile.spending = ManaSpending.AnyType, GrantPlayFromExile.condition = Just (PhraseBook.least 1 attacked)}
        ]

-- | An offer in words only one card has.
booked :: Grammar [Effect]
booked = Grammar.admitting (const (Foldable.all (\e -> case e of Effect.OfferCast _ -> True; _ -> False))) PhraseBook.instructions

-- | "If you haven't cast it", "if the player hasn't played the card": of a card
-- exiled before, asked by a delayed ability (CR 603.4).
unplayed :: Grammar (Maybe Condition.Type.Condition)
unplayed =
  let asked who slot = Condition.Type.Compares (Compares.MkCompares (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.PlayedBy who))) Comparison.AtMost (Quantity.Literal 0))
      -- Whether a card was cast is whether it was played (CR 701.18b).
      said slot who opener =
        [ Grammar.exactly (opener <> "cast it") (asked who slot),
          Scope.rarely (Grammar.exactly (opener <> "played it") (asked who slot)),
          Scope.rarely (Grammar.exactly (opener <> "cast the card") (asked who slot)),
          Scope.rarely (Grammar.exactly (opener <> "played the card") (asked who slot))
        ]
      worded s = Grammar.choice (foldMap (\(slot, many) -> Monad.guard (not many) *> (said slot Reference.you "you haven't " <> foldMap (\who -> said slot (PlayerRef.InSlot who) "the player hasn't ") (Scope.person s))) (Scope.exiled s))
      -- "It" is that card.
      named s = maybe s (\(slot, _) -> Pile.holding Oracle.Filter.Singular slot s) (Scope.exiled s)
   in Reference.noting (const named) . Grammar.partial (Just . Just) id . Grammar.before "if " . flip Grammar.after ", " $
        Grammar.MkGrammar {Grammar.opens = Grammar.starting ["you haven't ", "the player hasn't "], Grammar.parse = \s t -> Grammar.parse (worded s) s t, Grammar.render = \s c -> Grammar.render (worded s) s c}

-- | "If you do", or "if you cast a spell this way", of an offer beside which
-- sentences do something else: a clause of its own, which alone tells whether a
-- spell was cast. The first clause is at the place given.
rewarded :: Natural.Natural -> Grammar (Clause.Clause Card.Card Ability) -> Grammar [Effect] -> Grammar [Clause.Clause Card.Card Ability]
rewarded place told sentences =
  let plainly = Sentence.clause Optionality.Mandatory Nothing
      offers e = case e of
        Effect.OfferCast o -> OfferCast.optionality o == CastObligation.Optional
        _ -> False
      -- What comes before the offer, or after it.
      parted after es = case break offers es of
        (first@(_ : _), [offer]) | not after -> Just [plainly first, plainly [offer]]
        ([], offer : rest@(_ : _)) | after, not (Foldable.any offers rest) -> Just [plainly [offer], plainly rest]
        _ -> Nothing
      whole after =
        let at = if after then place else place + 1
            make (c, d) = Monad.guard (c == plainly (Sentence.effects c)) *> fmap (<> [d]) (parted after (Sentence.effects c))
            match cs = case cs of
              [a, b, d] -> Monad.mfilter ((== Just cs) . make) (Just (plainly (Sentence.effects a <> Sentence.effects b), d))
              _ -> Nothing
         in Grammar.partial make match (Grammar.both told (Grammar.choice ((Monad.guard (not after) *> [Conditional.following at sentences]) <> [Conditional.taking at (Grammar.before ". if you cast a spell this way, " sentences)])))
   in Grammar.whereSaid [". if you do, ", ". if you cast a spell this way, "] (Grammar.choice (fmap whole [False, True]))

-- | "You may cast that card without paying its mana cost. If you cast a creature
-- spell this way, it gains haste", asked of the spell, or of any spell of the
-- offer at the place given.
welcomed :: Natural.Natural -> Grammar [Effect] -> Grammar [Clause.Clause Card.Card Ability]
welcomed place sentences =
  let slot = SlotName.MkSlotName (Text.pack "cast")
      plainly = Sentence.clause Optionality.Mandatory Nothing
      bound to c = case Sentence.effects c of
        [Effect.OfferCast o] | c == plainly (Sentence.effects c), Maybe.isJust (OfferCast.slot o) /= Maybe.isJust to -> Just (plainly [Effect.OfferCast o {OfferCast.slot = to}])
        _ -> Nothing
      among f = Comparing.least 1 (Quantity.Count Count.Type.MkCount {Count.Type.scope = Scope.Type.OverBound BoundReading.AsBound slot, Count.Type.filter = f, Count.Type.aggregation = Aggregation.Members})
      kind c = case c of
        Condition.Type.Compares (Compares.MkCompares (Quantity.Count n) _ _) -> Monad.mfilter ((== c) . among) (Just (Count.Type.filter n))
        _ -> Nothing
      make (c, (f, es)) = fmap (\cast_ -> [cast_, (plainly es) {Clause.condition = Just (among f)}]) (bound (Just slot) c)
      match cs = case cs of
        [a, b] -> do
          f <- Clause.condition b >>= kind
          c <- bound Nothing a
          Monad.mfilter ((== Just cs) . make) (Just (c, (f, Sentence.effects b)))
        _ -> Nothing
      named = Reference.noting (\_ s -> s {Scope.antecedent = [slot], Scope.called = [Text.pack "spell"], Scope.gathered = Nothing, Scope.plural = False})
      kinds = Grammar.admitting (const (/= Filter.And [])) (Syntax.Cost.articled Noun.Spell)
      offer = Grammar.choice [freely, Sentence.mandatory offered]
      lone c = Foldable.length (Sentence.effects c) == 1
   in Grammar.whereSaid [" spell this way, "] . Grammar.choice $
        [ Grammar.partial make match (Grammar.both offer (Grammar.both (Grammar.before ". if you cast " (named (Grammar.after kinds " this way, "))) sentences)),
          Sentence.two (Grammar.admitting (const lone) offer) (Conditional.taking place (Grammar.before ". if you cast a spell this way, " sentences))
        ]

-- | "For as long as that card remains exiled, its owner may play it. A spell cast
-- by an opponent this way costs {2} more to cast": of one owner or the other.
dearer :: Grammar [Clause.Clause Card.Card Ability]
dearer =
  let leave e = case e of
        Effect.GrantPlayFromExile g | ObjectRef.InSlot slot <- GrantPlayFromExile.ref g, PlayerRef.HoldersOfBound Holder.Owner _ _ <- GrantPlayFromExile.player g, GrantPlayFromExile.increase g == 0 -> Just (g, slot)
        _ -> Nothing
      make (e, n) = fmap (\(g, slot) -> [granting PlayerRelation.Opponent slot g {GrantPlayFromExile.increase = Integer.toNaturalSaturating n}, granting PlayerRelation.You slot g]) (leave e)
      granting whose slot g = (Sentence.clause Optionality.Mandatory Nothing [Effect.GrantPlayFromExile g]) {Clause.condition = Just (held whose slot)}
      held whose slot = Comparing.least 1 (Quantity.Count Count.Type.MkCount {Count.Type.scope = Scope.Type.OverBound BoundReading.AsBound slot, Count.Type.filter = Filter.HeldBy Holder.Owner (ControllerRelation.Related whose), Count.Type.aggregation = Aggregation.Members})
      match cs = case fmap Sentence.effects cs of
        [[Effect.GrantPlayFromExile g], [e]] -> Monad.mfilter ((== Just cs) . make) (Just (e, toInteger (GrantPlayFromExile.increase g)))
        _ -> Nothing
   in Grammar.mentioning " by an opponent this way " (Grammar.partial make match (Grammar.both Pile.permitted (Grammar.before ". a spell cast by an opponent this way costs {" (Grammar.after Grammar.digits "} more to cast"))))

-- | What is done with a card that has not been cast, which is in exile still.
stranded :: Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
stranded =
  let from zone other e = case e of
        Effect.MoveToZone m | MoveToZone.origin m == zone -> Just (Effect.MoveToZone m {MoveToZone.origin = other})
        _ -> Nothing
      changing zone other c = fmap (\es -> c {Clause.effects = es}) (traverse (from zone other) (Clause.effects c))
   in Grammar.partial (changing Nothing (Just Zone.Exile)) (changing (Just Zone.Exile) Nothing)

-- | An offer at the place given and what is done where it is not taken, by one of
-- the instructions given, or sentences, said as of before it.
spurned :: Natural.Natural -> Grammar (Clause.Clause Card.Card Ability) -> Grammar [Effect] -> Grammar [Clause.Clause Card.Card Ability]
spurned place option sentences =
  refused place option sentences (Grammar.choice [freely, Sentence.mandatory (Grammar.choice [offered, booked]), Conditional.asking place freely])

-- | The same, where what the offer asks is measured against a number, which is
-- worked out in a clause before it: a clause of both would have been carried out
-- though nothing was cast.
outbid :: (Grammar [Effect] -> Grammar [Effect]) -> Natural.Natural -> Grammar (Clause.Clause Card.Card Ability) -> Grammar [Effect] -> Grammar [Clause.Clause Card.Card Ability]
outbid reckoning place option sentences =
  let plainly = Sentence.clause Optionality.Mandatory Nothing
      offer = Sentence.mandatory (reckoning (Grammar.choice [Grammar.only (Grammar.before "you may " casting), offered]))
   in Grammar.partial
        (\cs -> case cs of [a, b] | (bound@(_ : _), [e]) <- span isBound (Sentence.effects a) -> Just [plainly bound, plainly [e], b]; _ -> Nothing)
        (\cs -> case cs of [x, y, b] | bound@(_ : _) <- Sentence.effects x, Foldable.all isBound bound, x == plainly bound, [e] <- Sentence.effects y, y == plainly [e] -> Just [plainly (bound <> [e]), b]; _ -> Nothing)
        (refused (place + 1) option sentences offer)

-- | Whether it only works a number out.
isBound :: Effect -> Bool
isBound e = case e of
  Effect.BindAmount _ -> True
  _ -> False

-- | An offer, the one at the place given, and what is done where it is not taken.
refused :: Natural.Natural -> Grammar (Clause.Clause Card.Card Ability) -> Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability) -> Grammar [Clause.Clause Card.Card Ability]
refused place option sentences offer =
  let -- "It" is the one card offered, whatever else has been named.
      once_ s = case Scope.pile s of
        Just pile | Scope.left pile == Just 1, not (Scope.parted pile), Foldable.notElem (Text.pack "card") (Scope.called s) -> Pile.holding Oracle.Filter.Singular (Scope.cards pile) s
        _ -> s
      after g = g {Grammar.parse = Grammar.parse g . once_, Grammar.render = Grammar.render g . once_}
      paired = Grammar.partial (\(a, b) -> Just [a, b]) (\cs -> case cs of [a, b] -> Just (a, b); _ -> Nothing)
      -- "Otherwise" is of what the offer asks of the spell.
      asks c = Foldable.any (\e -> case e of Effect.OfferCast o -> Maybe.isJust (CastOffer.restriction (OfferCast.offer o)); _ -> False) (Sentence.effects c)
      -- What else is done with a spell is done though none was cast, so that an
      -- offer beside it would never have been declined.
      alone = Grammar.admitting (const ((== 1) . Foldable.length . filter (not . isBound) . Sentence.effects)) offer
      optional_ =
        Grammar.partial
          (\c -> Monad.guard (Maybe.isNothing (Clause.ifTaken c)) *> Just c {Clause.ifTaken = untaken})
          (\c -> Monad.guard (Clause.ifTaken c == untaken && Clause.optionality c == Sentence.may) *> Just c {Clause.ifTaken = Nothing})
          (Grammar.before ". if you don't, " option)
      untaken = Clause.ifTaken (Sentence.clause Optionality.Mandatory (Just (IfTaken.NoneTaken (ClauseIndex.MkClauseIndex place NonEmpty.:| []))) [])
   in paired $
        Grammar.choice
          [ Sentence.undone alone (after (Grammar.choice [declined place sentences, optional_])),
            Scope.rarely (Sentence.undone (Grammar.admitting (const asks) alone) (after (Conditional.refusing place (Grammar.before ". otherwise, " sentences))))
          ]

-- | "If you don't, ...", of the offer at the place given.
declined :: Natural.Natural -> Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability)
declined place sentences =
  Conditional.refusing place . Grammar.before ". if you don't" . Grammar.choice $
    [ Grammar.before ", " sentences,
      Scope.rarely (Grammar.before " cast it, " sentences),
      Scope.rarely (Grammar.before " cast it this way, " sentences),
      Scope.rarely (Grammar.before " cast that card, " sentences),
      Scope.rarely (Grammar.before " cast that card this way, " sentences)
    ]
