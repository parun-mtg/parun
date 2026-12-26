{-# LANGUAGE Safe #-}

-- Trigger conditions (CR 603.1): "When ~ enters", "At the beginning of your
-- upkeep", "Whenever you cast a noncreature spell".
module Parun.Oracle.Syntax.Trigger where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Reflexive as Reflexive
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Time as Time
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.AttackTrigger as AttackTrigger
import qualified Parun.Types.AttackerTrigger as AttackerTrigger
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.BecomesTapState as BecomesTapState
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.BlockCount as BlockCount
import qualified Parun.Types.BlockRole as BlockRole
import qualified Parun.Types.BlockTrigger as BlockTrigger
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ClassLevel as ClassLevel
import qualified Parun.Types.CoinFlipTrigger as CoinFlipTrigger
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Count as Count
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamageRecipient as DamageRecipient
import qualified Parun.Types.DamageTrigger as DamageTrigger
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.DeclarationTrigger as DeclarationTrigger
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.DiscardSubject as DiscardSubject
import qualified Parun.Types.DiscardTrigger as DiscardTrigger
import qualified Parun.Types.DiscardWay as DiscardWay
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FlipOutcome as FlipOutcome
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavesZoneTrigger as LeavesZoneTrigger
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LifeTrigger as LifeTrigger
import qualified Parun.Types.MillTrigger as MillTrigger
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PairwiseFrame as PairwiseFrame
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PermanentActsTrigger as PermanentActsTrigger
import qualified Parun.Types.PermanentBecomesDesignated as PermanentBecomesDesignated
import qualified Parun.Types.PermanentIsDealtDamage as PermanentIsDealtDamage
import qualified Parun.Types.PermanentsDealDamageToPlayer as PermanentsDealDamageToPlayer
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlanarDieFace as PlanarDieFace
import qualified Parun.Types.PlanarDieTrigger as PlanarDieTrigger
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerActsOn as PlayerActsOn
import qualified Parun.Types.PlayerActsTrigger as PlayerActsTrigger
import qualified Parun.Types.PlayerDrawsNthCard as PlayerDrawsNthCard
import qualified Parun.Types.PlayerIsDealtDamage as PlayerIsDealtDamage
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RollKind as RollKind
import qualified Parun.Types.RollReading as RollReading
import qualified Parun.Types.RollTrigger as RollTrigger
import qualified Parun.Types.RolledNumber as RolledNumber
import qualified Parun.Types.SacrificeTrigger as SacrificeTrigger
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourcePlayer as SourcePlayer
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.StateTrigger as StateTrigger
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.TurnedFaceUpTrigger as TurnedFaceUpTrigger
import qualified Parun.Types.UnblockedTrigger as UnblockedTrigger
import qualified Parun.Types.Zone as Zone

type Grammar = Reference.Grammar

-- | A trigger condition with its "when", "whenever" or "at", up to the comma.
condition :: Grammar TriggerCondition.TriggerCondition
condition =
  Grammar.choice
    [ opening "When " "Whenever " once,
      opening "Whenever " "When " recurring,
      Grammar.before "At the beginning of " step,
      Grammar.exactly "At end of combat" Time.endOfCombat,
      Grammar.before "When " lacking,
      exerting,
      befalling (noting (\s -> s {Scope.befallen = [Target.hostSlot]}) (Grammar.before "At the beginning of " hosted))
    ]

-- | "You control no Islands": a state (CR 603.8).
lacking :: Grammar TriggerCondition.TriggerCondition
lacking =
  let yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
      none f = TriggerCondition.StateIs (StateTrigger.ofSelf (Condition.Compares (Compares.MkCompares (Quantity.Count Count.MkCount {Count.scope = Scope.Type.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer)), Count.filter = Noun.conjunction (Noun.conjuncts f <> [yours]), Count.aggregation = Aggregation.Members}) Comparison.Exactly (Quantity.Literal 0))))
      match c = case c of
        TriggerCondition.StateIs t | Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) <- StateTrigger.condition t -> Just (Noun.conjunction (List.delete yours (Noun.conjuncts (Count.filter n))))
        _ -> Nothing
   in Grammar.embed none match (Grammar.before "you control no " (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)))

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
   in noting (\s -> s {Scope.departed = Just slot, Scope.whom = fmap moved (Scope.whom s)})

-- | A condition befalling a player, whom "that player" names after it.
befalling :: Grammar a -> Grammar a
befalling = noting (\s -> s {Scope.person = Just Trigger.thatPlayer})

-- | An attack, after which "defending player" is whom it was on (CR 508.5).
attacking :: Grammar a -> Grammar a
attacking = noting (\s -> s {Scope.defending = Just Trigger.thatPlayer})

-- | The opening of a permanent's own ability.
speaking :: Grammar a -> Grammar a
speaking g =
  let opened s = s {Scope.permanent = True}
   in g {Grammar.parse = Grammar.parse g . opened, Grammar.render = Grammar.render g . opened}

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

