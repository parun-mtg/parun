{-# LANGUAGE Safe #-}

-- | Attacks, blocks and damage a trigger watches for
module Parun.Oracle.Syntax.Fighting where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Befalling as Befalling
import qualified Parun.Oracle.Syntax.Condition as Condition.Syntax
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Subject as Subject
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.AloneAmong as AloneAmong
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.AttackCompany as AttackCompany
import qualified Parun.Types.AttackCount as AttackCount
import qualified Parun.Types.AttackMeasure as AttackMeasure
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.AttackTrigger as AttackTrigger
import qualified Parun.Types.AttackedSubject as AttackedSubject
import qualified Parun.Types.AttackedTrigger as AttackedTrigger
import qualified Parun.Types.AttackerTarget as AttackerTarget
import qualified Parun.Types.AttackerTrigger as AttackerTrigger
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.BlockCount as BlockCount
import qualified Parun.Types.BlockRole as BlockRole
import qualified Parun.Types.BlockTrigger as BlockTrigger
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControlMargin as ControlMargin
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Count as Count
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.CrownHeld as CrownHeld
import qualified Parun.Types.CrownMoment as CrownMoment
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamageRecipient as DamageRecipient
import qualified Parun.Types.DamageTrigger as DamageTrigger
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.DeclarationTrigger as DeclarationTrigger
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.PairwiseFrame as PairwiseFrame
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PermanentActsTrigger as PermanentActsTrigger
import qualified Parun.Types.PermanentIsDealtDamage as PermanentIsDealtDamage
import qualified Parun.Types.PermanentsDealDamageToPlayer as PermanentsDealDamageToPlayer
import qualified Parun.Types.PlayerIsDealtDamage as PlayerIsDealtDamage
import qualified Parun.Types.PlayerMeasure as PlayerMeasure
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SoleDesignation as SoleDesignation
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Superlative as Superlative
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.UnblockedTrigger as UnblockedTrigger
import qualified Parun.Types.Zone as Zone

type Grammar = Reference.Grammar

-- | Attacking, blocking and dealing damage, beyond what "~ attacks" and "~ deals
-- combat damage to a player" say.
event :: Grammar TriggerCondition.TriggerCondition
event = Grammar.choice [attacking, joined, assailed, blocking, beset, damaging, damagingPlayers, damaged, dying, blazing, bitten, sharing, singled]

-- | "Either of those creatures deals combat damage to a player", of those named
-- before.
bitten :: Grammar TriggerCondition.TriggerCondition
bitten =
  let make slot = Befalling.deals (ActingPermanent.Matching (Filter.IsBound slot)) (Just DamageKind.Combat) (Set.singleton (DamageRecipient.Player (PlayerRef.Relative PlayerRelation.AnyPlayer)))
      match c = case c of
        TriggerCondition.DealsDamage t | ActingPermanent.Matching (Filter.IsBound slot) <- DamageTrigger.actor t -> Just slot
        _ -> Nothing
   in Befalling.befalling . Befalling.noting (\s -> s {Scope.plural = False, Scope.called = []}) . Befalling.about [Trigger.combatDamager] $
        Grammar.embed make match (Grammar.before "either of " (Grammar.after (Reference.pronouns "those creatures") " deals combat damage to a player"))

-- | "~ or another Spirit you control dies or deals combat damage to a player".
dying :: Grammar TriggerCondition.TriggerCondition
dying =
  let either_ f =
        TriggerCondition.AnyOf
          [ TriggerCondition.Leaves (LeavesTrigger.dies (LeavingPermanent.Matching f)),
            Befalling.deals (ActingPermanent.Matching f) (Just DamageKind.Combat) (Set.singleton (DamageRecipient.Player (PlayerRef.Relative PlayerRelation.AnyPlayer)))
          ]
   in Subject.nothing (Subject.shaped [] either_ (Grammar.after Subject.one " dies or deals combat damage to a player"))

-- | "~ or an enchanted creature you control deals combat damage to a player".
sharing :: Grammar TriggerCondition.TriggerCondition
sharing =
  let deals f = Befalling.deals (ActingPermanent.Matching f) (Just DamageKind.Combat) (Set.singleton (DamageRecipient.Player (PlayerRef.Relative PlayerRelation.AnyPlayer)))
   in Befalling.amounting . Befalling.befalling . Befalling.about [Trigger.combatDamager] $
        Subject.shaped [] deals (Grammar.after Subject.alongside " deals combat damage to a player")

-- | Damage by and to what only one card or two describe so (CR 120).
singled :: Grammar TriggerCondition.TriggerCondition
singled =
  let player = DamageRecipient.Player . PlayerRef.Relative
      permanent = DamageRecipient.Permanent
      matching = ActingPermanent.Matching . Noun.conjunction
      creature = Filter.HasCardType CardType.Creature
      planeswalker = Filter.HasCardType CardType.Planeswalker
      spells = Filter.Or [Filter.HasCardType CardType.Instant, Filter.HasCardType CardType.Sorcery]
      onStack = Filter.IsInZone Zone.Stack
      combat = Just DamageKind.Combat
      deals actor kind = Befalling.deals actor kind . Set.fromList
      -- "That creature" and "that source" are what dealt it.
      by called = Befalling.amounting . Befalling.noting (\s -> s {Scope.called = [Text.pack called]}) . Befalling.about [Trigger.combatDamager]
      whom = Befalling.befalling
      unnamed = Befalling.amounting . Subject.nothing
      suffered recipient = TriggerCondition.IsDealtDamage (PermanentIsDealtDamage.MkPermanentIsDealtDamage (DealtDamage.MkDealtDamage recipient Nothing Nothing) Batching.OneOrMore False False 0 TriggerFrequency.EveryTime)
      you kind = PlayerIsDealtDamage.watching (DealtDamage.MkDealtDamage (PlayerScope.Related PlayerRelation.You) kind Nothing)
      massed f recipient = PermanentsDealDamageToPlayer.MkPermanentsDealDamageToPlayer {PermanentsDealDamageToPlayer.filter = f, PermanentsDealDamageToPlayer.kind = combat, PermanentsDealDamageToPlayer.recipient = recipient, PermanentsDealDamageToPlayer.oneOrMorePlayers = False, PermanentsDealDamageToPlayer.anyController = False, PermanentsDealDamageToPlayer.orBattle = False, PermanentsDealDamageToPlayer.while = Nothing}
      struck = deals (matching [creature, Subject.battlefield]) Nothing [permanent CardType.Planeswalker Subject.host]
      outgrown = Filter.Measures (Measures.MkMeasures Measure.Power Comparison.GreaterThan (Operand.Own Measure.BasePower))
   in Grammar.choice
        [ by "creature" (Grammar.partial (const (Just struck)) (\c -> Monad.guard (c == struck) *> Just (ObjectRef.EachMatching Filter.IsHostOfSource)) (Grammar.before "a creature deals damage to " Reference.host)),
          by "spell" (Grammar.exactly ("a spell deals damage to " <> Reference.self) (deals (matching [onStack]) Nothing [permanent CardType.Creature Filter.IsSource])),
          whom (by "creature" (Grammar.exactly "a creature deals combat damage to its owner" (deals (matching [creature, Subject.battlefield]) combat [DamageRecipient.Player (PlayerRef.HolderOfBound Holder.Owner Hop.Itself Trigger.combatDamager)]))),
          Befalling.noting (\s -> s {Scope.whom = Just (PlayerRef.HolderOfBound Holder.Controller Hop.Itself Trigger.combatDamager)}) . by "source" $ Grammar.exactly "a source an opponent controls deals damage to you or a permanent you control" (deals (matching [Subject.theirs]) Nothing (player PlayerRelation.You : fmap (\t -> permanent t Subject.yours) [CardType.Artifact, CardType.Battle, CardType.Creature, CardType.Enchantment, CardType.Land, CardType.Planeswalker])),
          Noun.having (Set.member Scope.Color) (by "creature" (Grammar.exactly "a creature of the chosen color deals damage to you or a white creature you control" (deals (matching [creature, Subject.battlefield, Filter.HasChosenColor Nothing]) Nothing [player PlayerRelation.You, permanent CardType.Creature (Filter.And [Filter.HasColor Color.White, Subject.yours])]))),
          unnamed (Grammar.exactly "an instant or sorcery spell you control that targets only a single creature deals damage to that creature" (deals (matching [spells, Subject.yours, Filter.TargetsOnlyOne creature]) Nothing [permanent CardType.Creature Filter.IsTarget])),
          whom (unnamed (Grammar.exactly (Reference.self <> " or an instant or sorcery spell you control deals damage to a player") (deals (matching [Filter.Or [Filter.IsSource, Filter.And [spells, onStack, Subject.yours]]]) Nothing [player PlayerRelation.AnyPlayer]))),
          whom (unnamed (Grammar.exactly "an opponent is dealt damage by a red instant or sorcery spell you control or by a red planeswalker you control" (deals (matching [Filter.HasColor Color.Red, Subject.yours, Filter.Or [Filter.And [onStack, spells], Filter.And [Subject.battlefield, planeswalker]]]) Nothing [player PlayerRelation.Opponent]))),
          whom (unnamed (Grammar.exactly "one or more creatures you control each with power greater than its base power deals combat damage to a player" (TriggerCondition.PermanentsDealDamageToPlayer (massed (Filter.And [creature, Subject.yours, outgrown]) PlayerRelation.AnyPlayer)))),
          unnamed (Grammar.exactly "your opponents are dealt combat damage, if any of that damage was dealt by a Warrior" (TriggerCondition.PermanentsDealDamageToPlayer (massed (Filter.HasSubtype (Subtype.Listed ListedSubtype.Warrior)) PlayerRelation.Opponent) {PermanentsDealDamageToPlayer.oneOrMorePlayers = True, PermanentsDealDamageToPlayer.anyController = True})),
          -- CR 702.95b.
          Befalling.amounting (Befalling.about [Target.becameSlot] (Grammar.exactly (Reference.self <> " or a creature it's paired with is dealt damage") (suffered (matching [Filter.Or [Filter.IsSource, Filter.IsPairedWith Anchor.Source]])))),
          Scope.rarely (Befalling.amounting (Grammar.exactly "combat damage is dealt to you" (TriggerCondition.PlayerIsDealtDamage (you combat)))),
          unnamed (Grammar.exactly "combat damage is dealt to you or a planeswalker you control" (TriggerCondition.PlayerIsDealtDamage (you combat) {PlayerIsDealtDamage.orTheirPlaneswalkers = True}))
        ]

-- | "A red creature or spell deals damage", of a permanent or a spell (CR 109.2)
-- whose controller is asked of after it.
blazing :: Grammar TriggerCondition.TriggerCondition
blazing =
  let source f = Filter.And [f, Filter.Or [Filter.And [Filter.HasCardType CardType.Creature, Subject.battlefield], Filter.IsInZone Zone.Stack]]
      deals f = Befalling.deals (ActingPermanent.Matching (source f)) Nothing Set.empty
      match c = case c of
        TriggerCondition.DealsDamage t | ActingPermanent.Matching (Filter.And (f : _)) <- DamageTrigger.actor t -> Just f
        _ -> Nothing
      colors = Grammar.spelled [(Text.pack "white", Color.White), (Text.pack "blue", Color.Blue), (Text.pack "black", Color.Black), (Text.pack "red", Color.Red), (Text.pack "green", Color.Green)]
      colored :: Grammar Noun.Conjunct
      colored = Grammar.embed Filter.HasColor (\f -> case f of Filter.HasColor c -> Just c; _ -> Nothing) colors
   in Befalling.amounting . Befalling.noting (\s -> s {Scope.antecedent = [], Scope.befallen = [], Scope.worded = [([Text.pack "that creature's or spell"], Trigger.combatDamager)]}) $
        Grammar.embed deals match (Grammar.before "a " (Grammar.after colored " creature or spell deals damage"))

-- | Attacks and damage of something named before, which only a delayed ability
-- watches for (CR 603.7c).
foretold :: Grammar TriggerCondition.TriggerCondition
foretold =
  let creature = Filter.HasCardType CardType.Creature
      it = Befalling.afresh []
      -- CR 509.1h.
      unblocked f = TriggerCondition.Attacks (AttackTrigger.Unblocked UnblockedTrigger.defaultValue {UnblockedTrigger.creature = f})
      harms kind recipient actor = Befalling.deals (ActingPermanent.Matching actor) kind (Set.singleton (DamageRecipient.Permanent CardType.Creature recipient))
      described = Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Singular)
      -- "That non-Wall creature", the one dealt damage.
      victim (_, f) s = s {Scope.worded = fmap (\(t, _) -> ([Text.pack "that " <> t], Target.becameSlot)) (take 1 (Grammar.render described s f)) <> Scope.worded s}
      without f = Noun.conjunction (List.delete creature (Noun.conjuncts f))
      narrower f = Foldable.elem creature (Noun.conjuncts f) && f /= creature
      dealing =
        Grammar.embed
          (\(f, g) -> harms (Just DamageKind.Combat) (without g) f)
          (\c -> case c of TriggerCondition.DealsDamage t | ActingPermanent.Matching f <- DamageTrigger.actor t, [DamageRecipient.Permanent CardType.Creature g] <- Set.toList (DamageTrigger.recipients t) -> Just (f, Noun.conjunction (Noun.conjuncts g <> [creature])); _ -> Nothing)
          (Reference.noting victim (Grammar.both (Grammar.after it " deals combat damage to ") (Grammar.admitting (const narrower) (Cost.articled Noun.Permanent))))
      -- An attacker is on the battlefield (CR 109.2).
      suffering =
        Subject.paired
          (harms Nothing)
          (Grammar.both (Grammar.after it " is dealt damage by ") (Grammar.admitting (const (Foldable.elem (Filter.IsAttacking Nothing) . Noun.conjuncts)) (Cost.articled Noun.Permanent)))
   in Grammar.choice
        [ Befalling.attacking (Subject.shaped [] unblocked (Grammar.after it " attacks and isn't blocked")),
          Befalling.amounting dealing,
          Befalling.amounting suffering
        ]

