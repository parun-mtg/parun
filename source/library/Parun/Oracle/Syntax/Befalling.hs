{-# LANGUAGE Safe #-}

-- What an event befell, and what the words after it may name
-- ('Parun.Oracle.Syntax.Trigger').
module Parun.Oracle.Syntax.Befalling where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Verb as Verb
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.AttackCount as AttackCount
import qualified Parun.Types.AttackMeasure as AttackMeasure
import qualified Parun.Types.AttackTrigger as AttackTrigger
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamageRecipient as DamageRecipient
import qualified Parun.Types.DamageTrigger as DamageTrigger
import qualified Parun.Types.DeclarationTrigger as DeclarationTrigger
import qualified Parun.Types.DiscardSubject as DiscardSubject
import qualified Parun.Types.DiscardTrigger as DiscardTrigger
import qualified Parun.Types.DiscardWay as DiscardWay
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerActsOn as PlayerActsOn
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SacrificeTrigger as SacrificeTrigger
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourcePlayer as SourcePlayer
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency

type Grammar = Reference.Grammar

-- | The word preferred, with the other read as well.
opening :: String -> String -> Grammar a -> Grammar a
opening preferred alternative g = Grammar.choice [Grammar.before preferred g, Grammar.before alternative g]

-- | A condition after which "it" names the slot.
about :: [SlotName.SlotName] -> Grammar a -> Grammar a
about slots = noting (\s -> s {Scope.antecedent = slots, Scope.befallen = filter (/= Target.selfSlot) slots})

-- | An event after which the object is gone, known as it last existed.
departing :: SlotName.SlotName -> Grammar a -> Grammar a
departing slot =
  let moved p = case p of
        PlayerRef.HolderOfBound role hop _ -> PlayerRef.HolderOfBound role hop slot
        _ -> p
   in noting (\s -> s {Scope.departed = Just slot, Scope.whom = fmap moved (Scope.whom s), Scope.much = fmap (laden slot) (Scope.much s)})

-- | "That many", of the counters an object had, asked of the slot given.
laden :: SlotName.SlotName -> Quantity.Quantity -> Quantity.Quantity
laden slot q = case q of
  Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot _ Quantity.ObjectCountersOfAnyKind) -> Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot Quantity.ObjectCountersOfAnyKind)
  _ -> q

-- | How many counters are on an object described by having some.
bearing :: Noun.Conjunct -> SlotName.SlotName -> Maybe Quantity.Quantity
bearing f slot = Monad.guard (Foldable.elem Filter.HasCountersOfAnyKind (Noun.conjuncts f)) *> Just (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot Quantity.ObjectCountersOfAnyKind))

-- | A condition befalling a player, whom "that player" names after it.
befalling :: Grammar a -> Grammar a
befalling = noting (\s -> s {Scope.person = Just Trigger.thatPlayer})

-- | A player's attack on another, after which "that attacking player" is whose it
-- was (CR 508.3).
assailed :: Grammar a -> Grammar a
assailed = noting (\s -> s {Scope.aggressor = Just Trigger.attackingPlayer})

-- | An attack, after which "defending player" is whom it was on (CR 508.5).
attacking :: Grammar a -> Grammar a
attacking = noting (\s -> s {Scope.defending = Just Trigger.thatPlayer})

noting :: (Scope.Scope -> Scope.Scope) -> Grammar a -> Grammar a
noting named g =
  Grammar.MkGrammar
    { Grammar.opens = Grammar.opens g,
      Grammar.parse = \s t -> fmap (\(a, after, rest) -> (a, named after, rest)) (Grammar.parse g s t),
      Grammar.render = \s a -> fmap (fmap named) (Grammar.render g s a)
    }

-- | An event of the source's own: "~ enters".
own :: String -> TriggerCondition.TriggerCondition -> Grammar TriggerCondition.TriggerCondition
own verb = about [Target.selfSlot] . Grammar.exactly (Reference.self <> " " <> verb)

discarding :: DiscardSubject.DiscardSubject -> TriggerCondition.TriggerCondition
discarding subject = TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger subject DiscardWay.AnyDiscard Batching.EachOccurrence TriggerFrequency.EveryTime)

sacrificing :: PlayerRelation.PlayerRelation -> Noun.Conjunct -> SacrificeTrigger.SacrificeTrigger
sacrificing relation f = SacrificeTrigger.MkSacrificeTrigger {SacrificeTrigger.acts = PlayerActsOn.MkPlayerActsOn relation f, SacrificeTrigger.batching = Batching.EachOccurrence, SacrificeTrigger.cause = Nothing, SacrificeTrigger.whileCasting = Nothing}