-- | An event that can befall the source once: entering, leaving, being cast.
once :: Grammar TriggerCondition.TriggerCondition
once =
  let left verb = departing Target.selfSlot . about [Target.becameSlot, Target.selfSlot] . Grammar.exactly (Reference.self <> " " <> verb) . TriggerCondition.Leaves
      dying = LeavesTrigger.dies LeavingPermanent.Self
      turnedUp verb rest = Grammar.exactly ("you " <> verb <> Reference.self <> rest) (TriggerCondition.TurnedUpOffDeck ActingPermanent.Self)
      -- Any permanent "dies" (CR 700.4), but of a source's own death Oracle
      -- text says so only for a creature or a Vehicle.
      said wanted g = g {Grammar.render = \s a -> Monad.guard (Foldable.any (\f -> Set.member f (Scope.kinds s)) [Filter.HasCardType CardType.Creature, Filter.HasSubtype Subtype.Vehicle] == wanted) *> Grammar.render g s a}
   in Grammar.choice
        [ own "enters" enters,
          Grammar.heard (own "enter" enters),
          said True (left "dies" dying),
          said False (left "is put into a graveyard from the battlefield" dying),
          left "leaves the battlefield" LeavesTrigger.defaultValue,
          own "becomes monstrous" (TriggerCondition.PermanentBecomesDesignated (PermanentBecomesDesignated.MkPermanentBecomesDesignated Designation.Monstrous Filter.IsSource)),
          -- CR 717.2b.
          about [Target.selfSlot] $ Grammar.embed (TriggerCondition.SelfBecomesClassLevel . ClassLevel.MkClassLevel . Integer.toNaturalSaturating) (\c -> case c of TriggerCondition.SelfBecomesClassLevel n -> Just (toInteger (ClassLevel.unwrap n)); _ -> Nothing) (Grammar.before (Reference.self <> " becomes level ") Grammar.digits),
          own "is turned face up" (TriggerCondition.TurnedFaceUp TurnedFaceUpTrigger.defaultValue),
          about [Target.selfSlot] $ Grammar.exactly ("you cycle " <> Reference.self) (TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger DiscardSubject.Self DiscardWay.Cycled Batching.EachOccurrence TriggerFrequency.EveryTime)),
          about [Target.selfSlot] $ Grammar.exactly ("you cast " <> Reference.self) (TriggerCondition.SpellCast SpellCast.self),
          -- CR 904.9, CR 701.31d, CR 312.5.
          turnedUp "set " " in motion",
          turnedUp "planeswalk to " "",
          turnedUp "encounter " "",
          Grammar.exactly ("you planeswalk away from " <> Reference.self) TriggerCondition.SelfPlaneswalkedAwayFrom
        ]

enters :: TriggerCondition.TriggerCondition
enters = TriggerCondition.Enters EntersTrigger.defaultValue