-- | Players this holds for, one by one.
whoever :: Condition.Condition -> AttackerTarget.AttackerTarget
whoever = AttackerTarget.PlayerWho

-- | A creature attacking a player or a battle of some kind (CR 508.3a).
attacking :: Grammar TriggerCondition.TriggerCondition
attacking =
  let attacks target beside f = TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue {AttackerTrigger.creature = f, AttackerTrigger.target = target, AttackerTrigger.company = beside})
      lone = AttackerTrigger.company AttackerTrigger.defaultValue
      candidate = Scope.Type.OverPlayers PlayerRef.Candidate
      among f = Quantity.Count (Count.MkCount candidate f Aggregation.Members)
      compares a comparison b = Condition.Compares (Compares.MkCompares a comparison b)
      related relation = Subject.least (among (Filter.IsPlayer (ControllerRelation.Related relation))) 1
      life = Quantity.LifeTotal PlayerRef.Candidate
      wealthiest = compares life Comparison.AtLeast (Quantity.Count (Count.MkCount (Scope.Type.OverPlayers (PlayerRef.Relative PlayerRelation.AnyPlayer)) (Filter.And []) (Aggregation.Greatest life)))
      richest = Subject.least (Quantity.Count (Count.MkCount (Scope.Type.OverPlayers (PlayerRef.Superlative Superlative.MkSuperlative {Superlative.measure = PlayerMeasure.LifeTotal, Superlative.comparison = Comparison.AtLeast, Superlative.among = PlayerRelation.AnyPlayer})) (Filter.IsPlayer (ControllerRelation.Related PlayerRelation.You)) Aggregation.Members)) 1
      crowned = Subject.least (Quantity.IsMonarch (CrownHeld.MkCrownHeld {CrownHeld.crown = SoleDesignation.Crown Crown.Monarch, CrownHeld.player = PlayerRef.Candidate, CrownHeld.moment = CrownMoment.Now})) 1
      -- Whom "that player" is after it.
      onto = Befalling.befalling
      targets =
        [ ("", AttackerTrigger.target AttackerTrigger.defaultValue, id),
          (" a battle", AttackerTarget.Permanent (Filter.HasCardType CardType.Battle), id),
          (" the monarch", whoever crowned, onto),
          (" an opponent", whoever (related PlayerRelation.Opponent), onto),
          (" the player with the most life or tied for most life", whoever wealthiest, onto),
          (" a player who has more life than you", whoever (compares life Comparison.GreaterThan (Quantity.LifeTotal (PlayerRef.Relative PlayerRelation.You))), onto)
        ]
      landed n = whoever (Subject.least (among (Filter.Controls (ControlMargin.AtLeast (Integer.toNaturalSaturating n)) (Filter.HasCardType CardType.Land))) 1)
      lands t = case t of
        AttackerTarget.PlayerWho (Condition.Compares (Compares.MkCompares (Quantity.Count (Count.MkCount _ (Filter.Controls (ControlMargin.AtLeast n) _) _)) _ _)) -> Monad.mfilter ((== t) . landed) (Just (toInteger n))
        _ -> Nothing
      subject =
        Grammar.choice
          [ Befalling.about [Target.selfSlot] (Grammar.exactly Reference.self Filter.IsSource),
            Befalling.describing [Trigger.attackingCreature] Subject.hosted,
            Befalling.describing [Trigger.attackingCreature] (Grammar.exactly "your commander" Noun.commander),
            Befalling.describing [Trigger.attackingCreature] Subject.one
          ]
      -- What was named before attacks at all in 'Trigger'.
      attacker literal = if Foldable.null literal then subject else Grammar.choice [subject, Befalling.afresh [Trigger.attackingCreature]]
      each (literal, target, noted) = noted (Subject.shaped [] (attacks target lone) (Grammar.after (attacker literal) (" attacks" <> literal)))
      -- CR 506.6.
      alone = onto (Subject.shaped [] (attacks (AttackerTrigger.target AttackerTrigger.defaultValue) (AttackCompany.Alone AloneAmong.AttackersOfItsPlayer)) (Grammar.after subject " attacks a player alone"))
      -- "~ or a commander you control".
      besides = Subject.shaped [] (\f -> attacks (AttackerTrigger.target AttackerTrigger.defaultValue) (AttackCompany.Alone AloneAmong.EveryAttacker) (Filter.Or [Filter.IsSource, f])) (Befalling.about [Trigger.attackingCreature] (Grammar.before (Reference.self <> " or ") (Grammar.after (Cost.articled Noun.Permanent) " attacks alone")))
      -- "~ and at least one other Warrior attack", "you attack with ~ and another
      -- legendary creature".
      accompanied f = attacks (AttackerTrigger.target AttackerTrigger.defaultValue) (AttackCompany.WithAnother f) Filter.IsSource
      noun = Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Singular)
      onPlayer = Filter.IsAttackingPlayer (ControllerRelation.Related PlayerRelation.AnyPlayer)
      -- "~ and at least two Zombies attack".
      joinedBy =
        let among_ = Scope.Type.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))
            beside_ = [Filter.Not Filter.IsSource, Filter.DeclaredAttackerThisCombat]
            enough (n, f) = Subject.least (Quantity.Count (Count.MkCount among_ (Noun.conjunction (Noun.conjuncts f <> beside_)) Aggregation.Members)) n
            whilst (n, f) = TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue {AttackerTrigger.while = Just (enough (n, f))})
            found c = case c of
              TriggerCondition.Attacks (AttackTrigger.Attacker t) | Just (Condition.Compares (Compares.MkCompares (Quantity.Count m) _ (Quantity.Literal n))) <- AttackerTrigger.while t -> Just (n, Noun.conjunction (Noun.conjuncts (Count.filter m) List.\\ beside_))
              _ -> Nothing
         in Befalling.about [Target.selfSlot] (Grammar.embed whilst found (Grammar.before (Reference.self <> " and at least ") (Grammar.after (Grammar.both (Grammar.after Number.several " ") (Noun.filtered Subject.plural)) " attack")))
      -- What it is with: "other" where the source is one itself.
      company c = case c of
        TriggerCondition.Attacks (AttackTrigger.Attacker t) | AttackCompany.WithAnother f <- AttackerTrigger.company t -> Just f
        _ -> Nothing
   in Befalling.attacking . Grammar.choice $
        fmap each targets
          <> [ onto (Grammar.embed (\n -> attacks (landed n) lone Filter.IsSource) (\c -> case c of TriggerCondition.Attacks (AttackTrigger.Attacker t) -> lands (AttackerTrigger.target t); _ -> Nothing) (Befalling.about [Target.selfSlot] (Grammar.before (Reference.self <> " attacks a player who controls ") (Grammar.after Number.several " or more lands")))),
               alone,
               besides,
               -- CR 508.5: a player, or a planeswalker of theirs.
               Subject.shaped [] (\f -> TriggerCondition.AnyOf [attacks (whoever (related PlayerRelation.Opponent)) lone f, attacks (AttackerTarget.Permanent (Filter.And [Filter.HasCardType CardType.Planeswalker, Subject.theirs])) lone f]) (Grammar.after (Befalling.describing [Trigger.attackingCreature] Subject.one) " attacks one of your opponents or a planeswalker an opponent controls"),
               Subject.shaped [] (\f -> TriggerCondition.AnyOf [attacks (whoever (related PlayerRelation.You)) lone f, attacks (AttackerTarget.Permanent Filter.IsSource) lone f]) (Grammar.after (Befalling.describing [Trigger.attackingCreature] Subject.one) (" attacks you or " <> Reference.self)),
               Befalling.about [Target.selfSlot] (Grammar.exactly (Reference.self <> " attacks while you have the most life or are tied for most life") (TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue {AttackerTrigger.while = Just richest}))),
               joinedBy,
               -- CR 508.1: whom each was declared attacking.
               Befalling.about [Target.selfSlot] (Grammar.exactly (Reference.self <> " and another creature attack different players") (attacks (AttackerTrigger.target AttackerTrigger.defaultValue) (AttackCompany.WithAnother (Filter.And [Filter.HasCardType CardType.Creature, onPlayer, Filter.Not (Filter.Shares Trait.Attacked Anchor.Source)])) (Filter.And [Filter.IsSource, onPlayer]))),
               Befalling.about [Target.selfSlot] . Grammar.embed accompanied company . Grammar.choice $
                 [ Grammar.before (Reference.self <> " and at least one other ") (Grammar.after (Grammar.admitting (const (/= Filter.HasCardType CardType.Creature)) noun) " attack"),
                   Grammar.before (Reference.self <> " and at least one ") (Grammar.after noun " attack"),
                   Scope.rarely (Grammar.before ("you attack with " <> Reference.self <> " and another ") noun)
                 ]
             ]

