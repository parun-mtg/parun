{-# LANGUAGE Safe #-}

-- | What an event is said to befall, and the event built of it
module Parun.Oracle.Syntax.Subject where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Befalling as Befalling
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.AttachmentEnd as AttachmentEnd
import qualified Parun.Types.AttachmentTrigger as AttachmentTrigger
import qualified Parun.Types.AttackCompany as AttackCompany
import qualified Parun.Types.AttackCount as AttackCount
import qualified Parun.Types.AttackTrigger as AttackTrigger
import qualified Parun.Types.AttackedTrigger as AttackedTrigger
import qualified Parun.Types.AttackerTrigger as AttackerTrigger
import qualified Parun.Types.BecomesTapState as BecomesTapState
import qualified Parun.Types.BlockCount as BlockCount
import qualified Parun.Types.BlockTrigger as BlockTrigger
import qualified Parun.Types.CausedBy as CausedBy
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CounterHolder as CounterHolder
import qualified Parun.Types.CounterTrigger as CounterTrigger
import qualified Parun.Types.CrewRole as CrewRole
import qualified Parun.Types.CrewerTrigger as CrewerTrigger
import qualified Parun.Types.DamageRecipient as DamageRecipient
import qualified Parun.Types.DamageTrigger as DamageTrigger
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.DeclarationTrigger as DeclarationTrigger
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.ExploitTrigger as ExploitTrigger
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavesZoneTrigger as LeavesZoneTrigger
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentActsTrigger as PermanentActsTrigger
import qualified Parun.Types.PermanentBecomesDesignated as PermanentBecomesDesignated
import qualified Parun.Types.PermanentIsDealtDamage as PermanentIsDealtDamage
import qualified Parun.Types.PermanentsDealDamageToPlayer as PermanentsDealDamageToPlayer
import qualified Parun.Types.PlayerActsOn as PlayerActsOn
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlaysLand as PlaysLand
import qualified Parun.Types.PutIntoZoneTrigger as PutIntoZoneTrigger
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SacrificeTrigger as SacrificeTrigger
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.TransformTrigger as TransformTrigger
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.TurnedFaceUpTrigger as TurnedFaceUpTrigger
import qualified Parun.Types.UnblockedTrigger as UnblockedTrigger
import qualified Parun.Types.Zone as Zone

type Grammar = Reference.Grammar

-- | The filters an event holds, in any of its places.
filters :: TriggerCondition.TriggerCondition -> [Noun.Conjunct]
filters c =
  let acting a = case a of
        ActingPermanent.Self -> []
        ActingPermanent.Matching f -> [f]
      leaving p = case p of
        LeavingPermanent.Matching f -> [f]
        LeavingPermanent.Bound slot -> [Filter.IsBound slot]
        _ -> []
      counted n = case n of
        BlockCount.Once -> []
        BlockCount.EachCreature f -> [f]
        BlockCount.AtLeast _ f -> [f]
      harmed r = case r of
        DamageRecipient.Permanent _ f -> [f]
        DamageRecipient.Player _ -> []
   in case c of
        TriggerCondition.AnyOf cs -> Foldable.concatMap filters cs
        TriggerCondition.CausedBy t -> filters (CausedBy.condition t)
        TriggerCondition.Enters t -> acting (EntersTrigger.permanent t)
        TriggerCondition.Leaves t -> leaving (LeavesTrigger.permanent t)
        TriggerCondition.LeavesZone t -> acting (LeavesZoneTrigger.card t)
        TriggerCondition.PutIntoZone t -> acting (PutIntoZoneTrigger.card t)
        TriggerCondition.Attacks t -> case t of
          AttackTrigger.Attacker a ->
            AttackerTrigger.creature a : case AttackerTrigger.company a of
              AttackCompany.WithAnother f -> [f]
              _ -> []
          AttackTrigger.Attacked a -> foldMap (pure . AttackCount.filter) (AttackedTrigger.attackers a)
          AttackTrigger.Declaration a -> foldMap (pure . AttackCount.filter) (DeclarationTrigger.attackers a)
          AttackTrigger.Banded a -> [AttackCount.filter a]
          AttackTrigger.Unblocked a -> [UnblockedTrigger.creature a]
        TriggerCondition.Blocks t -> BlockTrigger.creature t : counted (BlockTrigger.count t)
        TriggerCondition.DealsDamage t -> acting (DamageTrigger.actor t) <> Foldable.concatMap harmed (Set.toList (DamageTrigger.recipients t))
        TriggerCondition.IsDealtDamage t -> acting (DealtDamage.recipient (PermanentIsDealtDamage.dealt t))
        TriggerCondition.PermanentsDealDamageToPlayer t -> [PermanentsDealDamageToPlayer.filter t]
        TriggerCondition.BecomesTapState t -> acting (BecomesTapState.actor t)
        TriggerCondition.CountersChange t -> case CounterTrigger.holder t of
          CounterHolder.Permanent f _ -> [f]
          CounterHolder.Self -> []
        TriggerCondition.Transforms t -> acting (TransformTrigger.permanent t)
        TriggerCondition.PermanentBecomesDesignated t -> [PermanentBecomesDesignated.filter t]
        TriggerCondition.PermanentActs t -> acting (PermanentActed.permanent (PermanentActsTrigger.acted t))
        TriggerCondition.SpellCast t -> acting (SpellCast.spell t)
        TriggerCondition.PlayerPlaysLand t -> [PlaysLand.filter t]
        TriggerCondition.AbilityActivated f -> f : Maybe.mapMaybe (\g -> case g of Filter.FromSource h -> Just h; _ -> Nothing) (Noun.conjuncts f)
        TriggerCondition.AttachmentChanges t ->
          AttachmentTrigger.other t : case AttachmentTrigger.end t of
            AttachmentEnd.Neither f -> [f]
            _ -> []
        TriggerCondition.Exploits t -> ExploitTrigger.exploited t : acting (ExploitTrigger.exploiter t)
        TriggerCondition.Crews (CrewRole.Enlister f) -> [f]
        TriggerCondition.Crews (CrewRole.Crewer t) -> acting (CrewerTrigger.crewer t)
        TriggerCondition.TurnedFaceUp t -> acting (TurnedFaceUpTrigger.permanent t)
        TriggerCondition.PermanentSacrificed t -> [PlayerActsOn.filter (SacrificeTrigger.acts t)]
        TriggerCondition.SelfPreventsDamage f -> [f]
        _ -> []

-- | An event holding a description somewhere, with more in it that the words
-- after the description or card data alone say.
shaped :: [Noun.Conjunct] -> (Noun.Conjunct -> TriggerCondition.TriggerCondition) -> Grammar Noun.Conjunct -> Grammar TriggerCondition.TriggerCondition
shaped extra make =
  let apart f = let fs = Noun.conjuncts f in Monad.guard (Foldable.all (\g -> Foldable.elem g fs) extra) *> Just (Noun.conjunction (fs List.\\ extra))
      found c f = Monad.guard (make f == c) *> apart f
   in Grammar.partial (\f -> Just (make (Noun.conjunction (Noun.conjuncts f <> extra)))) (\c -> Maybe.listToMaybe (Maybe.mapMaybe (found c) (filters c >>= among)))

-- | A description, and each of those it is any of.
among :: Noun.Conjunct -> [Noun.Conjunct]
among f =
  f : case f of
    Filter.Or fs -> fs
    _ -> []

-- | An event of two descriptions.
paired :: (Noun.Conjunct -> Noun.Conjunct -> TriggerCondition.TriggerCondition) -> Grammar (Noun.Conjunct, Noun.Conjunct) -> Grammar TriggerCondition.TriggerCondition
paired make = Grammar.partial (Just . uncurry make) (\c -> Foldable.find (\(f, g) -> make f g == c) ((,) <$> filters c <*> filters c))

one, many :: Grammar Noun.Conjunct
one = Grammar.choice [Cost.articled Noun.Permanent, Befalling.included]
many = Grammar.before "one or more " several

several :: Grammar Noun.Conjunct
several = Noun.filtered (Grammar.choice [Grammar.before "other " (Reference.other plural), plural])

plural :: Grammar [Noun.Conjunct]
plural = Noun.phrase Noun.Permanent Oracle.Filter.Plural

-- | "Equipped creature", as a filter.
hosted :: Grammar Noun.Conjunct
hosted = Grammar.partial (const (Just host)) (\f -> Monad.guard (f == host) *> Just (ObjectRef.EachMatching Filter.IsHostOfSource)) Reference.host

host :: Noun.Conjunct
host = Filter.HasAttached Filter.IsSource

yours, theirs, owned, battlefield :: Noun.Conjunct
yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
theirs = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)
owned = Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)
battlefield = Filter.IsInZone Zone.Battlefield