-- | An event that can recur.
recurring :: Grammar TriggerCondition.TriggerCondition
recurring =
  let attacks = TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue)
      blocking role = TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger role Filter.IsSource BlockCount.Once PairwiseFrame.Source Batching.EachOccurrence Nothing)
      fighting role f = TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger role Filter.IsSource (BlockCount.EachCreature f) PairwiseFrame.Source Batching.EachOccurrence Nothing)
      fought c = case c of
        TriggerCondition.Blocks t | BlockCount.EachCreature f <- BlockTrigger.count t -> Just f
        _ -> Nothing
      -- "That creature" is the other one, and "it" is taken for the source.
      against role other verb =
        noting (\s -> s {Scope.antecedent = [Target.selfSlot], Scope.joint = [other]}) $
          Grammar.embed (fighting role) fought (Grammar.before (Reference.self <> verb) (Cost.articled Noun.Permanent))
      life direction who = TriggerCondition.LifeChanges (LifeTrigger.MkLifeTrigger direction who (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) Batching.EachOccurrence TriggerFrequency.EveryTime Nothing Nothing Nothing)
      -- Of one that entered, whoever controls it now (CR 603.2).
      under = noting (\s -> if Maybe.isJust (Scope.whom s) then s {Scope.whom = Nothing, Scope.person = Just Trigger.thatPlayer} else s)
      -- The same as two events, the source's own and any other's.
      apart verb event make match =
        Reference.laxly . about [Target.becameSlot] $
          Grammar.embed
            (\f -> TriggerCondition.AnyOf [event, make (Noun.conjunction (Filter.Not Filter.IsSource : Noun.conjuncts f))])
            ( \c -> case c of
                TriggerCondition.AnyOf [_, t] -> fmap (Noun.conjunction . List.delete (Filter.Not Filter.IsSource) . Noun.conjuncts) (match t)
                _ -> Nothing
            )
            (Grammar.after another (" " <> verb))
      entering = (TriggerCondition.Enters . EntersTrigger.matching, \c -> case c of TriggerCondition.Enters t | ActingPermanent.Matching f <- EntersTrigger.permanent t -> Just f; _ -> Nothing)
      -- A "face-down" permanent is face up once the event is looked at.
      turning = (TriggerCondition.TurnedFaceUp . TurnedFaceUpTrigger.matching . Noun.conjunction . List.delete Filter.IsFaceDown . Noun.conjuncts, \c -> case c of TriggerCondition.TurnedFaceUp t | ActingPermanent.Matching f <- TurnedFaceUpTrigger.permanent t, t == TurnedFaceUpTrigger.matching f -> Just f; _ -> Nothing)
      dying = (TriggerCondition.Leaves . LeavesTrigger.dies . LeavingPermanent.Matching, \c -> case c of TriggerCondition.Leaves t | LeavingPermanent.Matching f <- LeavesTrigger.permanent t -> Just f; _ -> Nothing)
      leaving = (\f -> TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.permanent = LeavingPermanent.Matching f}, snd dying)
   in Grammar.choice
        [ attacking (own "attacks" attacks),
          attacking (own "attacks and isn't blocked" (TriggerCondition.Attacks (AttackTrigger.Unblocked UnblockedTrigger.defaultValue))),
          attacking . about [Trigger.attackingCreature] $
            Grammar.embed
              (\f -> TriggerCondition.Attacks (AttackTrigger.Unblocked UnblockedTrigger.defaultValue {UnblockedTrigger.creature = f}))
              (\c -> case c of TriggerCondition.Attacks (AttackTrigger.Unblocked t) -> Just (UnblockedTrigger.creature t); _ -> Nothing)
              (Grammar.after (Cost.articled Noun.Permanent) " attacks and isn't blocked"),
          against BlockRole.Blocker Trigger.thatAttacker " blocks ",
          against BlockRole.Attacker Trigger.thatBlocker " becomes blocked by ",
          noting (\s -> s {Scope.antecedent = [Target.selfSlot], Scope.joint = [Trigger.thatAttacker, Trigger.thatBlocker]}) $
            Grammar.embed
              (\f -> TriggerCondition.AnyOf [fighting BlockRole.Blocker f, fighting BlockRole.Attacker f])
              (\c -> case c of TriggerCondition.AnyOf [a, _] -> fought a; _ -> Nothing)
              (Grammar.before (Reference.self <> " blocks or becomes blocked by ") (Cost.articled Noun.Permanent)),
          attacking (own "blocks or becomes blocked" (TriggerCondition.AnyOf [blocking BlockRole.Blocker, blocking BlockRole.Attacker])),
          Grammar.exactly "chaos ensues" TriggerCondition.ChaosEnsues,
          -- CR 705.2.
          Grammar.exactly "you win a coin flip" (TriggerCondition.FlipsCoin (CoinFlipTrigger.MkCoinFlipTrigger PlayerRelation.You FlipOutcome.Won)),
          Grammar.exactly "you lose a coin flip" (TriggerCondition.FlipsCoin (CoinFlipTrigger.MkCoinFlipTrigger PlayerRelation.You FlipOutcome.Lost)),
          Grammar.exactly "a player wins a coin flip" (TriggerCondition.FlipsCoin (CoinFlipTrigger.MkCoinFlipTrigger PlayerRelation.AnyPlayer FlipOutcome.Won)),
          -- CR 706.1, "the result" being the total of them.
          noting (\s -> s {Scope.chance = Just (Scope.Die rollTotal)}) (Grammar.exactly "you roll one or more dice" (TriggerCondition.PlayerActs (PlayerActsTrigger.MkPlayerActsTrigger (PlayerActed.MkPlayerActed PlayerAction.RollDice PlayerRelation.You ()) TriggerFrequency.EveryTime))),
          -- CR 706.2.
          Grammar.embed
            (\((comparison, n), reading) -> TriggerCondition.PlayerRollsResult RollTrigger.MkRollTrigger {RollTrigger.roller = PlayerRelation.You, RollTrigger.comparison = comparison, RollTrigger.result = RolledNumber.Stated (Integer.toNaturalSaturating n), RollTrigger.roll = RollKind.AnyRoll, RollTrigger.reading = reading})
            (\c -> case c of TriggerCondition.PlayerRollsResult t | RolledNumber.Stated n <- RollTrigger.result t -> Just ((RollTrigger.comparison t, toInteger n), RollTrigger.reading t); _ -> Nothing)
            rolling,
          Grammar.exactly "you roll the planar die" (TriggerCondition.PlayerRollsPlanarDie (PlanarDieTrigger.MkPlanarDieTrigger PlayerRelation.You Nothing)),
          Grammar.exactly "you roll a blank on the planar die" (TriggerCondition.PlayerRollsPlanarDie (PlanarDieTrigger.MkPlanarDieTrigger PlayerRelation.You (Just PlanarDieFace.Blank))),
          befalling . about [Trigger.combatDamager] $
            Grammar.embed
              (\f -> TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger (ActingPermanent.Matching (Noun.conjunction (Noun.conjuncts f <> [Filter.IsInZone Zone.Battlefield]))) Nothing (Set.singleton (DamageRecipient.Player (PlayerRef.Relative PlayerRelation.AnyPlayer))) Comparison.AtLeast 0 False TriggerFrequency.FirstTimeEachTurn Batching.EachOccurrence))
              (\c -> case c of TriggerCondition.DealsDamage t | ActingPermanent.Matching f <- DamageTrigger.actor t -> Just (Noun.conjunction (List.delete (Filter.IsInZone Zone.Battlefield) (Noun.conjuncts f))); _ -> Nothing)
              (Grammar.after (Cost.articled Noun.Permanent) " deals damage to one or more players for the first time each turn"),
          befalling (Grammar.before "a player mills " (milled (Just PlayerRelation.AnyPlayer))),
          befalling (Grammar.before "an opponent mills " (milled (Just PlayerRelation.Opponent))),
          Grammar.after (milled Nothing) " are milled",
          befalling (Grammar.before "a player casts " (castBy (ControllerRelation.Related PlayerRelation.AnyPlayer))),
          befalling (Grammar.before "an opponent casts " (castBy (ControllerRelation.Related PlayerRelation.Opponent))),
          befalling (Noun.having (Set.member Scope.Player) (Grammar.before "the chosen player casts " (castBy (ControllerRelation.NamedBySource SourcePlayer.Chosen)))),
          own "blocks" (blocking BlockRole.Blocker),
          own "attacks or blocks" (TriggerCondition.AnyOf [attacks, blocking BlockRole.Blocker]),
          own "enters or attacks" (TriggerCondition.AnyOf [enters, attacks]),
          attacking (own "becomes blocked" (blocking BlockRole.Attacker)),
          attacking $
            permanent
              Trigger.attackingCreature
              "becomes blocked"
              (\f -> TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Attacker f BlockCount.Once PairwiseFrame.Source Batching.EachOccurrence Nothing))
              (\c -> case c of TriggerCondition.Blocks t | BlockTrigger.count t == BlockCount.Once -> Just (BlockTrigger.creature t); _ -> Nothing),
          own "enters or deals combat damage to a player" (TriggerCondition.AnyOf [enters, deals ActingPermanent.Self (Just DamageKind.Combat) (Set.singleton (DamageRecipient.Player (PlayerRef.Relative PlayerRelation.AnyPlayer)))]),
          damaging,
          suffering,
          amounting (Grammar.exactly "you gain life" (life LifeDirection.Gained PlayerRelation.You)),
          amounting (Grammar.exactly "you lose life" (life LifeDirection.Lost PlayerRelation.You)),
          amounting (befalling (Grammar.exactly "an opponent gains life" (life LifeDirection.Gained PlayerRelation.Opponent))),
          amounting (befalling (Grammar.exactly "an opponent loses life" (life LifeDirection.Lost PlayerRelation.Opponent))),
          Grammar.exactly "you attack" (TriggerCondition.Attacks (AttackTrigger.Declaration (DeclarationTrigger.MkDeclarationTrigger PlayerRelation.You Nothing TriggerFrequency.EveryTime Nothing Batching.EachOccurrence))),
          under (uncurry (permanent Target.becameSlot "enters") entering),
          uncurry (apart "enters" enters) entering,
          uncurry (permanent Target.becameSlot "is turned face up") turning,
          departing Trigger.departedPermanent $ uncurry (permanent Target.becameSlot "dies") (fmap (\match c -> Monad.mfilter aboutCreatures (match c)) dying),
          departing Trigger.departedPermanent $ uncurry (apart "dies" (TriggerCondition.Leaves (LeavesTrigger.dies LeavingPermanent.Self))) dying,
          departing Trigger.departedPermanent $ uncurry (permanent Target.becameSlot "is put into a graveyard from the battlefield") dying,
          permanent
            Trigger.attackingCreature
            "attacks"
            (\f -> TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue {AttackerTrigger.creature = f}))
            (\c -> case c of TriggerCondition.Attacks (AttackTrigger.Attacker t) -> Just (AttackerTrigger.creature t); _ -> Nothing),
          Grammar.before "you cast " (castBy (ControllerRelation.Related PlayerRelation.You)),
          Grammar.before "you cast your " (castNth (ControllerRelation.Related PlayerRelation.You)),
          befalling (Grammar.before "an opponent casts their " (castNth (ControllerRelation.Related PlayerRelation.Opponent))),
          befalling (Grammar.before "a player casts their " (castNth (ControllerRelation.Related PlayerRelation.AnyPlayer))),
          draws "you draw" "your" PlayerRelation.You,
          befalling (draws "an opponent draws" "their" PlayerRelation.Opponent),
          befalling (draws "a player draws" "their" PlayerRelation.AnyPlayer),
          sacrificed "you sacrifice " PlayerRelation.You,
          befalling (sacrificed "an opponent sacrifices " PlayerRelation.Opponent),
          befalling (sacrificed "a player sacrifices " PlayerRelation.AnyPlayer),
          massed,
          discarded "you discard " PlayerRelation.You,
          befalling (discarded "an opponent discards " PlayerRelation.Opponent),
          befalling (discarded "a player discards " PlayerRelation.AnyPlayer),
          turned "becomes tapped" TapState.Tapped,
          turned "becomes untapped" TapState.Untapped,
          exhumed,
          -- The card is what "it" is, and the source is attached to nothing now.
          noting (\s -> s {Scope.host = []}) (departing Trigger.departedPermanent (about [Target.becameSlot] (attached "dies" (\p -> TriggerCondition.Leaves (LeavesTrigger.dies (case p of ActingPermanent.Matching f -> LeavingPermanent.Matching f; _ -> LeavingPermanent.Self)))))),
          departing Trigger.departedPermanent $ uncurry (permanent Target.becameSlot "leaves the battlefield") leaving,
          departing Trigger.departedPermanent $ uncurry (apart "leaves the battlefield" (TriggerCondition.Leaves LeavesTrigger.defaultValue)) leaving,
          about [Target.becameSlot, Target.selfSlot] (Grammar.exactly (Reference.self <> " enters or dies") (TriggerCondition.AnyOf [enters, TriggerCondition.Leaves (LeavesTrigger.dies LeavingPermanent.Self)])),
          about [Target.becameSlot, Target.selfSlot] (Grammar.exactly (Reference.self <> " enters or leaves the battlefield") (TriggerCondition.AnyOf [enters, TriggerCondition.Leaves LeavesTrigger.defaultValue]))
        ]