-- | "One or more creatures attack one of your opponents", "you attack a player
-- with one or more creatures with power 4 or greater" (CR 508.3).
assailed :: Grammar TriggerCondition.TriggerCondition
assailed =
  let onto = Set.singleton AttackTargetKind.OfPlayer
      attacked attacker subject attackers = TriggerCondition.Attacks (AttackTrigger.Attacked (AttackedTrigger.MkAttackedTrigger attacker subject attackers))
      related relation = AttackedSubject.Related relation onto
      who = [("a player", PlayerRelation.AnyPlayer), ("an opponent", PlayerRelation.Opponent), ("another player", PlayerRelation.AnotherPlayer)]
      -- "That player" is whom it was on, and "that attacking player" whose it was.
      person = Befalling.assailed . Befalling.befalling
      whom (literal, relation) =
        [ Befalling.assailed (Grammar.exactly (literal <> " attacks you") (attacked (Just relation) (related PlayerRelation.You) Nothing)),
          Scope.rarely (Befalling.assailed (Grammar.exactly (literal <> " attacks you with one or more creatures") (attacked (Just relation) (related PlayerRelation.You) Nothing))),
          person (Grammar.exactly (literal <> " attacks another one of your opponents") (attacked (Just relation) (related PlayerRelation.Opponent) Nothing)),
          Befalling.assailed (counted Filter.IsSource (literal <> " attacks you with ") (attacked (Just relation) (related PlayerRelation.You) . Just)),
          Befalling.massing (Befalling.assailed (counted (Filter.HasCardType CardType.Creature) (literal <> " attacks with ") (declaring relation)))
        ]
      declaring relation n = TriggerCondition.Attacks (AttackTrigger.Declaration DeclarationTrigger.MkDeclarationTrigger {DeclarationTrigger.player = relation, DeclarationTrigger.attackers = Just n, DeclarationTrigger.frequency = TriggerFrequency.EveryTime, DeclarationTrigger.while = Nothing, DeclarationTrigger.batching = Batching.EachOccurrence})
      counting n f = AttackCount.MkAttackCount {AttackCount.measure = AttackMeasure.Creatures, AttackCount.floor = Integer.toNaturalSaturating n, AttackCount.filter = f}
      -- What attacks is a creature, whether or not card data says so.
      counted noun literal make =
        let f = if noun == Filter.IsSource then Filter.And [] else noun
         in Grammar.embed (\n -> make (counting n f)) (fmap (toInteger . AttackCount.floor) . number) (Grammar.before literal (Grammar.after (Grammar.choice [Grammar.exactly "one" 1, Number.several]) " or more creatures"))
      number c = case c of
        TriggerCondition.Attacks (AttackTrigger.Attacked a) -> AttackedTrigger.attackers a
        TriggerCondition.Attacks (AttackTrigger.Declaration a) -> DeclarationTrigger.attackers a
        _ -> Nothing
      pairing make =
        Grammar.embed
          (\(n, f) -> make (counting n f))
          (fmap (\n -> (toInteger (AttackCount.floor n), AttackCount.filter n)) . number)
      least = Grammar.after (Grammar.choice [Grammar.exactly "one" 1, Number.several]) " or more "
      eitherKind = Set.fromList [AttackTargetKind.OfPlayer, AttackTargetKind.OfPlaneswalker]
      besieging literal f = Befalling.massing (Befalling.assailed (Befalling.noting (\s -> s {Scope.person = Just Trigger.attackingPlayer}) (Grammar.exactly literal (declaring PlayerRelation.Opponent (counting 1 f)))))
      -- With whatever it is.
      anyhow relation = case declaring relation (counting 1 (Filter.And [])) of
        TriggerCondition.Attacks (AttackTrigger.Declaration t) -> TriggerCondition.Attacks (AttackTrigger.Declaration t {DeclarationTrigger.attackers = Nothing})
        c -> c
      crowned crown who_ = Subject.least (Quantity.IsMonarch (CrownHeld.MkCrownHeld {CrownHeld.crown = crown, CrownHeld.player = who_, CrownHeld.moment = CrownMoment.Now})) 1
      -- "All non-Wall creatures you control attack": you attack, and none of them
      -- stays out of it.
      wholly =
        let idle f = Condition.Compares (Compares.MkCompares (Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) (Noun.conjunction (Noun.conjuncts f <> [staying])) Aggregation.Members)) Comparison.Exactly (Quantity.Literal 0))
            staying = Filter.Not (Filter.IsAttacking Nothing)
            all_ f = case declaring PlayerRelation.You (counting 1 (Filter.HasCardType CardType.Creature)) of
              TriggerCondition.Attacks (AttackTrigger.Declaration t) -> TriggerCondition.Attacks (AttackTrigger.Declaration t {DeclarationTrigger.while = Just (idle f)})
              c -> c
            found c = case c of
              TriggerCondition.Attacks (AttackTrigger.Declaration t) | Just (Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _)) <- DeclarationTrigger.while t -> Just (Noun.conjunction (List.delete staying (Noun.conjuncts (Count.filter n))))
              _ -> Nothing
         in Grammar.embed all_ found (Grammar.before "all " (Grammar.after (Grammar.admitting (const (Foldable.elem Subject.yours . Noun.conjuncts)) (Noun.filtered Subject.plural)) " attack"))
   in Grammar.choice $
        foldMap whom who
          <> [ Befalling.massing (Grammar.exactly "a player attacks" (anyhow PlayerRelation.AnyPlayer)),
               Befalling.massing (Befalling.befalling (Grammar.exactly "one or more creatures attack one of your opponents" (attacked Nothing (related PlayerRelation.Opponent) Nothing))),
               Befalling.massing (Befalling.befalling (pairing (attacked (Just PlayerRelation.You) (related PlayerRelation.AnyPlayer) . Just) (Grammar.before "you attack a player with " (Grammar.both least Subject.several)))),
               -- CR 726.1, CR 727.1.
               Befalling.befalling (Grammar.exactly "you attack the player who has the initiative" (attacked (Just PlayerRelation.You) (AttackedSubject.PlayerWho (crowned SoleDesignation.Initiative PlayerRef.Candidate)) Nothing)),
               Befalling.assailed (Befalling.noting (\s -> s {Scope.person = Just Trigger.attackingPlayer}) (Grammar.exactly "an opponent attacks you while you're the monarch" (attacked (Just PlayerRelation.Opponent) (AttackedSubject.PlayerWho (Condition.All [Subject.least (Quantity.Count (Count.MkCount (Scope.Type.OverPlayers PlayerRef.Candidate) (Filter.IsPlayer (ControllerRelation.Related PlayerRelation.You)) Aggregation.Members)) 1, crowned (SoleDesignation.Crown Crown.Monarch) (PlayerRef.Relative PlayerRelation.You)])) Nothing))),
               Befalling.massing wholly,
               -- "That player" is whose attack it was.
               besieging "an opponent attacks with creatures" (Filter.And []),
               Befalling.massing (Befalling.assailed (Befalling.noting (\s -> s {Scope.person = Just Trigger.attackingPlayer}) (Grammar.exactly "an opponent attacks" (anyhow PlayerRelation.Opponent)))),
               besieging "an opponent attacks you and/or one or more planeswalkers you control" (Filter.Or [Filter.IsAttackingPlayer (ControllerRelation.Related PlayerRelation.You), Filter.IsAttackingPlaneswalker PlayerRelation.You]),
               besieging "an opponent attacks a planeswalker you control with one or more creatures" (Filter.IsAttackingPlaneswalker PlayerRelation.You),
               Befalling.massing (Grammar.exactly "one or more creatures attack one of your opponents or a planeswalker they control" (attacked Nothing (AttackedSubject.Related PlayerRelation.Opponent eitherKind) Nothing)),
               Befalling.massing (pairing (attacked (Just PlayerRelation.You) (AttackedSubject.Related PlayerRelation.AnyPlayer eitherKind) . Just) (Grammar.before "you attack a player or planeswalker with " (Grammar.both least Subject.several))),
               Befalling.massing (Befalling.assailed (Grammar.exactly "a player attacks one or more of your opponents" (declaring PlayerRelation.AnyPlayer (counting 1 (Filter.IsAttackingPlayer (ControllerRelation.Related PlayerRelation.Opponent))))))
             ]