-- | "~ or a legendary creature you control", the source or one described.
alongside :: Grammar Noun.Conjunct
alongside =
  Grammar.partial
    (\f -> Just (Filter.Or [Filter.IsSource, f]))
    (\f -> case f of Filter.Or [Filter.IsSource, g] -> Just g; _ -> Nothing)
    (Grammar.before (Reference.self <> " or ") (Grammar.admitting (const (Foldable.notElem (Filter.Not Filter.IsSource) . Noun.conjuncts)) (Cost.articled Noun.Permanent)))

-- | Words after "a" or "an", which agrees with the sound after it.
articled :: Grammar a -> Grammar a
articled g =
  Grammar.MkGrammar
    { Grammar.opens = Grammar.starting ["a "],
      Grammar.parse = \s t -> foldMap (\a -> Attempt.strip (Text.pack a) t) ["an ", "a "] >>= Grammar.parse g s,
      Grammar.render = \s a -> fmap (\(t, after) -> (Prose.article t <> Text.pack " " <> t, after)) (Grammar.render g s a)
    }

-- | Nothing is "it" after it.
nothing :: Grammar a -> Grammar a
nothing = Befalling.noting (\s -> s {Scope.antecedent = [], Scope.befallen = []})

-- | "That many" is how many it befell.
numbering :: Grammar a -> Grammar a
numbering = Befalling.noting (\s -> s {Scope.much = Just (Quantity.BoundCount Target.becameSlot), Scope.antecedent = [], Scope.befallen = []})

everyTurn :: TurnScope.TurnScope
everyTurn = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)

-- | What a player so related to you is called, and whether they are "that
-- player" after.
players :: [(String, PlayerRelation.PlayerRelation)]
players = [("a player", PlayerRelation.AnyPlayer), ("an opponent", PlayerRelation.Opponent), ("another player", PlayerRelation.AnotherPlayer)]

least :: Quantity.Quantity -> Integer -> Condition.Condition
least q n = Condition.Compares (Compares.MkCompares q Comparison.AtLeast (Quantity.Literal n))