-- | "~ or another creature".
another :: Grammar Noun.Conjunct
another = Noun.filtered (Grammar.before (Reference.self <> " or another ") (Noun.phrase Noun.Permanent Oracle.Filter.Singular))

-- | "~ or equipped creature", the source or what it is attached to.
hosting :: Grammar Noun.Conjunct
hosting =
  let either' = Filter.Or [Filter.IsSource, Filter.HasAttached Filter.IsSource]
   in Grammar.partial (const (Just either')) (\f -> Monad.guard (f == either') *> Just (ObjectRef.EachMatching Filter.IsHostOfSource)) (Grammar.before (Reference.self <> " or ") Reference.host)

-- | An event befalling a permanent of a description, which "it" names after it.
permanent :: SlotName.SlotName -> String -> (Noun.Conjunct -> TriggerCondition.TriggerCondition) -> (TriggerCondition.TriggerCondition -> Maybe Noun.Conjunct) -> Grammar TriggerCondition.TriggerCondition
permanent slot verb make match =
  let -- "That player", of a creature an opponent controls.
      theirs fs = Monad.guard (Foldable.elem (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)) fs) *> Just (PlayerRef.HolderOfBound Holder.Controller Hop.Itself slot)
      -- The source is named whatever it is by then (CR 700.7).
      included =
        Grammar.partial
          (\f -> Just (Filter.Or [Filter.IsSource, f]))
          (\f -> case f of Filter.Or [Filter.IsSource, g] -> Just g; _ -> Nothing)
          another
   in Reference.noting (\c s -> s {Scope.called = foldMap nounsOf (match c), Scope.kindred = filter (not . Foldable.null . nounsOf) (foldMap Noun.conjuncts (match c)), Scope.whom = theirs (foldMap Noun.conjuncts (match c))})
        . about [slot]
        $ Grammar.embed make match (Grammar.after (Grammar.choice [Cost.articled Noun.Permanent, included, hosting]) (" " <> verb))