-- | Two kinds of attackers together: "you attack with ~ and/or your commander".
joined :: Grammar TriggerCondition.TriggerCondition
joined =
  let -- CR 509.1h.
      unblocked = Filter.IsAttackingPlayer (ControllerRelation.Related PlayerRelation.You)
      ignored f = TriggerCondition.Attacks (AttackTrigger.Unblocked UnblockedTrigger.defaultValue {UnblockedTrigger.creature = f, UnblockedTrigger.batching = Batching.OneOrMore})
   in Grammar.choice
        [ Befalling.massing (Grammar.exactly ("you attack with " <> Reference.self <> " and/or your commander") (Befalling.attackersOf PlayerRelation.You Batching.EachOccurrence 1 (Filter.Or [Filter.IsSource, Noun.commander]))),
          Befalling.massing (Befalling.noting (\s -> s {Scope.person = Just Trigger.attackingPlayer}) (Subject.shaped [unblocked] ignored (Grammar.after Subject.many " attack you and aren't blocked")))
        ]

-- | An event of a creature blocking another, or blocked by it (CR 509.3).
blocking :: Grammar TriggerCondition.TriggerCondition
blocking =
  let blocks role count f = TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger role f count PairwiseFrame.Source Batching.EachOccurrence Nothing)
      joint = Befalling.noting (\s -> s {Scope.antecedent = [], Scope.befallen = [], Scope.joint = [Trigger.thatAttacker, Trigger.thatBlocker]})
      against slot = Befalling.noting (\s -> s {Scope.antecedent = [], Scope.befallen = [slot], Scope.called = []})
      both_ count f g = TriggerCondition.AnyOf [blocks BlockRole.Blocker (count g) f, blocks BlockRole.Attacker (count g) f]
      hosts = Subject.hosted
      single = Cost.articled Noun.Permanent
      throng = Grammar.before "one or more " Subject.several
      -- Either end of it, for a source named on the other: "a creature with
      -- deathtouch blocks or becomes blocked by ~".
      turned = Subject.shaped [] (\f -> TriggerCondition.AnyOf [blocks BlockRole.Attacker (BlockCount.EachCreature f) Filter.IsSource, blocks BlockRole.Blocker (BlockCount.EachCreature f) Filter.IsSource])
      other = Befalling.about [Target.selfSlot] (Subject.shaped [] (\f -> blocks BlockRole.Attacker (BlockCount.EachCreature f) Filter.IsSource) (Grammar.after single (" blocks " <> Reference.self)))
      several role verb = Befalling.about [Target.selfSlot] . Grammar.embed (\n -> blocks role (BlockCount.AtLeast (Integer.toNaturalSaturating n) (Filter.And [])) Filter.IsSource) (\c -> case c of TriggerCondition.Blocks t | BlockCount.AtLeast n (Filter.And []) <- BlockTrigger.count t -> Just (toInteger n); _ -> Nothing) $ Grammar.before (Reference.self <> verb) (Grammar.after Number.several " or more creatures")
      -- CR 701.14a.
      fighting f = TriggerCondition.PermanentActs PermanentActsTrigger.MkPermanentActsTrigger {PermanentActsTrigger.acted = PermanentActed.MkPermanentActed {PermanentActed.action = PermanentAction.Fight, PermanentActed.permanent = ActingPermanent.Matching f, PermanentActed.revealed = Nothing, PermanentActed.spent = (), PermanentActed.payer = Nothing, PermanentActed.linked = Nothing}, PermanentActsTrigger.batching = Batching.OneOrMore}
      massed role f = TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger role f BlockCount.Once PairwiseFrame.Source Batching.OneOrMore Nothing)
      -- "A creature blocks a black or red creature, the blocking creature ...": one
      -- end of it, whichever the words after ask for (CR 509.3b, CR 509.3d).
      creature = Filter.HasCardType CardType.Creature
      ended role literal slot = Befalling.noting (\s -> s {Scope.antecedent = [], Scope.befallen = [], Scope.called = [], Scope.worded = [([Text.pack literal], slot)]}) . rounded role
      -- "Lesser power" is than that of the other of the two.
      rounded role g = Grammar.choice [Subject.paired (framed PairwiseFrame.Source role) (g single), Subject.paired (framed PairwiseFrame.Counterpart role) (g (Grammar.exactly "a creature with lesser power" weaker))]
      framed frame role f h = TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger role f (BlockCount.EachCreature h) frame Batching.EachOccurrence Nothing)
      weaker = Filter.And [creature, Filter.Measures (Measures.MkMeasures Measure.Power Comparison.LessThan (Operand.OfSource Measure.Power))]
      swapped = Grammar.partial (\(f, g) -> Just (g, f)) (\(g, f) -> Just (f, g))
      blocker = ended BlockRole.Attacker "the blocking creature" Trigger.thatBlocker
      attacker = ended BlockRole.Blocker "the attacking creature" Trigger.thatAttacker
   in Grammar.choice
        [ joint (Subject.paired (both_ BlockCount.EachCreature) (Grammar.both hosts (Grammar.before " blocks or becomes blocked by " single))),
          against Trigger.thatBlocker (Subject.paired (flip (blocks BlockRole.Attacker . BlockCount.EachCreature)) (Grammar.both hosts (Grammar.before " becomes blocked by " single))),
          against Trigger.thatAttacker (Subject.paired (flip (blocks BlockRole.Blocker . BlockCount.EachCreature)) (Grammar.both hosts (Grammar.before " blocks " single))),
          Befalling.about [Trigger.attackingCreature] (Subject.paired (flip (blocks BlockRole.Attacker . BlockCount.AtLeast 1)) (Grammar.both hosts (Grammar.before " becomes blocked by " throng))),
          Subject.nothing (Subject.paired (both_ (BlockCount.AtLeast 1)) (Grammar.both hosts (Grammar.before " blocks or becomes blocked by " throng))),
          Befalling.noting (\s -> s {Scope.antecedent = [Target.selfSlot], Scope.joint = [Trigger.thatAttacker, Trigger.thatBlocker]}) (turned (Grammar.after single (" blocks or becomes blocked by " <> Reference.self))),
          other,
          Grammar.mentioning "the blocking creature" (blocker (\g -> swapped (Grammar.both g (Grammar.before " blocks " single)))),
          Grammar.mentioning "the blocking creature" (blocker (Grammar.both single . Grammar.before " becomes blocked by ")),
          Grammar.mentioning "the attacking creature" (attacker (Grammar.both single . Grammar.before " blocks ")),
          several BlockRole.Blocker " blocks ",
          several BlockRole.Attacker " becomes blocked by ",
          Befalling.noting (\s -> s {Scope.worded = [([Text.pack "that attacking creature"], Trigger.attackingCreature)]}) (Befalling.about [Trigger.attackingCreature] (Grammar.exactly "a creature attacking one of your opponents becomes blocked by two or more creatures" (blocks BlockRole.Attacker (BlockCount.AtLeast 2 (Filter.And [])) (Filter.IsAttackingPlayer (ControllerRelation.Related PlayerRelation.Opponent))))),
          Subject.nothing (Subject.shaped [] (massed BlockRole.Attacker) (Grammar.after Subject.many " become blocked")),
          Subject.nothing (Subject.shaped [] (\f -> TriggerCondition.AnyOf [fighting f, massed BlockRole.Attacker f]) (Grammar.after Subject.many " fight or become blocked")),
          Subject.nothing (Subject.shaped [] (massed BlockRole.Blocker) (Grammar.after Subject.many " block"))
        ]