-- | "~ or another creature".
another :: Grammar Noun.Conjunct
another = Noun.filtered (Grammar.before (Reference.self <> " or another ") (Noun.phrase Noun.Permanent Oracle.Filter.Singular))

-- | "That creature", "it" or "target creature": one a delayed ability is about,
-- named before it (CR 603.7c).
already :: Grammar Noun.Conjunct
already =
  Reference.noting (\f s -> Foldable.foldr Reference.reading s (boundIn f)) $
    Grammar.embed Filter.IsBound boundIn (Grammar.choice [Reference.pronoun "it", Reference.that, Reference.targetPermanent Oracle.Filter.Singular, Reference.theTargeted])

boundIn :: Noun.Conjunct -> Maybe SlotName.SlotName
boundIn f = case f of
  Filter.IsBound slot -> Just slot
  _ -> Nothing

-- | What leaves the battlefield, described or named before.
leaver :: Noun.Conjunct -> LeavingPermanent.LeavingPermanent
leaver f = maybe (LeavingPermanent.Matching f) LeavingPermanent.Bound (boundIn f)

-- | The scope once an event has befallen what 'already' names, which is still
-- that where it is still there.
renamed :: [SlotName.SlotName] -> SlotName.SlotName -> Scope.Scope -> Scope.Scope
renamed held slot s =
  let gone = held == [Target.becameSlot]
   in s {Scope.antecedent = if gone then held else [slot], Scope.befallen = Monad.guard gone *> held, Scope.whom = Nothing}

-- | 'already', which an event has befallen, and these slots then hold.
afresh :: [SlotName.SlotName] -> Grammar Noun.Conjunct
afresh held = Reference.noting (maybe id (renamed held) . boundIn) already

-- | "~ or equipped creature", the source or what it is attached to.
hosting :: Grammar Noun.Conjunct
hosting =
  let either' = Filter.Or [Filter.IsSource, Filter.HasAttached Filter.IsSource]
   in Grammar.partial (const (Just either')) (\f -> Monad.guard (f == either') *> Just (ObjectRef.EachMatching Filter.IsHostOfSource)) (Grammar.before (Reference.self <> " or ") Reference.host)

-- | An event befalling a permanent of a description, which "it" names after it.
permanent :: SlotName.SlotName -> String -> (Noun.Conjunct -> TriggerCondition.TriggerCondition) -> (TriggerCondition.TriggerCondition -> Maybe Noun.Conjunct) -> Grammar TriggerCondition.TriggerCondition
permanent slot verb make match =
  let gone c = case c of
        TriggerCondition.Leaves _ -> [slot]
        _ -> []
      -- "That player", of a creature an opponent controls.
      theirs fs = Monad.guard (Foldable.elem (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)) fs) *> Just (PlayerRef.HolderOfBound Holder.Controller Hop.Itself slot)
   in Grammar.choice
        [ Reference.noting (\c s -> s {Scope.called = foldMap generic (match c), Scope.kindred = filter (not . Foldable.null . Noun.callings) (foldMap Noun.conjuncts (match c)), Scope.whom = theirs (foldMap Noun.conjuncts (match c)), Scope.much = Monad.mplus (match c >>= flip bearing slot) (Scope.much s)})
            . Reference.noting (\c s -> if Foldable.elem (Filter.HeldBy Holder.Controller (ControllerRelation.NamedBySource SourcePlayer.Enchanted)) (foldMap Noun.conjuncts (match c)) then s {Scope.person = Just Trigger.thatPlayer} else s)
            . about [slot]
            $ Grammar.embed make match (Grammar.after (Grammar.choice [Cost.articled Noun.Permanent, included, hosting]) (" " <> verb)),
          Reference.noting (\c -> maybe id (renamed (gone c)) (match c Monad.>>= boundIn)) $ Grammar.embed make match (Grammar.after already (" " <> verb))
        ]

-- | "~ or another creature", of which the source is named whatever it is by then
-- (CR 700.7).
included :: Grammar Noun.Conjunct
included =
  Grammar.partial
    (\f -> Just (Filter.Or [Filter.IsSource, f]))
    (\f -> case f of Filter.Or [Filter.IsSource, g] -> Just g; _ -> Nothing)
    another

-- | An event in an amount, which "that much" is after it.
amounting :: Grammar a -> Grammar a
amounting = noting (\s -> s {Scope.much = Just (Quantity.InSlot Target.thatMuchSlot), Scope.brought = []})