-- | An event in an amount, which "that much" is after it.
amounting :: Grammar a -> Grammar a
amounting = noting (\s -> s {Scope.much = Just (Quantity.InSlot Target.thatMuchSlot)})

deals :: ActingPermanent.ActingPermanent -> Maybe DamageKind.DamageKind -> Set.Set (DamageRecipient.DamageRecipient Keyword.Keyword) -> TriggerCondition.TriggerCondition
deals actor kind recipients = TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger actor kind recipients Comparison.AtLeast 0 False TriggerFrequency.EveryTime Batching.EachOccurrence)

-- | What the source is attached to, as an event names it.
attached :: String -> (ActingPermanent.ActingPermanent -> TriggerCondition.TriggerCondition) -> Grammar TriggerCondition.TriggerCondition
attached verb make =
  let c = make (ActingPermanent.Matching (Filter.HasAttached Filter.IsSource))
   in Grammar.partial (const (Just c)) (\x -> Monad.guard (x == c) *> Just (ObjectRef.EachMatching Filter.IsHostOfSource)) (Grammar.after Reference.host (" " <> verb))

-- | "~ deals combat damage to a player", "equipped creature deals damage"
-- (CR 120).
damaging :: Grammar TriggerCondition.TriggerCondition
damaging =
  let players = DamageRecipient.Player . PlayerRef.Relative
      permanents t = DamageRecipient.Permanent t (Filter.And [])
      -- Whom "that player" is, or that "that creature" is the one dealt damage.
      person = noting (\s -> s {Scope.person = Just Trigger.thatPlayer, Scope.whom = Nothing})
      victim = noting (\s -> s {Scope.antecedent = [], Scope.befallen = [Target.becameSlot], Scope.called = [], Scope.whom = Nothing})
      recipients =
        [ (" to a player", [players PlayerRelation.AnyPlayer], person),
          (" to an opponent", [players PlayerRelation.Opponent], person),
          (" to a player or planeswalker", [players PlayerRelation.AnyPlayer, permanents CardType.Planeswalker], id),
          (" to a player or battle", [players PlayerRelation.AnyPlayer, permanents CardType.Battle], id),
          (" to a creature", [permanents CardType.Creature], victim),
          ("", [], id)
        ]
      each (literal, whom, noted) (word, kind) =
        let verb = "deals " <> word <> literal
            event actor = deals actor kind (Set.fromList whom)
            -- Only what is on the battlefield deals combat damage (CR 510.1).
            matching = Monad.guard (kind == Just DamageKind.Combat) *> [permanent Trigger.combatDamager verb (event . ActingPermanent.Matching) (\c -> case c of TriggerCondition.DealsDamage t | ActingPermanent.Matching f <- DamageTrigger.actor t -> Just f; _ -> Nothing)]
         in amounting (noted (Grammar.choice (own verb (event ActingPermanent.Self) : about [Trigger.combatDamager] (attached verb event) : matching)))
   in Grammar.choice (each <$> recipients <*> [("combat damage", Just DamageKind.Combat), ("damage", Nothing)])

-- | "~ is dealt damage", "you're dealt damage" (CR 120).
suffering :: Grammar TriggerCondition.TriggerCondition
suffering =
  let dealt kind recipient = TriggerCondition.IsDealtDamage (PermanentIsDealtDamage.MkPermanentIsDealtDamage (DealtDamage.MkDealtDamage recipient kind Nothing) Batching.OneOrMore False False 0 TriggerFrequency.EveryTime)
      matched c = case c of
        TriggerCondition.IsDealtDamage t | ActingPermanent.Matching f <- DealtDamage.recipient (PermanentIsDealtDamage.dealt t) -> Just f
        _ -> Nothing
      player kind = TriggerCondition.PlayerIsDealtDamage (PlayerIsDealtDamage.watching (DealtDamage.MkDealtDamage (PlayerScope.Related PlayerRelation.You) kind Nothing))
      each (what, kind) =
        [ own ("is dealt " <> what) (dealt kind ActingPermanent.Self),
          about [Target.becameSlot] (attached ("is dealt " <> what) (dealt kind)),
          permanent Target.becameSlot ("is dealt " <> what) (dealt kind . ActingPermanent.Matching) matched,
          Grammar.exactly ("you're dealt " <> what) (player kind)
        ]
   in amounting (Grammar.choice (Foldable.concatMap each [("damage", Nothing), ("combat damage", Just DamageKind.Combat)]))