-- | Two events of the same creature: "attacks or enters attacking", "attacks or
-- blocks while ...".
beset :: Grammar TriggerCondition.TriggerCondition
beset =
  let attacks f = TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue {AttackerTrigger.creature = f})
      enters f = TriggerCondition.Enters (EntersTrigger.matching (Noun.conjunction (Noun.conjuncts f <> [Filter.IsAttacking Nothing])))
      attack = attacks Filter.IsSource
      block = TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Blocker Filter.IsSource BlockCount.Once PairwiseFrame.Source Batching.EachOccurrence Nothing)
      gating c = case (attack, block) of
        (TriggerCondition.Attacks (AttackTrigger.Attacker a), TriggerCondition.Blocks b) -> TriggerCondition.AnyOf [TriggerCondition.Attacks (AttackTrigger.Attacker a {AttackerTrigger.while = Just c}), TriggerCondition.Blocks b {BlockTrigger.while = Just c}]
        _ -> attack
   in Grammar.choice
        [ Subject.shaped [] (\f -> TriggerCondition.AnyOf [attacks f, enters f]) (Grammar.after (Cost.articled Noun.Permanent) " attacks or enters attacking"),
          Scope.rarely (Befalling.attacking (Befalling.own "attack or block" (TriggerCondition.AnyOf [attack, block]))),
          Befalling.about [Target.selfSlot] $
            Grammar.embed
              gating
              (\c -> case c of TriggerCondition.AnyOf [TriggerCondition.Attacks (AttackTrigger.Attacker a), _] -> AttackerTrigger.while a; _ -> Nothing)
              (Grammar.before (Reference.self <> " attacks or blocks while ") Condition.Syntax.condition)
        ]

