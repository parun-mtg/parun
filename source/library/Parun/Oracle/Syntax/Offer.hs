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
import qualified Parun.Oracle.Syntax.Condition as Condition
import qualified Parun.Oracle.Syntax.Conditional as Conditional
import qualified Parun.Oracle.Syntax.Cost as Syntax.Cost
import qualified Parun.Oracle.Syntax.Exiled as Exiled
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Pile as Pile
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Sentence as Sentence
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CastObligation as CastObligation
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.CastRepetition as CastRepetition
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.EachCardInExiledPile as EachCardInExiledPile
import qualified Parun.Types.EachCardInHiddenZone as EachCardInHiddenZone
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantLookAtExiled as GrantLookAtExiled
import qualified Parun.Types.GrantPlayFromExile as GrantPlayFromExile
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OfferCast as OfferCast
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Replace as Replace
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChangePattern as ZoneChangePattern
import qualified Parun.Types.ZoneChangeR as ZoneChangeR
import qualified Parun.Types.ZoneScope as ZoneScope

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | "You may cast a spell with mana value 3 or less from your hand without paying
-- its mana cost" (CR 608.2g).
castFree :: Grammar Effect
castFree =
  let make ((f, whence), gratis) = Effect.OfferCast (offerOf whence (costing gratis f))
      match e = case e of
        Effect.OfferCast o -> fmap (\r -> ((Maybe.fromMaybe (Filter.And []) (CastOffer.restriction (OfferCast.offer o)), r), CastOffer.withoutPayingManaCost (OfferCast.offer o))) (OfferCast.ref o)
        _ -> Nothing
      hand = ObjectRef.EachCardInHiddenZone EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = HiddenZone.Hand, EachCardInHiddenZone.scope = ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You), EachCardInHiddenZone.filter = Nothing}
      costing gratis f = (priced gratis) {CastOffer.restriction = Monad.guard (f /= Filter.And []) *> Just f}
      origins = Grammar.choice [Grammar.exactly " from your hand" hand, linked]
      -- What the source's own abilities exiled (CR 607.2a).
      linked = Grammar.partial (\((), whose) -> Just (piled whose)) (\r -> Foldable.find ((== r) . piled) [[], [Exiled.owned]] >>= \whose -> Just ((), whose)) (Grammar.both (Grammar.word " from among cards") (Grammar.after Exiled.whose (" exiled with " <> Reference.self)))
      piled whose = ObjectRef.EachCardInExiledPile EachCardInExiledPile.MkEachCardInExiledPile {EachCardInExiledPile.pile = ExiledPile.OwnAbilities, EachCardInExiledPile.filter = Monad.guard (not (Foldable.null whose)) *> Just (Noun.conjunction whose), EachCardInExiledPile.top = False, EachCardInExiledPile.departed = False}
      spell = Grammar.before "you may cast " (Grammar.both (Noun.workedOut (Syntax.Cost.articled Noun.Spell)) origins)
      -- "From your hand with mana value less than or equal to that damage".
      after_ =
        Grammar.partial
          (\((f, from), g) -> Just (Noun.conjunction (Noun.conjuncts f <> [g]), from))
          (\(f, from) -> List.unsnoc (Noun.conjuncts f) >>= \(fs, g) -> Just ((Noun.conjunction fs, from), g))
          (Grammar.both spell (Grammar.before " with " Noun.outnumbered))
   in Grammar.embed make match (Grammar.both (Grammar.choice [spell, after_]) (Grammar.choice [Grammar.exactly " without paying its mana cost" True, Grammar.exactly "" False]))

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

-- | What exiles a card face down where the card says elsewhere that you may look at
-- those cards: the leave to look goes with it, for as long as you control the
-- source. The paragraph that says so, as a standing rule, is not implemented
-- (#16325).
watching :: Grammar [Effect] -> Grammar [Effect]
watching g =
  let looks slot = Effect.GrantLookAtExiled GrantLookAtExiled.MkGrantLookAtExiled {GrantLookAtExiled.cards = ObjectRef.InSlot slot, GrantLookAtExiled.player = Reference.you, GrantLookAtExiled.followsExiler = True}
      hiding e = case e of
        Effect.MoveToZone m | EntryRiders.exiledFaceDown (MoveToZone.riders m) -> let slot = Maybe.fromMaybe Pile.exiledSlot (MoveToZone.slot m) in [Effect.MoveToZone m {MoveToZone.slot = Just slot}, looks slot]
        _ -> [e]
      bare es = case es of
        e : rest | Effect.MoveToZone m <- e, Just slot <- MoveToZone.slot m, l : others <- rest, l == looks slot -> e : bare others
        e : rest -> e : bare rest
        [] -> []
      watched = Grammar.partial (Just . foldMap hiding) (Just . bare) g
      whole s = if Scope.veil s == Scope.Watched then watched else g
   in Grammar.MkGrammar {Grammar.opens = Grammar.opens g, Grammar.parse = \s t -> Grammar.parse (whole s) s t, Grammar.render = \s es -> Grammar.render (whole s) s es}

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

-- | "You may cast target instant or sorcery card from your graveyard without
-- paying its mana cost. If that spell would be put into your graveyard, exile it
-- instead" (CR 608.2g, CR 614.1a).
regranting :: Grammar [Effect]
regranting =
  let slot = SlotName.MkSlotName (Text.pack "spell")
      offer (chosen_, free) = offerOf (ObjectRef.InSlot chosen_) (priced free)
      exiled =
        Effect.Replace
          Replace.MkReplace
            { Replace.duration = Duration.Indefinite,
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
      make (o, away) = if away then [Effect.OfferCast (offer o) {OfferCast.slot = Just slot}, exiled] else [Effect.OfferCast (offer o)]
      match es = case es of
        Effect.OfferCast o : rest | Just (ObjectRef.InSlot chosen_) <- OfferCast.ref o -> Just ((chosen_, CastOffer.withoutPayingManaCost (OfferCast.offer o)), not (Foldable.null rest))
        _ -> Nothing
      card = Grammar.choice (fmap (\relation -> Reference.targetCard relation Oracle.Filter.Singular) [PlayerRelation.You, PlayerRelation.Opponent, PlayerRelation.AnyPlayer])
      cost = Grammar.choice [Grammar.exactly " without paying its mana cost" True, Grammar.exactly "" False]
      instead = Grammar.choice (fmap (\whose -> Grammar.exactly (". If that spell would be put into " <> whose <> " graveyard, exile it instead") True) ["your", "a", "their"] <> [Grammar.exactly "" False])
   in Reference.forgetting (Grammar.embed make match (Grammar.before "you may cast " (Grammar.both (Grammar.both card cost) instead)))

-- | "You may cast that card without paying its mana cost."
freely :: Grammar (Clause.Clause Card.Card Ability)
freely = Grammar.embed (Sentence.clause Optionality.Mandatory Nothing . pure) (\c -> case Sentence.effects c of [e] -> Just e; _ -> Nothing) (Grammar.before "you may " Pile.casting)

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