-- | "When you do", after "you may exert ~ as it attacks" (CR 701.43d), which
-- 'Parun.Oracle.passages' leaves a passage of its own. Its paragraph's name means
-- nothing here, as 'Reflexive.held' says.
exerting :: Grammar TriggerCondition.TriggerCondition
exerting = about [Target.selfSlot] (Grammar.exactly "When you do" exerted)

exerted :: TriggerCondition.TriggerCondition
exerted =
  TriggerCondition.PermanentActs
    PermanentActsTrigger.MkPermanentActsTrigger
      { PermanentActsTrigger.acted = PermanentActed.MkPermanentActed {PermanentActed.action = PermanentAction.Exert, PermanentActed.permanent = ActingPermanent.Self, PermanentActed.revealed = Nothing, PermanentActed.spent = (), PermanentActed.payer = Nothing, PermanentActed.linked = Just Reflexive.held},
        PermanentActsTrigger.batching = Batching.EachOccurrence
      }

-- | What one of a filter's permanents may be called: "Hero", "land".
nounsOf :: Noun.Conjunct -> [Text.Text]
nounsOf =
  let noun f = case f of
        Filter.HasSubtype s -> [Subtype.subtypeWord s]
        Filter.HasCardType t -> [Oracle.Filter.cardType Oracle.Filter.Singular t]
        _ -> []
   in Foldable.concatMap noun . Noun.conjuncts

-- | Whether a filter asks for a creature, which is what "dies" says (CR 700.4).
aboutCreatures :: Noun.Conjunct -> Bool
aboutCreatures =
  let creature f = case f of
        Filter.HasCardType t -> t == CardType.Creature
        Filter.HasSubtype s -> Maybe.isJust (Subtype.creatureTypeWord s)
        Filter.Or fs -> Foldable.any creature fs
        Filter.And fs -> Foldable.any creature fs
        _ -> False
   in Foldable.any creature . Noun.conjuncts

-- | The slot the engine binds what was rolled to, which this layer cannot
-- import.
rollTotal :: SlotName.SlotName
rollTotal = SlotName.MkSlotName (Text.pack "thatResult")

-- | "You roll a 6", "you roll a 4 or higher", "you roll a natural 20".
rolling :: Grammar ((Comparison.Comparison, Integer), RollReading.RollReading)
rolling =
  let as reading g = Grammar.partial (\a -> Just (a, reading)) (\(a, r) -> Monad.guard (r == reading) *> Just a) g
      to comparison g = Grammar.partial (\n -> Just (comparison, n)) (\(c, n) -> Monad.guard (c == comparison) *> Just n) g
   in Grammar.choice
        [ as RollReading.FinalResult (Grammar.before "you roll a " (Grammar.choice [to Comparison.Exactly Grammar.digits, to Comparison.AtLeast (Grammar.after Grammar.digits " or higher")])),
          as RollReading.NaturalResult (Grammar.before "you roll a natural " (to Comparison.Exactly Grammar.digits))
        ]

-- | The cards of a mill by such a player, or by nobody named: "a nonland card"
-- (Glowing One), "one or more nonland cards" (The Wise Mothman).
milled :: Maybe PlayerRelation.PlayerRelation -> Grammar TriggerCondition.TriggerCondition
milled miller =
  let cards batching =
        Grammar.embed
          (\f -> TriggerCondition.Mills (MillTrigger.MkMillTrigger miller f batching))
          (\c -> case c of TriggerCondition.Mills (MillTrigger.MkMillTrigger who f how) | who == miller && how == batching -> Just f; _ -> Nothing)
      several = cards Batching.OneOrMore (Grammar.before "one or more " (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural)))
   in case miller of
        Nothing -> several
        Just _ -> Grammar.choice [cards Batching.EachOccurrence (Cost.articled Noun.Card), several]

-- | "A noncreature spell": what a player so related to you casts (CR 601.2i),
-- who controls it (CR 112.2).
castBy :: ControllerRelation.ControllerRelation -> Grammar TriggerCondition.TriggerCondition
castBy relation =
  noting (\s -> s {Scope.called = [Text.pack "spell"]}) (about [Trigger.castSpell] (castingBy relation))

castingBy :: ControllerRelation.ControllerRelation -> Grammar TriggerCondition.TriggerCondition
castingBy relation =
  let theirs = Monad.guard (relation /= ControllerRelation.Related PlayerRelation.AnyPlayer) *> [Filter.HeldBy Holder.Controller relation]
   in Grammar.partial
        (\f -> Just (TriggerCondition.SpellCast (SpellCast.matching (Noun.conjunction (Noun.conjuncts f <> theirs)))))
        ( \c -> case c of
            TriggerCondition.SpellCast t
              | ActingPermanent.Matching f <- SpellCast.spell t,
                t == SpellCast.matching f,
                Foldable.all (\g -> Foldable.elem g (Noun.conjuncts f)) theirs ->
                  Just (Noun.conjunction (Noun.conjuncts f List.\\ theirs))
            _ -> Nothing
        )
        (Cost.articled Noun.Spell)