-- | What a source of damage is, and so what card data says of it.
data Damager
  = -- | The source of the ability.
    Itself
  | -- | What it is attached to.
    Attached
  | -- | Any source of damage at all.
    AnySource
  | -- | A permanent (CR 109.2), said to be on the battlefield.
    OnBattlefield
  | -- | A spell (CR 109.2).
    OnStack
  deriving (Eq, Show)

-- | Whom damage is dealt to.
data Harmed
  = -- | Nobody named.
    Unsaid
  | -- | Players and permanents alike.
    Mixed
  | -- | A player, "that player" after it.
    Person
  | -- | A creature, "that creature" after it.
    Victim
  deriving (Eq, Show)

-- | "Deals 5 or more damage to a player", "deals damage to a Vampire" (CR 120.3).
damaging :: Grammar TriggerCondition.TriggerCondition
damaging =
  let onStack = Filter.IsInZone Zone.Stack
      without f x = Noun.conjunction (List.delete x (Noun.conjuncts f))
      damagers =
        Grammar.choice
          [ Grammar.exactly Reference.self (Itself, Filter.IsSource),
            as Attached Subject.hosted,
            as OnStack (Grammar.partial (\f -> Just (Noun.conjunction (Noun.conjuncts f <> [Subject.yours]))) (\f -> Monad.guard (Foldable.elem Subject.yours (Noun.conjuncts f)) *> Just (without f Subject.yours)) (Grammar.after (Cost.articled Noun.Spell) " you control")),
            as AnySource (Cost.articled Noun.Source),
            as AnySource (Grammar.exactly ("a source you control other than " <> Reference.self) (Filter.And [Subject.yours, Filter.Not Filter.IsSource])),
            as OnBattlefield Subject.one
          ]
      as :: Damager -> Grammar Noun.Conjunct -> Grammar (Damager, Noun.Conjunct)
      as d = Grammar.partial (Just . (,) d) (\(e, f) -> Monad.guard (d == e) *> Just f)
      -- Only a permanent deals combat damage (CR 510.1), which card data leaves out.
      actor kind (d, f) = case d of
        Itself -> ActingPermanent.Self
        OnStack -> ActingPermanent.Matching (Noun.conjunction (Noun.conjuncts f <> [onStack]))
        OnBattlefield | kind /= Just DamageKind.Combat -> ActingPermanent.Matching (Noun.conjunction (Noun.conjuncts f <> [Subject.battlefield]))
        _ -> ActingPermanent.Matching f
      actorOf kind a = case a of
        ActingPermanent.Self -> (Itself, Filter.IsSource)
        ActingPermanent.Matching f
          | f == Subject.host -> (Attached, f)
          | Foldable.elem onStack (Noun.conjuncts f) -> (OnStack, without f onStack)
          | Foldable.elem Subject.battlefield (Noun.conjuncts f) -> (OnBattlefield, without f Subject.battlefield)
          | kind == Just DamageKind.Combat -> (OnBattlefield, f)
          | otherwise -> (AnySource, f)
      amounts =
        Grammar.choice
          [ Grammar.exactly "" (Comparison.AtLeast, 0),
            Grammar.partial (Just . (,) Comparison.AtLeast) (\(c, n) -> Monad.guard (c == Comparison.AtLeast && n > 0) *> Just n) (Grammar.after Grammar.digits " or more "),
            Grammar.partial (Just . (,) Comparison.Exactly) (\(c, n) -> Monad.guard (c == Comparison.Exactly) *> Just n) (Grammar.before "exactly " (Grammar.after Grammar.digits " "))
          ]
      kinds = Grammar.choice [Grammar.exactly "damage" Nothing, Grammar.exactly "combat damage" (Just DamageKind.Combat), Grammar.exactly "noncombat damage" (Just DamageKind.Noncombat)]
      player = DamageRecipient.Player . PlayerRef.Relative
      permanents f t = DamageRecipient.Permanent t f
      plain = permanents (Filter.And [])
      creature = Filter.HasCardType CardType.Creature
      fixed words_ batching rs = Grammar.exactly words_ (Set.fromList rs, batching)
      once = Batching.EachOccurrence
      planeswalker = Filter.HasCardType CardType.Planeswalker
      damageable = [CardType.Battle, CardType.Creature, CardType.Planeswalker]
      -- "A Vampire", "a blocking creature": a creature so described.
      victims batching = Grammar.partial (\f -> Just (Set.singleton (permanents (without f creature) CardType.Creature), batching)) (\(rs, b) -> case Set.toList rs of [DamageRecipient.Permanent CardType.Creature f] | b == batching, f /= Filter.And [] -> Just (if kindred f then f else Noun.conjunction (Noun.conjuncts f <> [creature])); _ -> Nothing)
      kindred f = case f of
        Filter.HasSubtype _ -> True
        Filter.Or fs -> Foldable.all kindred fs
        _ -> False
      described f = Foldable.elem creature (Noun.conjuncts f) || kindred f
      recipients =
        Grammar.choice
          [ fixed "" once [],
            fixed " to a player" once [player PlayerRelation.AnyPlayer],
            fixed " to an opponent" once [player PlayerRelation.Opponent],
            fixed " to another player" once [player PlayerRelation.AnotherPlayer],
            fixed " to you" once [player PlayerRelation.You],
            fixed " to defending player" once [player PlayerRelation.AnyPlayer],
            fixed " to one or more of your opponents" Batching.OneOrMore [player PlayerRelation.Opponent],
            fixed " to one or more permanents and/or players" Batching.OneOrMore [],
            fixed " to a creature" once [plain CardType.Creature],
            Grammar.admitting (\s _ -> Set.notMember planeswalker (Scope.kinds s)) (fixed (" to " <> Reference.self) once [permanents Filter.IsSource CardType.Creature]),
            Grammar.admitting (\s _ -> Set.member planeswalker (Scope.kinds s)) (fixed (" to " <> Reference.self) once [permanents Filter.IsSource CardType.Planeswalker]),
            fixed " to one or more creatures" Batching.OneOrMore [plain CardType.Creature],
            fixed " to a creature or player" once [player PlayerRelation.AnyPlayer, plain CardType.Creature],
            fixed " to a creature or opponent" once [player PlayerRelation.Opponent, plain CardType.Creature],
            fixed " to an opponent or battle" once [player PlayerRelation.Opponent, plain CardType.Battle],
            fixed " to a permanent or player" once (player PlayerRelation.AnyPlayer : fmap plain damageable),
            Grammar.before " to " (victims once (Grammar.admitting (const described) (Cost.articled Noun.Permanent))),
            Grammar.before " to one or more " (victims Batching.OneOrMore (Grammar.admitting (const described) Subject.several))
          ]
      harmed rs = case Set.toList rs of
        [] -> Unsaid
        [DamageRecipient.Player _] -> Person
        [DamageRecipient.Permanent _ Filter.IsSource] -> Unsaid
        [DamageRecipient.Permanent _ _] -> Victim
        _ -> Mixed
      -- What 'Trigger' says already.
      said ((d, f), (((comparison, n), kind), (rs, batching))) =
        comparison == Comparison.AtLeast
          && n == 0
          && batching == once
          && case d of
            Itself -> Set.null rs || Foldable.elem (Set.toList rs) [[player PlayerRelation.AnyPlayer], [player PlayerRelation.Opponent], [plain CardType.Creature]]
            Attached -> Set.null rs || Foldable.elem (Set.toList rs) [[player PlayerRelation.AnyPlayer], [player PlayerRelation.Opponent], [plain CardType.Creature]]
            AnySource | rs == Set.singleton (permanents Filter.IsSource CardType.Creature) -> f == Filter.And []
            AnySource -> not (Set.null rs) && Foldable.elem (Set.toList rs) (fmap (pure . player) [PlayerRelation.AnyPlayer, PlayerRelation.Opponent, PlayerRelation.You]) && Foldable.elem f [Filter.And [], Subject.yours, Subject.theirs, Filter.And [Filter.Not Filter.IsSource, Subject.yours]]
            OnBattlefield -> Foldable.elem (Set.toList rs) (fmap (pure . player) [PlayerRelation.AnyPlayer, PlayerRelation.Opponent, PlayerRelation.You]) || (kind == Just DamageKind.Combat && Foldable.elem (Set.toList rs) [[], [plain CardType.Creature]])
            OnStack -> False
      make (subject, (((comparison, n), kind), (rs, batching))) = TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger (actor kind subject) kind rs comparison (Integer.toNaturalSaturating n) False TriggerFrequency.EveryTime batching False False)
      match c = case c of
        TriggerCondition.DealsDamage t -> Monad.mfilter ((== c) . make) (Just (actorOf (DamageTrigger.kind t) (DamageTrigger.actor t), (((DamageTrigger.comparison t, toInteger (DamageTrigger.amount t)), DamageTrigger.kind t), (DamageTrigger.recipients t, DamageTrigger.batching t))))
        _ -> Nothing
      after_ (a, (_, (rs, batching))) s =
        let dealer = case fst a of
              Itself -> [Target.selfSlot]
              _ -> [Trigger.combatDamager]
            s1 = s {Scope.much = Just (Quantity.InSlot Target.thatMuchSlot), Scope.antecedent = dealer, Scope.befallen = filter (/= Target.selfSlot) dealer}
         in case harmed rs of
              Person -> s1 {Scope.person = Just Trigger.thatPlayer, Scope.whom = Nothing}
              Victim | batching == once -> named a s1 {Scope.antecedent = Monad.guard (fst a == Attached) *> [Target.becameSlot], Scope.kindred = [creature], Scope.befallen = [Target.becameSlot], Scope.called = [], Scope.whom = Nothing}
              Mixed | Set.size rs == 4 && batching == once -> s1 {Scope.person = Just Trigger.thatPlayer}
              _ | fst a == AnySource -> s1 {Scope.called = [Text.pack "source"]}
              _ -> s1
      -- "That Archer", the one dealing it, and "the other creature", the one dealt it.
      named (d, f) s = if d == Itself then s else s {Scope.worded = ([Text.pack "the other creature"], Target.becameSlot) : fmap (\noun -> ([Text.pack "that " <> noun], Trigger.combatDamager)) (filter (/= Text.pack "creature") (Noun.callings f))}
   in Grammar.partial (Just . make) match . Reference.noting after_ . Grammar.admitting (const (not . said)) $
        Grammar.both damagers (Grammar.before " deals " (Grammar.both (Grammar.both amounts kinds) recipients))

