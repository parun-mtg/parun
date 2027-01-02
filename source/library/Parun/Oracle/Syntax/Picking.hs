{-# LANGUAGE Safe #-}

-- | What a player picks among permanents as an instruction is carried out (CR
-- 608.2d), nothing having been targeted: "return a land you control to its
-- owner's hand".
module Parun.Oracle.Syntax.Picking where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CausedAct as CausedAct
import qualified Parun.Types.ChoosePermanents as ChoosePermanents
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PickedAct as PickedAct
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Tap as Tap
import qualified Parun.Types.Untap as Untap
import qualified Parun.Types.Zone as Zone

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | So many permanents of a description, of your choice.
pick :: HowMany.HowMany -> Noun.Conjunct -> ChosenPermanents.ChosenPermanents
pick n f =
  ChosenPermanents.MkChosenPermanents
    { ChosenPermanents.filter = f,
      ChosenPermanents.chooser = Reference.you,
      ChosenPermanents.count = n,
      ChosenPermanents.total = Nothing,
      ChosenPermanents.zone = Zone.Battlefield,
      ChosenPermanents.ownZones = Set.empty,
      ChosenPermanents.selection = CardSelection.ByChoice,
      ChosenPermanents.differentIn = Set.empty
    }

-- | A pick of so many, worded as given.
picking :: Grammar (HowMany.HowMany, Noun.Conjunct) -> Grammar ObjectRef.ObjectRef
picking =
  Grammar.partial
    (Just . ObjectRef.ChosenPermanents . uncurry pick)
    (\r -> case r of ObjectRef.ChosenPermanents c | c == pick (ChosenPermanents.count c) (ChosenPermanents.filter c) -> Just (ChosenPermanents.count c, ChosenPermanents.filter c); _ -> Nothing)

-- | A description of so many exactly as given.
numbering :: HowMany.HowMany -> Grammar Noun.Conjunct -> Grammar (HowMany.HowMany, Noun.Conjunct)
numbering n = Grammar.partial (Just . (,) n) (\(m, f) -> Monad.guard (m == n) *> Just f)

-- | Permanents in the number given, "other" ones or not.
described :: Oracle.Filter.Number -> Grammar Noun.Conjunct
described number =
  let phrase = Noun.phrase Noun.Permanent number
   in Noun.filtered (Grammar.choice [phrase, Grammar.before "other " (Reference.other phrase)])

-- | "A land you control", "another creature you control", "up to one Aura you
-- control".
one :: Grammar ObjectRef.ObjectRef
one = picking lone

-- | "One of them", "either of them", of several named already, who are "them"
-- still.
among :: Grammar ObjectRef.ObjectRef
among =
  let which = Grammar.choice [Reference.pronouns "one of them", Scope.rarely (Reference.pronouns "either of them")]
   in picking (Grammar.partial (\slot -> Just (HowMany.one, Filter.IsBound slot)) (\(n, f) -> case f of Filter.IsBound slot | n == HowMany.one -> Just slot; _ -> Nothing) which)

-- | "Two lands you control", "X creatures", "up to two lands", "any number of other creatures
-- you control".
several :: Grammar ObjectRef.ObjectRef
several = picking many

-- | However many, whoever picks.
numbers :: Grammar (HowMany.HowMany, Noun.Conjunct)
numbers = Grammar.choice [lone, many]

lone, many :: Grammar (HowMany.HowMany, Noun.Conjunct)
lone =
  Grammar.choice
    [ numbering HowMany.one (Cost.articled Noun.Permanent),
      numbering (HowMany.UpTo (Just (Quantity.Literal 1))) (Grammar.before "up to one " (described Oracle.Filter.Singular))
    ]
many =
  let counted number make held = Grammar.partial (\(n, f) -> Just (make n, f)) (\(m, f) -> fmap (\n -> (n, f)) (held m)) (Grammar.both (Grammar.after number " ") (described Oracle.Filter.Plural))
      literally = Number.literal Number.several
   in Grammar.choice
        [ counted literally HowMany.Exactly (\m -> case m of HowMany.Exactly n@(Quantity.Literal _) -> Just n; _ -> Nothing),
          -- An X the sentence says what it is (CR 107.3i).
          counted (Grammar.admitting (\s n -> Maybe.isJust (Scope.defined s) || n /= Quantity.InSlot Target.xSlot) Number.x) HowMany.Exactly (\m -> case m of HowMany.Exactly (Quantity.Literal _) -> Nothing; HowMany.Exactly n -> Just n; _ -> Nothing),
          Grammar.before "up to " (counted literally (HowMany.UpTo . Just) (\m -> case m of HowMany.UpTo (Just n@(Quantity.Literal _)) -> Just n; _ -> Nothing)),
          numbering (HowMany.UpTo Nothing) (Grammar.before "any number of " (described Oracle.Filter.Plural))
        ]

-- | An instruction's one object, and the instruction with another in its place.
object :: Effect -> Maybe (ObjectRef.ObjectRef, ObjectRef.ObjectRef -> Effect)
object e = case e of
  Effect.MoveToZone m -> Just (MoveToZone.ref m, \r -> Effect.MoveToZone m {MoveToZone.ref = r})
  Effect.PutCounters p | [_] <- Foldable.toList (PutCounters.parts p) -> Just (PutCounters.ref p, \r -> Effect.PutCounters p {PutCounters.ref = r})
  Effect.Tap t -> Just (Tap.ref t, \r -> Effect.Tap t {Tap.ref = r})
  Effect.Untap t -> Just (Untap.ref t, \r -> Effect.Untap t {Untap.ref = r})
  _ -> Nothing

-- | What a pick made for an instruction is held to, that nothing it could not be
-- done to be offered (CR 608.2d).
act :: Effect -> Maybe PickedAct.PickedAct
act e = case e of
  Effect.PutCounters p -> Just (PickedAct.PutCounter (PutCounters.kind p))
  Effect.MoveToZone m | MoveToZone.zone m == Zone.Exile -> Just (PickedAct.Caused CausedAct.Exile)
  _ -> Nothing

-- | Whether an instruction leaves its object where it is. What has moved is
-- another object (CR 400.7), so "it" after a move is not the permanent picked.
stays :: Effect -> Bool
stays e = case e of
  Effect.MoveToZone _ -> False
  _ -> True

-- | An instruction whose object is picked, which later words may name: the pick
-- is then an effect of its own before it. Card data may write it so in any case.
picked :: Grammar Effect -> Grammar [Effect]
picked g =
  let numbered = fmap (SlotName.MkSlotName . Text.pack) ("picked" : fmap (\n -> "picked" <> show n) [2 :: Integer ..])
      choosing :: Effect -> SlotName.SlotName -> ChosenPermanents.ChosenPermanents -> Effect
      choosing e slot c = Effect.ChoosePermanents ChoosePermanents.MkChoosePermanents {ChoosePermanents.permanents = c, ChoosePermanents.slot = slot, ChoosePermanents.pileChooser = Nothing, ChoosePermanents.rest = Nothing, ChoosePermanents.linked = False, ChoosePermanents.act = act e, ChoosePermanents.secret = False}
      -- "It" after it is the one picked, and "another" other than that.
      named slot c s = (Reference.bearing (Noun.conjuncts (ChosenPermanents.filter c)) s) {Scope.antecedent = [slot], Scope.called = if ChosenPermanents.count c == HowMany.one then [] else Noun.callings (ChosenPermanents.filter c), Scope.gathered = Nothing, Scope.plural = ChosenPermanents.count c /= HowMany.one, Scope.filled = Set.insert slot (Scope.filled s)}
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> do
            (e, after, rest) <- Grammar.parse g s t
            let apart = do
                  Monad.guard (Text.length rest > 1 && stays e)
                  (ObjectRef.ChosenPermanents c, with) <- foldMap pure (object e)
                  slot <- take 1 (filter (\n -> Set.notMember n (Scope.filled after)) numbered)
                  let final = named slot c after
                  [([choosing e slot c, with (ObjectRef.InSlot slot)], final {Scope.unread = Set.insert slot (Scope.unread final)}, rest)]
            Attempt.each (([e], after, rest) : apart),
          Grammar.render = \s es -> case es of
            [e] -> Grammar.render g s e
            [Effect.ChoosePermanents p, e]
              | Just (ObjectRef.InSlot slot, with) <- object e,
                slot == ChoosePermanents.slot p,
                c <- ChoosePermanents.permanents p,
                choosing e slot c == Effect.ChoosePermanents p ->
                  fmap (fmap (named slot c)) (Grammar.render g s (with (ObjectRef.ChosenPermanents c)))
            _ -> []
        }