-- | "Second spell each turn", "first spell during each opponent's turn": what
-- such a player casts, by its place among the turn's casts of it.
castNth :: ControllerRelation.ControllerRelation -> Grammar TriggerCondition.TriggerCondition
castNth relation =
  let theirs = Monad.guard (relation /= ControllerRelation.Related PlayerRelation.AnyPlayer) *> [Filter.HeldBy Holder.Controller relation]
      make ((n, f), whose) = TriggerCondition.SpellCast (SpellCast.matching (Noun.conjunction (Noun.conjuncts f <> theirs))) {SpellCast.ordinal = Just n, SpellCast.scope = TurnScope.PlayersTurn (PlayerRef.Relative whose)}
      match c = case c of
        TriggerCondition.SpellCast t
          | Just n <- SpellCast.ordinal t,
            ActingPermanent.Matching f <- SpellCast.spell t,
            TurnScope.PlayersTurn (PlayerRef.Relative whose) <- SpellCast.scope t ->
              Just ((n, Noun.conjunction (Noun.conjuncts f List.\\ theirs)), whose)
        _ -> Nothing
      turns = Grammar.choice [Grammar.exactly " each turn" PlayerRelation.AnyPlayer, Grammar.exactly " during each opponent's turn" PlayerRelation.Opponent, Grammar.exactly " during each of your turns" PlayerRelation.You]
   in noting (\s -> s {Scope.called = [Text.pack "spell"]}) . about [Trigger.castSpell] $
        Grammar.embed make match (Grammar.both (Grammar.both (Grammar.after nth " ") (Noun.filtered (Noun.phrase Noun.Spell Oracle.Filter.Singular))) turns)

-- | "First", "second".
nth :: Grammar Natural.Natural
nth = Grammar.spelled (Foldable.concatMap (\n -> fmap (\word -> (word, Integer.toNaturalSaturating n)) (Prose.ordinal n)) [1 .. 10])

-- | "You draw a card", "an opponent draws their second card each turn" (CR
-- 121.1).
draws :: String -> String -> PlayerRelation.PlayerRelation -> Grammar TriggerCondition.TriggerCondition
draws opened their relation =
  let make n = TriggerCondition.PlayerDrawsNthCard (PlayerDrawsNthCard.MkPlayerDrawsNthCard {PlayerDrawsNthCard.player = PlayerScope.Related relation, PlayerDrawsNthCard.nth = n, PlayerDrawsNthCard.within = Nothing, PlayerDrawsNthCard.exceptFirstInDrawStep = False, PlayerDrawsNthCard.playerWho = Nothing})
      match c = case c of
        TriggerCondition.PlayerDrawsNthCard t -> Just (PlayerDrawsNthCard.nth t)
        _ -> Nothing
      counted = Grammar.embed Just id (Grammar.before (" " <> their <> " ") (Grammar.after nth " card each turn"))
   in noting (\s -> s {Scope.antecedent = [], Scope.befallen = []}) (Grammar.embed make match (Grammar.before opened (Grammar.choice [Grammar.exactly " a card" Nothing, counted])))

-- | "An opponent sacrifices a creature" (CR 701.21a), after which no permanent
-- is "it".
sacrificed :: String -> PlayerRelation.PlayerRelation -> Grammar TriggerCondition.TriggerCondition
sacrificed opened relation =
  let make f = TriggerCondition.PermanentSacrificed (SacrificeTrigger.MkSacrificeTrigger {SacrificeTrigger.acts = PlayerActsOn.MkPlayerActsOn relation f, SacrificeTrigger.batching = Batching.EachOccurrence, SacrificeTrigger.cause = Nothing, SacrificeTrigger.whileCasting = Nothing})
      match c = case c of
        TriggerCondition.PermanentSacrificed t -> Just (PlayerActsOn.filter (SacrificeTrigger.acts t))
        _ -> Nothing
   in noting (\s -> s {Scope.antecedent = [], Scope.befallen = []}) (Grammar.embed make match (Grammar.before opened (Cost.articled Noun.Permanent)))

-- | "You discard a card" (CR 701.9a), after which no permanent is "it".
discarded :: String -> PlayerRelation.PlayerRelation -> Grammar TriggerCondition.TriggerCondition
discarded opened relation =
  let make batching f = TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger (DiscardSubject.Discarder (PlayerActsOn.MkPlayerActsOn relation f)) DiscardWay.AnyDiscard batching TriggerFrequency.EveryTime)
      match c = case c of
        TriggerCondition.Discards t | DiscardSubject.Discarder acts <- DiscardTrigger.subject t -> Just (PlayerActsOn.filter acts)
        _ -> Nothing
      cards batching = Grammar.embed (make batching) match
   in noting (\s -> s {Scope.antecedent = [], Scope.befallen = []}) . Grammar.before opened $
        Grammar.choice
          [ cards Batching.EachOccurrence (Cost.articled Noun.Card),
            cards Batching.OneOrMore (Grammar.before "one or more " (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural)))
          ]

-- | "~ becomes tapped" (CR 701.26a).
turned :: String -> TapState.TapState -> Grammar TriggerCondition.TriggerCondition
turned verb status =
  let make actor = TriggerCondition.BecomesTapState (BecomesTapState.MkBecomesTapState {BecomesTapState.status = status, BecomesTapState.actor = actor, BecomesTapState.batching = Batching.EachOccurrence, BecomesTapState.paying = Nothing, BecomesTapState.tapper = Nothing, BecomesTapState.cause = Nothing, BecomesTapState.while = Nothing})
      match c = case c of
        TriggerCondition.BecomesTapState t | ActingPermanent.Matching f <- BecomesTapState.actor t -> Just f
        _ -> Nothing
   in Grammar.choice [own verb (make ActingPermanent.Self), about [Trigger.tappedPermanent] (attached verb make), permanent Trigger.tappedPermanent verb (make . ActingPermanent.Matching) match]