-- | "One or more Pirates you control deal damage to your opponents" (CR 603.2c).
damagingPlayers :: Grammar TriggerCondition.TriggerCondition
damagingPlayers =
  let recipients =
        [ ("a player", (PlayerRelation.AnyPlayer, False, False), Befalling.befalling),
          ("your opponents", (PlayerRelation.Opponent, True, False), id),
          ("one or more of your opponents", (PlayerRelation.Opponent, True, False), id),
          ("one of your opponents", (PlayerRelation.Opponent, False, False), Befalling.befalling),
          ("an opponent", (PlayerRelation.Opponent, False, False), Befalling.befalling),
          ("you", (PlayerRelation.You, False, False), id),
          ("a player or battle", (PlayerRelation.AnyPlayer, False, True), id)
        ]
      -- Whether the words say whose the damagers are, all being one player's.
      held f = Foldable.any (\g -> Foldable.elem g (Noun.conjuncts f)) [Subject.yours, Subject.theirs]
      deal (whom, onceForAll, battle) kind f =
        TriggerCondition.PermanentsDealDamageToPlayer
          PermanentsDealDamageToPlayer.MkPermanentsDealDamageToPlayer
            { PermanentsDealDamageToPlayer.filter = f,
              PermanentsDealDamageToPlayer.kind = kind,
              PermanentsDealDamageToPlayer.recipient = whom,
              PermanentsDealDamageToPlayer.oneOrMorePlayers = onceForAll,
              PermanentsDealDamageToPlayer.anyController = not (held f),
              PermanentsDealDamageToPlayer.orBattle = battle,
              PermanentsDealDamageToPlayer.while = Nothing
            }
      one (literal, whom, noted) (word, kind) =
        -- A permanent may deal other damage once it is one no longer.
        noted . damagers $ Subject.shaped (Monad.guard (Maybe.isNothing kind) *> [Subject.battlefield]) (deal whom kind) (Grammar.after Subject.many (" deal " <> word <> " to " <> literal))
      kinds = [("damage", Nothing), ("combat damage", Just DamageKind.Combat)]
      -- "Those creatures", the ones dealing it.
      damagers = Befalling.noting (\s -> s {Scope.antecedent = [SlotName.MkSlotName (Text.pack "thoseDamagers")], Scope.befallen = [], Scope.plural = True})
   in Grammar.choice (one <$> recipients <*> kinds)