-- | "Choose a creature you control", which "it", "that creature" and "that
-- permanent" then are.
chosen :: Grammar Effect
chosen =
  let slot = SlotName.MkSlotName (Text.pack "chosen")
      make f = Effect.ChoosePermanents ChoosePermanents.MkChoosePermanents {ChoosePermanents.permanents = pick HowMany.one f, ChoosePermanents.slot = slot, ChoosePermanents.pileChooser = Nothing, ChoosePermanents.rest = Nothing, ChoosePermanents.linked = False, ChoosePermanents.act = Nothing, ChoosePermanents.secret = False}
      match e = case e of
        Effect.ChoosePermanents p -> Just (ChosenPermanents.filter (ChoosePermanents.permanents p))
        _ -> Nothing
      named e s =
        let kinds = foldMap Noun.conjuncts (match e)
            nouns = Foldable.concatMap Noun.callings kinds <> [Text.pack "permanent"]
         in (Reference.bearing kinds s) {Scope.antecedent = [slot], Scope.called = nouns, Scope.worded = [([Text.pack "that permanent"], slot)], Scope.gathered = Nothing, Scope.plural = False, Scope.filled = Set.insert slot (Scope.filled s), Scope.unread = Set.insert slot (Scope.unread s)}
   in Reference.noting named . Grammar.embed make match . Grammar.before "choose " $
        Grammar.admitting (const (Foldable.elem (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)) . Noun.conjuncts)) (Cost.articled Noun.Permanent)