-- | 'amounting', of what the words given name: "1 life you lost".
bringing :: [(Scope.Counted, String)] -> Grammar a -> Grammar a
bringing named = noting (\s -> s {Scope.brought = fmap (fmap Text.pack) named}) . amounting

deals :: ActingPermanent.ActingPermanent -> Maybe DamageKind.DamageKind -> Set.Set (DamageRecipient.DamageRecipient Keyword.Keyword) -> TriggerCondition.TriggerCondition
deals actor kind recipients = TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger actor kind recipients Comparison.AtLeast 0 False TriggerFrequency.EveryTime Batching.EachOccurrence False False)

-- | What the source is attached to, as an event names it.
attached :: String -> (ActingPermanent.ActingPermanent -> TriggerCondition.TriggerCondition) -> Grammar TriggerCondition.TriggerCondition
attached verb make =
  let c = make (ActingPermanent.Matching (Filter.HasAttached Filter.IsSource))
   in Grammar.partial (const (Just c)) (\x -> Monad.guard (x == c) *> Just (ObjectRef.EachMatching Filter.IsHostOfSource)) (Grammar.after Reference.host (" " <> verb))

-- | 'Noun.callings', or the one word for a permanent of no kind.
generic :: Noun.Conjunct -> [Text.Text]
generic f = if Foldable.null (Noun.callings f) then [Text.pack "permanent"] else Noun.callings f

-- | An event for each verb, its object's words read once however many there are.
befell :: [Verb.Verb] -> Grammar TriggerCondition.TriggerCondition
befell verbs =
  let matching = ActingPermanent.Matching
      filterOf a = case a of
        ActingPermanent.Matching f | f /= Filter.IsSource, f /= Filter.HasAttached Filter.IsSource -> Just f
        _ -> Nothing
      ownself a = Monad.guard (Foldable.elem a [ActingPermanent.Self, matching Filter.IsSource]) *> Just ()
      host a = Monad.guard (a == matching (Filter.HasAttached Filter.IsSource)) *> Just (ObjectRef.EachMatching Filter.IsHostOfSource)
      damager :: Grammar Noun.Conjunct
      damager =
        let held = Filter.HeldBy Holder.Controller . ControllerRelation.Related
         in Grammar.choice
              [ Grammar.exactly "a source" (Filter.And []),
                Grammar.exactly "a source you control" (held PlayerRelation.You),
                Grammar.exactly "another source you control" (Filter.And [Filter.Not Filter.IsSource, held PlayerRelation.You]),
                Grammar.exactly "a source an opponent controls" (held PlayerRelation.Opponent)
              ]
      -- Each kind of object, and the scope after a verb of it.
      kinds =
        [ (Verb.Itself, Grammar.partial (const (Just ActingPermanent.Self)) ownself (Grammar.word Reference.self), \v _ s -> s {Scope.antecedent = filter (== Target.becameSlot) (Verb.slots v) <> [Target.selfSlot], Scope.befallen = filter (== Target.becameSlot) (Verb.slots v)}),
          (Verb.Attached, Grammar.partial (const (Just (matching (Filter.HasAttached Filter.IsSource)))) host Reference.host, \v _ s -> s {Scope.antecedent = Verb.slots v, Scope.befallen = Verb.slots v}),
          (Verb.Described, Grammar.partial (Just . matching) filterOf (Grammar.choice [Cost.articled Noun.Permanent, included, hosting, Grammar.exactly "your commander" Noun.commander, already]), \v a s -> maybe id (\f -> maybe (described (Verb.slots v) f) (renamed (Verb.slots v)) (boundIn f)) (filterOf a) s),
          (Verb.Damager, Grammar.partial (Just . matching) filterOf damager, \v a s -> (if (filterOf a >>= Maybe.listToMaybe . Noun.conjuncts) == Just (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)) then \x -> x {Scope.person = Just Trigger.damagersController} else id) s {Scope.antecedent = Verb.slots v, Scope.befallen = Verb.slots v, Scope.called = [Text.pack "source"]})
        ]
      one (kind, subject, after) =
        let mine = filter (Foldable.elem kind . Verb.of_) verbs
         in Grammar.MkGrammar
              { Grammar.opens = Grammar.opens subject,
                Grammar.parse = \s t -> do
                  (a, s1, rest) <- Grammar.parse subject s t
                  foldMap (\v -> fmap (\end -> (Verb.make v a, Verb.noted v (after v a s1), end)) (Attempt.strip (Text.toLower (Text.pack (Verb.said v))) rest)) mine,
                Grammar.render = \s c -> do
                  v <- mine
                  a <- foldMap pure (Verb.match v c)
                  Monad.guard (Verb.make v a == c)
                  (t, s1) <- Grammar.render subject s a
                  pure (t <> Text.pack (Verb.said v), Verb.noted v (after v a s1))
              }
   in Grammar.choice (fmap one kinds)