-- | "~ is dealt 3 or more damage", "one or more opponents are dealt noncombat
-- damage".
damaged :: Grammar TriggerCondition.TriggerCondition
damaged =
  let dealt kind recipient = PermanentIsDealtDamage.MkPermanentIsDealtDamage (DealtDamage.MkDealtDamage recipient kind Nothing) Batching.OneOrMore False False 0 TriggerFrequency.EveryTime
      kinds = [("damage", Nothing), ("combat damage", Just DamageKind.Combat), ("noncombat damage", Just DamageKind.Noncombat)]
      least_ =
        Befalling.about [Target.selfSlot] $
          Grammar.embed
            (\n -> TriggerCondition.IsDealtDamage (dealt Nothing ActingPermanent.Self) {PermanentIsDealtDamage.atLeast = Integer.toNaturalSaturating n})
            (\c -> case c of TriggerCondition.IsDealtDamage t -> Just (toInteger (PermanentIsDealtDamage.atLeast t)); _ -> Nothing)
            (Grammar.before (Reference.self <> " is dealt ") (Grammar.after Grammar.digits " or more damage"))
      opponents (word, kind) =
        fmap
          (\whom -> Grammar.exactly (whom <> " are dealt " <> word) (TriggerCondition.PlayerIsDealtDamage (PlayerIsDealtDamage.watching (DealtDamage.MkDealtDamage (PlayerScope.Related PlayerRelation.Opponent) kind Nothing)) {PlayerIsDealtDamage.batching = Batching.OneOrMore}))
          ["one or more opponents", "one or more of your opponents"]
      exceeding (word, kind) = Subject.nothing (Subject.shaped [] (\f -> TriggerCondition.IsDealtDamage (dealt kind (ActingPermanent.Matching f)) {PermanentIsDealtDamage.excess = True, PermanentIsDealtDamage.wholeBatch = True}) (Grammar.after Subject.many (" are dealt excess " <> word)))
   in Befalling.amounting . Grammar.choice $ (least_ : foldMap opponents kinds) <> fmap exceeding kinds <> [Befalling.own "is dealt noncombat damage" (TriggerCondition.IsDealtDamage (dealt (Just DamageKind.Noncombat) ActingPermanent.Self))]