-- | "One or more creature cards leave your graveyard" (CR 404.1).
exhumed :: Grammar TriggerCondition.TriggerCondition
exhumed =
  let -- A token is no card (CR 111.6), which a card type leaves unsaid.
      make f = TriggerCondition.LeavesZone (LeavesZoneTrigger.self Zone.Graveyard) {LeavesZoneTrigger.card = ActingPermanent.Matching (if f == Filter.And [] then token else f), LeavesZoneTrigger.whose = Just PlayerRelation.You, LeavesZoneTrigger.batching = Batching.OneOrMore}
      match c = case c of
        TriggerCondition.LeavesZone t | ActingPermanent.Matching f <- LeavesZoneTrigger.card t -> Just (if f == token then Filter.And [] else f)
        _ -> Nothing
      token = Filter.Not Filter.IsToken
   in about [] (Grammar.embed make match (Grammar.before "one or more " (Grammar.after (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural)) " leave your graveyard")))

-- | "One or more creatures you control deal combat damage to a player", once for
-- each player dealt it, or "to one or more players", once for them all.
massed :: Grammar TriggerCondition.TriggerCondition
massed =
  let make (f, (whom, several)) = TriggerCondition.PermanentsDealDamageToPlayer (PermanentsDealDamageToPlayer.MkPermanentsDealDamageToPlayer {PermanentsDealDamageToPlayer.filter = f, PermanentsDealDamageToPlayer.kind = Just DamageKind.Combat, PermanentsDealDamageToPlayer.recipient = whom, PermanentsDealDamageToPlayer.oneOrMorePlayers = several, PermanentsDealDamageToPlayer.anyController = False, PermanentsDealDamageToPlayer.orBattle = False, PermanentsDealDamageToPlayer.while = Nothing})
      match c = case c of
        TriggerCondition.PermanentsDealDamageToPlayer t -> Just (PermanentsDealDamageToPlayer.filter t, (PermanentsDealDamageToPlayer.recipient t, PermanentsDealDamageToPlayer.oneOrMorePlayers t))
        _ -> Nothing
      whoever = Grammar.choice [befalling (Grammar.exactly "a player" (PlayerRelation.AnyPlayer, False)), befalling (Grammar.exactly "an opponent" (PlayerRelation.Opponent, False)), Grammar.exactly "one or more players" (PlayerRelation.AnyPlayer, True)]
   in about [] $
        Grammar.embed make match (Grammar.before "one or more " (Grammar.both (Grammar.after (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)) " deal combat damage to ") whoever))

-- | A step of the turn of the player controlling the source's host.
hosted :: Grammar TriggerCondition.TriggerCondition
hosted =
  let begins phase = TriggerCondition.StepBegins (StepBegins.MkStepBegins phase Nothing (TurnScope.PlayersTurn (PlayerRef.HolderOfBound Holder.Controller Hop.Host Target.selfSlot)))
      steps = [("upkeep", Phase.Beginning BeginningStep.Upkeep), ("draw step", Phase.Beginning BeginningStep.DrawStep), ("end step", Phase.Ending EndingStep.EndStep)]
      one (literal, phase) = Grammar.partial (const (Just (begins phase))) (\c -> Monad.guard (c == begins phase) *> Just (ObjectRef.EachMatching Filter.IsHostOfSource)) (Grammar.before ("the " <> literal <> " of ") (Grammar.after Reference.host "'s controller"))
   in Grammar.choice (fmap one steps)

-- | The step after "At the beginning of" (CR 603.2b): "your upkeep".
step :: Grammar TriggerCondition.TriggerCondition
step =
  let begins phase ordinal = beginsFor phase ordinal . PlayerRef.Relative
      beginsFor phase ordinal who = TriggerCondition.StepBegins (StepBegins.MkStepBegins phase ordinal (TurnScope.PlayersTurn who))
      ofChosen (literal, phase) =
        Grammar.embed
          (beginsFor phase Nothing)
          (\c -> case c of TriggerCondition.StepBegins (StepBegins.MkStepBegins _ _ (TurnScope.PlayersTurn who)) -> Just who; _ -> Nothing)
          (Grammar.after (Reference.possessed Reference.choosing) (" " <> literal))
      upkeep = Phase.Beginning BeginningStep.Upkeep
      draw = Phase.Beginning BeginningStep.DrawStep
      end = Phase.Ending EndingStep.EndStep
      combat = Phase.Combat CombatStep.BeginningOfCombat
      each phase (literal, relation) = (if relation == PlayerRelation.You then id else befalling) $ Grammar.exactly literal (begins phase Nothing relation)
   in Grammar.choice
        ( fmap
            (each upkeep)
            [("your upkeep", PlayerRelation.You), ("each player's upkeep", PlayerRelation.AnyPlayer), ("each upkeep", PlayerRelation.AnyPlayer), ("each opponent's upkeep", PlayerRelation.Opponent)]
            <> fmap (each draw) [("your draw step", PlayerRelation.You), ("each player's draw step", PlayerRelation.AnyPlayer), ("each opponent's draw step", PlayerRelation.Opponent)]
            <> fmap (each end) [("your end step", PlayerRelation.You), ("each end step", PlayerRelation.AnyPlayer), ("the end step", PlayerRelation.AnyPlayer), ("each player's end step", PlayerRelation.AnyPlayer), ("each opponent's end step", PlayerRelation.Opponent)]
            <> fmap (each combat) [("combat on your turn", PlayerRelation.You), ("each combat", PlayerRelation.AnyPlayer)]
            <> fmap ofChosen [("upkeep", upkeep), ("draw step", draw), ("end step", end)]
            <> [Grammar.exactly "your first main phase" (begins Phase.PrecombatMain (Just 1) PlayerRelation.You)]
        )