-- | The scope once an event has befallen such a permanent, which each of these
-- slots then holds.
described :: [SlotName.SlotName] -> Noun.Conjunct -> Scope.Scope -> Scope.Scope
described held f s =
  let -- "That player", of a creature an opponent controls.
      theirs slot = Monad.guard (Foldable.elem (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)) (Noun.conjuncts f)) *> Just (PlayerRef.HolderOfBound Holder.Controller Hop.Itself slot)
   in s
        { Scope.antecedent = held,
          Scope.befallen = held,
          Scope.called = generic f,
          Scope.kindred = filter (not . Foldable.null . Noun.callings) (Noun.conjuncts f),
          Scope.whom = Maybe.listToMaybe held >>= theirs,
          Scope.much = Monad.mplus (Maybe.listToMaybe held >>= bearing f) (Scope.much s),
          -- "That player", of a creature enchanted player controls.
          Scope.person = if Foldable.elem (Filter.HeldBy Holder.Controller (ControllerRelation.NamedBySource SourcePlayer.Enchanted)) (Noun.conjuncts f) then Just Trigger.thatPlayer else Scope.person s
        }

-- | 'described', after a grammar for the description.
describing :: [SlotName.SlotName] -> Grammar Noun.Conjunct -> Grammar Noun.Conjunct
describing held = Reference.noting (described held)

-- | A verb of a trigger that holds its object as a filter.
filtering :: String -> [Verb.Actor] -> [SlotName.SlotName] -> (Scope.Scope -> Scope.Scope) -> (Noun.Conjunct -> TriggerCondition.TriggerCondition) -> (TriggerCondition.TriggerCondition -> Maybe Noun.Conjunct) -> Verb.Verb
filtering words_ kinds held note build find =
  let filterOf a = case a of
        ActingPermanent.Self -> Filter.IsSource
        ActingPermanent.Matching f -> f
      actorOf f = if f == Filter.IsSource then ActingPermanent.Self else ActingPermanent.Matching f
   in Verb.MkVerb {Verb.said = words_, Verb.of_ = kinds, Verb.slots = held, Verb.noted = note, Verb.make = build . filterOf, Verb.match = fmap actorOf . find}

-- | A verb that says more of its object, as a last conjunct.
narrowed :: String -> [Verb.Actor] -> Noun.Conjunct -> Verb.Verb -> Verb.Verb
narrowed words_ kinds extra v =
  let conjoin a = case a of
        ActingPermanent.Self -> ActingPermanent.Matching (Filter.And [Filter.IsSource, extra])
        ActingPermanent.Matching f -> ActingPermanent.Matching (Noun.conjunction (Noun.conjuncts f <> [extra]))
      apart a = case a of
        ActingPermanent.Matching f | Foldable.elem extra (Noun.conjuncts f) -> Just (case Noun.conjunction (List.delete extra (Noun.conjuncts f)) of Filter.IsSource -> ActingPermanent.Self; g -> ActingPermanent.Matching g)
        _ -> Nothing
   in v {Verb.said = words_, Verb.of_ = kinds, Verb.make = Verb.make v . conjoin, Verb.match = Verb.match v Monad.>=> apart}

-- | A declaration of attackers, which are "those creatures" after it and "that
-- many" how many.
massing :: Grammar a -> Grammar a
massing = noting (\s -> s {Scope.antecedent = [Trigger.attackingCreatures], Scope.befallen = [], Scope.plural = True, Scope.much = Just (Quantity.BoundCount Trigger.attackingCreatures)})

-- | A declaration of so many attackers or more, each of a description (CR
-- 508.3d).
attackersOf :: PlayerRelation.PlayerRelation -> Batching.Batching -> Integer -> Noun.Conjunct -> TriggerCondition.TriggerCondition
attackersOf relation batching least f =
  TriggerCondition.Attacks
    ( AttackTrigger.Declaration
        DeclarationTrigger.MkDeclarationTrigger
          { DeclarationTrigger.player = relation,
            DeclarationTrigger.attackers = Just AttackCount.MkAttackCount {AttackCount.measure = AttackMeasure.Creatures, AttackCount.floor = Integer.toNaturalSaturating least, AttackCount.filter = f},
            DeclarationTrigger.frequency = TriggerFrequency.EveryTime,
            DeclarationTrigger.while = Nothing,
            DeclarationTrigger.batching = batching
          }
    )