-- | An instruction to pick any number, which says how many it was done to where
-- later words ask: "creature tapped this way", "that many".
counting :: Grammar Effect -> Grammar Effect
counting g =
  let several_ e = case object e of
        Just (ObjectRef.ChosenPermanents c, _) | HowMany.UpTo Nothing <- ChosenPermanents.count c -> Just (ChosenPermanents.filter c)
        _ -> Nothing
      -- What the instruction calls what it was done to, the words for that, and
      -- the number of them.
      kept e = case e of
        Effect.Tap t -> Just (Tap.tapped t, \slot -> Effect.Tap t {Tap.tapped = slot}, "tapped", Quantity.BoundCount)
        Effect.MoveToZone m | MoveToZone.zone m == Zone.Hand -> Just (MoveToZone.slot m, \slot -> Effect.MoveToZone m {MoveToZone.slot = slot}, "returned", gone)
        _ -> Nothing
      gone slot = Quantity.Count Count.Type.MkCount {Count.Type.scope = Scope.Type.OverBound BoundReading.BeforeMove slot, Count.Type.filter = Filter.And [], Count.Type.aggregation = Aggregation.Members}
      nouns s f = do
        kind <- Noun.conjuncts f
        Monad.guard (case kind of Filter.HasCardType _ -> True; Filter.HasSubtype _ -> True; _ -> False)
        let word number = take 1 (fmap fst (Grammar.render (Noun.phrase Noun.Permanent number) s [kind]))
        zip (word Oracle.Filter.Singular) (word Oracle.Filter.Plural)
      whole f name of_ s =
        let said (singular, plural) = (Text.unpack singular <> " " <> name, Text.unpack plural <> " " <> name)
            noted slot _ after = Foldable.foldr (\words_ -> Scope.tallying True (said words_) (of_ slot)) after ((Text.pack "permanent", Text.pack "permanents") : nouns s f)
         in Reference.filling name (kept Monad.>=> (\(slot, _, _, _) -> slot)) (\slot e -> maybe e (\(_, set, _, _) -> set slot) (kept e)) noted
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> do
            (e, after, rest) <- Grammar.parse g s t
            let asked name = Foldable.any (\w -> Text.isInfixOf (Text.pack w) rest) [name <> " this way", "that many", "that much"]
                again_ = Grammar.MkGrammar {Grammar.opens = Grammar.opens g, Grammar.parse = \_ _ -> pure (e, after, rest), Grammar.render = Grammar.render g}
            case (several_ e, kept e) of
              (Just f, Just (Nothing, _, name, of_)) | asked name -> Grammar.parse (whole f name of_ after again_) s t
              _ -> pure (e, after, rest),
          Grammar.render = \s e -> case (several_ e, kept e) of
            (Just f, Just (Just _, _, name, of_)) -> Grammar.render (whole f name of_ s g) s e
            _ -> Grammar.render g s e
        }
