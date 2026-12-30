{-# LANGUAGE Safe #-}

-- | CR 701.54, "the Ring tempts you": the Ring-bearer designation, the emblem
-- named The Ring, and the count of how often a player has been tempted.
--
-- Both are named by a rule number, so casing on either here is casing on the
-- RULEBOOK, never on an EFFECT's identity.
--
-- The Ring-bearer is a designation A PERMANENT has (CR 701.54b), so it rides
-- Object.ringBearerFor, where the monarch, a player's (CR 726.1), is a
-- GameState field. The count rides Player.ringTemptations.
module Parun.Engine.Ring where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Event.Mint as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Mint as Mint
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.AttackCount as AttackCount
import qualified Parun.Types.AttackMeasure as AttackMeasure
import qualified Parun.Types.AttackTrigger as AttackTrigger
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.BlockCount as BlockCount
import qualified Parun.Types.BlockRole as BlockRole
import qualified Parun.Types.BlockTrigger as BlockTrigger
import qualified Parun.Types.CantBeBlockedBy as CantBeBlockedBy
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.CombatRestriction as CombatRestriction
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.CountedDiscard as CountedDiscard
import qualified Parun.Types.Counterability as Counterability
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamageRecipient as DamageRecipient
import qualified Parun.Types.DamageTrigger as DamageTrigger
import qualified Parun.Types.DeclarationTrigger as DeclarationTrigger
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.LifeLoss as LifeLoss
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Onset as Onset
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.PairwiseFrame as PairwiseFrame
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.Sacrificer as Sacrificer
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Zone as Zone

-- CR 701.54c: the emblem's name, and the whole of CR 701.54c's presence test.
-- CR 114.3's "most emblems also have no name" is the rule making room for this
-- one to have one.
theRingName :: CardName.CardName
theRingName = CardName.MkCardName (Text.pack "The Ring")

-- | CR 701.54c: the emblem named The Ring, as the card whose abilities it is,
-- every field but those and the name at its empty value (CR 114.3). Minted here
-- because its text is printed in the comprehensive rules, not on a card.
--
-- The base ability is one sentence in two places: "your Ring-bearer is
-- legendary" is `theRingIsLegendary`, and "can't be blocked by creatures with
-- greater power" is `theRingCantBeBlockedByGreaterPower`, since CR 613.11 puts
-- a combat restriction outside the layers. Both work from the command zone (CR
-- 114.4) through Parun.Engine.Vanguard.functionsFromCommandZone.
--
-- CR 701.54c's three remaining sentences each say that at N temptations the
-- emblem HAS an ability, so its ability set is a function of the count; `tempt`
-- re-mints the card at every temptation.
--
-- The three-temptation tier also declares a CR 603.7 delayed ability, gated on
-- the same threshold. The count never falls, so an entry one temptation armed
-- is still declared at every later re-mint: every armed name stays declared.
theRingEmblem :: Natural.Natural -> Card.Card
theRingEmblem temptations =
  Card.MkCard
    { Card.layout = Layout.Normal,
      Card.synthetic = False,
      Card.faces =
        NonEmpty.singleton
          Face.MkFace
            { Face.name = theRingName,
              Face.oracleText = Nothing,
              Face.manaCost = Nothing,
              Face.typeLine = TypeLine.empty,
              Face.power = Nothing,
              Face.toughness = Nothing,
              Face.loyalty = Nothing,
              Face.defense = Nothing,
              Face.startingIntensity = Nothing,
              Face.vanguard = Nothing,
              Face.canBeYourCommander = False,
              Face.claimsStartingPlayer = False,
              Face.additionalHand = Nothing,
              Face.startingHandSize = Nothing,
              Face.anteOnly = False,
              Face.circlesTwo = False,
              Face.deckLimit = Nothing,
              Face.deckRules = Set.empty,
              Face.pregameExile = Nothing,
              Face.draftAbilities = [],
              Face.countsAsNamedFor = Set.empty,
              Face.keywords = Map.empty,
              Face.colorIndicator = Set.empty,
              Face.characteristicPT = Nothing,
              Face.characteristicColors = Nothing,
              Face.staticAbilities = [theRingIsLegendary],
              Face.spell = Face.defaultSpell,
              Face.activatedAbilities = [],
              Face.replacementEffects = [],
              -- CR 701.54c's second and fourth sentences, each only once its own
              -- threshold is met: "as long as the Ring has tempted that player N
              -- or more times, it has ...". Written as the rule's own inequality
              -- rather than an equality, so a further temptation does not take an
              -- ability away again, and in the rule's own order -- CR 603.3b lets
              -- the controller order a batch, so nothing rides on it, but the
              -- printed order is the one a reader can check.
              Face.triggeredAbilities =
                (if temptations >= 2 then [theRingLootsOnAttack] else [])
                  <> (if temptations >= 3 then [theRingSacrificesTheBlocker] else [])
                  <> (if temptations >= 4 then [theRingDrainsOnCombatDamage] else []),
              Face.delayedAbilities =
                if temptations >= 3
                  then Map.singleton theRingBlockerSacrificeName theRingBlockerSacrifice
                  else Map.empty,
              Face.lentKeywords = [],
              Face.rooms = Seq.empty,
              Face.dungeonEntryQuality = Nothing,
              Face.castingPermissions = [],
              Face.castingRestrictions = [],
              Face.enchant = [],
              Face.counterability = Counterability.Counterable,
              Face.copyability = Copyability.Copyable,
              Face.castingCosts = CastingCosts.none,
              Face.modeCosts = Map.empty,
              Face.modeChooser = PlayerRelation.You,
              Face.maximumX = [],
              Face.minimumX = 0,
              Face.definedX = Nothing,
              Face.chosenPlayer = Nothing,
              Face.playerAbilities = [],
              Face.blockRequirements = [],
              Face.blockPermissions = [],
              Face.attackRequirements = [],
              Face.combatRestrictions = [theRingCantBeBlockedByGreaterPower],
              Face.objectRestrictions = [],
              Face.untapRestrictions = [],
              Face.attachRestrictions = [],
              Face.counterRestrictions = [],
              Face.keywordCostRestrictions = [],
              Face.targetRestrictions = [],
              Face.rulePermissions = [],
              Face.activationProhibitions = [],
              Face.entryRestrictions = [],
              Face.attackCosts = [],
              Face.blockCosts = [],
              Face.counterLimits = [],
              Face.mulliganActions = [],
              Face.openingHandActions = [],
              Face.gameStartActions = [],
              Face.specialActions = []
            }
    }

-- | CR 701.54e's "is your Ring-bearer", as a Filter; the battlefield conjunct
-- is supplied by Affected.Matching and TriggerCondition.DealsDamage themselves.
-- "You" is CR 109.5's, the emblem's controller (CR 114.2). The control conjunct
-- is the RULE (CR 701.54e), not belt-and-braces.
--
-- ONE binding for every one of the emblem's abilities, so they cannot drift
-- apart.
--
-- No creature-ness conjunct: CR 701.54a ends the designation only when another
-- creature takes it or another player gains control. A Ring-bearer turned into
-- a land by Song of the Dryads is a legendary land.
yourRingBearer :: Filter.Filter Keyword.Keyword
yourRingBearer =
  Filter.And
    [ Filter.IsRingBearer,
      Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
    ]

-- | CR 701.54c's two-temptation sentence: "Whenever your Ring-bearer attacks,
-- draw a card, then discard a card."
--
-- AttackTrigger.Declaration's AttackCount is CR 508.3c, once per DECLARATION,
-- where the sentence is CR 508.3a's, once per creature. The two coincide HERE
-- because a player has at most one Ring-bearer (CR 701.54a), which
-- `designate`'s scoped clear enforces and `yourRingBearer` reads.
--
-- The draw and the discard are two effects of ONE clause, in that order, so the
-- discard reads the hand the draw just filled.
theRingLootsOnAttack :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)
theRingLootsOnAttack =
  let draw = Effect.Draw (Draw.MkDraw (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 1) Nothing Nothing Nothing Nothing False)
      discard =
        Effect.Discard
          ( Discard.Counted
              CountedDiscard.MkCountedDiscard
                { CountedDiscard.player = PlayerRef.Relative PlayerRelation.You,
                  CountedDiscard.quantity = Quantity.Literal 1,
                  CountedDiscard.discarded = Nothing,
                  CountedDiscard.revealed = False
                }
          )
   in Mint.trigger
        ( TriggerCondition.Attacks
            ( AttackTrigger.Declaration
                DeclarationTrigger.MkDeclarationTrigger
                  { DeclarationTrigger.player = PlayerRelation.You,
                    DeclarationTrigger.attackers = Just (AttackCount.MkAttackCount AttackMeasure.Creatures 1 yourRingBearer),
                    DeclarationTrigger.frequency = TriggerFrequency.EveryTime,
                    DeclarationTrigger.while = Nothing,
                    DeclarationTrigger.batching = Batching.EachOccurrence
                  }
            )
        )
        (Seq.fromList [draw, discard])

-- CR 701.54c's three-temptation sentence names the delayed ability it creates.
-- Face.delayedAbilities files it under this name and Effect.ArmDelayedTrigger arms
-- it by the same one.
theRingBlockerSacrificeName :: AbilityName.AbilityName
theRingBlockerSacrificeName = AbilityName.MkAbilityName (Text.pack "sacrifice the blocking creature")

-- | CR 701.54c's three-temptation sentence: "Whenever your Ring-bearer becomes
-- blocked by a creature, the blocking creature's controller sacrifices it at
-- end of combat."
--
-- CR 509.3d's TriggerCondition.Blocks, one trigger per BLOCKER, read by a
-- BYSTANDER: the emblem is neither creature, so the attacker's Filter is
-- `yourRingBearer`, and the blocker's admits any. The blocker reaches the
-- payload through Binding.blockingCreature, which Event.eventBindings stamps
-- off the same event.
--
-- The sacrifice is DELAYED: this trigger's whole effect is to arm
-- theRingBlockerSacrifice below, which CR 603.7c's captured environment carries
-- the blocker to.
theRingSacrificesTheBlocker :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)
theRingSacrificesTheBlocker =
  let effect =
        Effect.ArmDelayedTrigger
          ArmDelayedTrigger.MkArmDelayedTrigger
            { ArmDelayedTrigger.name = theRingBlockerSacrificeName,
              -- CR 603.7a's floor: the ability watches for the end of combat from
              -- the moment it is created, rule 701.54c naming no later turn.
              ArmDelayedTrigger.onset = Onset.Immediately,
              -- CR 603.7b's default, spelled as the absence that rule words it as:
              -- "at end of combat" states no duration, so it fires once.
              ArmDelayedTrigger.duration = Nothing,
              ArmDelayedTrigger.ability = Nothing,
              ArmDelayedTrigger.boon = Nothing
            }
   in Mint.trigger (TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Attacker yourRingBearer (BlockCount.EachCreature (Filter.And [])) PairwiseFrame.Source Batching.EachOccurrence Nothing)) (Seq.singleton effect)

-- | CR 603.7 / 701.54c: the delayed half of the sentence above -- at end of
-- combat, the blocking creature is sacrificed.
--
-- Effect.Sacrifice (CR 701.21a) reads the controller off the permanent, so a
-- blocker that changed hands since the block is sacrificed by whoever holds it
-- then.
--
-- @Relative AnyPlayer@ rather than @Relative You@: rule 701.54c says "at end of
-- combat" and names no player's turn, and CR 603.7b's once-ness comes from the
-- delayed store.
theRingBlockerSacrifice :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)
theRingBlockerSacrifice =
  Mint.trigger
    ( TriggerCondition.StepBegins
        StepBegins.MkStepBegins
          { StepBegins.ordinal = Nothing,
            StepBegins.phase = Phase.Combat CombatStep.EndOfCombat,
            StepBegins.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)
          }
    )
    (Seq.singleton (Effect.Sacrifice SacrificeEffect.MkSacrificeEffect {SacrificeEffect.ref = ObjectRef.InSlot Binding.blockingCreature, SacrificeEffect.sacrificer = Sacrificer.PermanentController, SacrificeEffect.sacrificed = Nothing, SacrificeEffect.permanents = Nothing}))

-- | CR 701.54c's four-temptation sentence: "Whenever your Ring-bearer deals
-- combat damage to a player, each opponent loses 3 life."
--
-- TriggerCondition.DealsDamage is here a BYSTANDER condition, the emblem not
-- being the damager: its Filter is read against the DAMAGER with the trigger's
-- controller as CR 109.5's perspective, so `yourRingBearer`'s "your" lands on
-- the tempted player. PlayerRef's Relative Opponent is read against that same
-- controller, NOT against the player who was dealt the damage.
--
-- "Each opponent" is a regression fence, not proved: Parun.RingSpec's boards
-- have two players, where it and "the defending player" are one seat.
theRingDrainsOnCombatDamage :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)
theRingDrainsOnCombatDamage =
  let effect =
        Effect.LoseLife
          ( LifeLoss.MkLifeLoss
              (PlayerRef.Relative PlayerRelation.Opponent)
              (Quantity.Literal 3)
              LifeLossCause.ByEffect
              Nothing
          )
   in -- No intervening "if" (CR 603.4): rule 701.54c gives the emblem the ability
      -- or does not, and an ability that exists and declines to trigger is a
      -- different thing.
      Mint.trigger
        ( TriggerCondition.DealsDamage
            DamageTrigger.MkDamageTrigger
              { DamageTrigger.actor = ActingPermanent.Matching yourRingBearer,
                DamageTrigger.kind = Just DamageKind.Combat,
                DamageTrigger.recipients = Set.singleton (DamageRecipient.Player (PlayerRef.Relative PlayerRelation.AnyPlayer)),
                DamageTrigger.comparison = Comparison.AtLeast,
                DamageTrigger.amount = 0,
                DamageTrigger.perRecipient = False,
                DamageTrigger.frequency = TriggerFrequency.EveryTime,
                DamageTrigger.batching = Batching.EachOccurrence
              }
        )
        (Seq.singleton effect)

-- | CR 701.54c's first clause, "Your Ring-bearer is legendary", as the emblem's
-- one static ability. One AddSupertype, since CR 205.4b has a supertype gained
-- and never set.
theRingIsLegendary :: StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Card)
theRingIsLegendary =
  StaticAbility.MkStaticAbility
    { StaticAbility.affected = Affected.Matching yourRingBearer,
      StaticAbility.condition = Nothing,
      -- CR 113.6b: the emblem's ability states no zone, so CR 114.4's command
      -- zone -- the default gatherGiven's emblem walk supplies -- stands.
      StaticAbility.functionsFrom = Set.empty,
      -- CR 604.2 as written: the emblem's ability is not a card's text saying
      -- its effect outlives the emblem, and CR 114.1 keeps the emblem in the
      -- command zone anyway.
      StaticAbility.lingers = Nothing,
      StaticAbility.name = Nothing,
      StaticAbility.characteristicDefining = False,
      StaticAbility.modifications = NonEmpty.singleton (Modification.AddSupertype Supertype.Legendary)
    }

-- | CR 701.54c's second clause, "and can't be blocked by creatures with greater
-- power", as the emblem's one combat restriction, over theRingIsLegendary's
-- affected set.
--
-- A blocker of EQUAL power blocks legally. The source the power is compared
-- against is the Ring-bearer, supplied by
-- Parun.Engine.CombatRestriction.cantBeBlockedBy, since the emblem has no power
-- (CR 114.3).
theRingCantBeBlockedByGreaterPower :: CombatRestriction.CombatRestriction
theRingCantBeBlockedByGreaterPower =
  CombatRestriction.CantBeBlockedBy
    CantBeBlockedBy.MkCantBeBlockedBy
      { CantBeBlockedBy.affected = Affected.Matching yourRingBearer,
        CantBeBlockedBy.blockers = Filter.Measures (Measures.MkMeasures Measure.Power Comparison.GreaterThan (Operand.OfSource Measure.Power)),
        CantBeBlockedBy.frame = PairwiseFrame.Counterpart,
        CantBeBlockedBy.unless = Nothing,
        -- CR 116.2d names an ability a face's own text grants a permission on, and
        -- rule 701.54c's sentence is the rulebook's rather than a card's, so there
        -- is nothing here to be referred to.
        CantBeBlockedBy.name = Nothing,
        CantBeBlockedBy.amount = Nothing
      }

-- CR 701.54c: this player's emblems named The Ring. By NAME, the rule's own
-- test: comparing the whole card would fail once a new temptation count changes
-- `theRingEmblem`'s abilities.
--
-- zoneMembers slices the command zone by OWNER, who is also an emblem's
-- controller (CR 114.2).
theRings :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
theRings pid gs =
  let named oid = fmap Face.name (Game.faceOf oid gs) == Just theRingName
   in filter named (Game.zoneMembers Zone.Command pid gs)

-- CR 701.54c: does this player already have an emblem named The Ring?
hasTheRing :: PlayerId.PlayerId -> GameState.GameState -> Bool
hasTheRing pid gs = not (Foldable.null (theRings pid gs))

-- CR 701.54c: how many times the Ring has tempted this player. Zero for a player
-- not in the game, which no caller here reaches.
temptationsOf :: PlayerId.PlayerId -> GameState.GameState -> Natural.Natural
temptationsOf pid gs = maybe 0 Player.ringTemptations (Map.lookup pid (GameState.players gs))

-- CR 701.54c's three "as long as" sentences, applied: rewrite this player's
-- emblem to the card their CURRENT temptation count entitles them to. A rewrite
-- of the existing object's Source.OfEmblem card, so CR 613.7a's entry timestamp
-- and the object's identity both survive.
refreshTheRing :: PlayerId.PlayerId -> Game.Type.Game ()
refreshTheRing pid =
  State.modify' $ \gs ->
    let card = theRingEmblem (temptationsOf pid gs)
        -- Interned rather than carried (#1592). Game.intern is idempotent, so a
        -- refresh that finds the same tier reuses that tier's id; a new tier
        -- mints one, which is what makes the emblem's four incarnations four
        -- entries rather than one mutated in place.
        (printingId, interned) = Game.intern (Printing.ofCard card) gs
        rewrite :: ObjectId.ObjectId -> Map.Map ObjectId.ObjectId Object.Object -> Map.Map ObjectId.ObjectId Object.Object
        rewrite = Map.adjust (Game.setSource (Source.OfEmblem printingId))
     in interned {GameState.objects = Foldable.foldr rewrite (GameState.objects interned) (theRings pid interned)}

-- CR 701.54a: this creature becomes that player's Ring-bearer, and whatever
-- carried the mark for THIS player loses it. Never a blanket clear: two players
-- each have their own Ring-bearer.
--
-- Sweeps every object rather than only the battlefield, so "at most one per
-- player" does not depend on Object.newIncarnation having cleared a permanent
-- that left (CR 400.7).
designate :: PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
designate pid oid =
  State.modify' $ \gs ->
    let unmark o = if Object.ringBearerFor o == Just pid then o {Object.ringBearerFor = Nothing} else o
        mark o = o {Object.ringBearerFor = Just pid}
     in gs {GameState.objects = Map.adjust mark oid (fmap unmark (GameState.objects gs))}

-- | CR 701.54: the Ring tempts a player, in the order CR 701.54c fixes -- the
-- emblem BEFORE the choice.
--
-- Runs to the end whatever happens in the middle (CR 701.54d): a player
-- controlling no creature is tempted, gets the emblem, designates nothing, and
-- still has their count go up, which is why the count is bumped unconditionally
-- at the end.
--
-- Asked through Game.chooseAmong over an ascending candidate list, so a
-- transcript is deterministic. Creature-ness is the PROJECTED question (CR
-- 613.1d), so an Opalescence'd enchantment is a legal choice.
--
-- CR 701.54d's GameEvent.PlayerActed goes in beside the count, so the two
-- cannot come apart. data/scenarios/ring's "CR 701.54d a player with no
-- creatures is still tempted" proves the EVENT is recorded on such a board.
-- That it reaches a trigger there is not proved: the pool's one observer
-- (Nazgul) is itself a creature its controller would have to choose.
tempt :: PlayerId.PlayerId -> Game.Type.Game ()
tempt pid = do
  gs0 <- State.get
  -- CR 701.54c, first: the emblem, and only if they have none. Minted at the
  -- count they have BEFORE this temptation, which refreshTheRing below then
  -- raises -- the emblem arrives before the choice, and this temptation has not
  -- been completed (CR 701.54d) until the choice is made.
  Monad.unless (hasTheRing pid gs0) (Monad.void (Event.createEmblem pid (theRingEmblem (temptationsOf pid gs0))))
  gs1 <- State.get
  let candidates = List.sort (filter (\oid -> Projection.isCreatureOf oid gs1) (Projection.controls pid gs1))
  -- CR 701.54d: an impossible choice is not a failed temptation, so no
  -- creature designates nothing. Rule 701.54a is not a "may".
  chosen <- Game.chooseAmong Prompt.ChooseRingBearer pid candidates
  -- CR 701.54a: the choice itself, which "whenever you choose a creature as your
  -- Ring-bearer" watches: only where a creature was chosen, the one already
  -- the Ring-bearer included (Call of the Ring's ruling).
  Foldable.for_ chosen $ \oid -> do
    designate pid oid
    State.modify' (Event.recordEvent (GameEvent.PermanentActed (PermanentActed.MkPermanentActed PermanentAction.ChosenAsRingBearer oid Nothing Nothing [] Nothing)))
  -- CR 701.54d: the temptation itself, which is what a count of temptations
  -- counts and what a "Whenever the Ring tempts you" ability triggers on.
  State.modify'
    ( \g ->
        Event.recordAct
          PlayerAction.TemptedByRing
          pid
          g
            { GameState.players =
                Map.adjust (\p -> p {Player.ringTemptations = Player.ringTemptations p + 1}) pid (GameState.players g)
            }
    )
  -- CR 701.54c's "as long as", re-read against the count this temptation just
  -- raised: the emblem gains a tier the moment its threshold is crossed.
  refreshTheRing pid

-- | CR 701.54a's SECOND ending: "until ... another player gains control of it".
-- Lift the designation from every permanent whose controller is no longer the
-- player it was designated for.
--
-- A SAMPLE of derived state: control is computed by CR 613.1b's layer 2, so
-- nothing announces a change to it, while this designation is stored. Run after
-- every action of a resolution (Resolve.Common.observeAction) and at every
-- settle, so a control change undone by a later instruction still ends the
-- designation (the scenario
-- cr-701-54a-calming-verse-ends-a-ring-bearer-bob-controls-between-its-instructions).
-- Inside one action `yourRingBearer` asks CR 701.54e's "under your control"
-- too, so a mark not yet lifted answers False; Parun.RingSpec pins that window.
--
-- ONLY EVER CLEARS: a creature borrowed and handed back (Act of Treason) is not
-- the Ring-bearer again when it comes home. Reading "under your control" at
-- each use instead of clearing here would give it back.
--
-- The DESIGNATED permanents are gathered first, off a stored field, and the
-- control read happens only if there are any, so a board with no Ring-bearer
-- pays one battlefield walk and no projection (#200). Reports whether it
-- cleared any mark.
endOnControlChange :: Game.Type.Game Bool
endOnControlChange = do
  gs <- State.get
  let marked =
        Maybe.mapMaybe
          (\oid -> fmap ((,) oid) (Game.lookupObject oid gs >>= Object.ringBearerFor))
          (Set.toList (GameState.battlefield gs))
  let grants = Projection.controlGrants gs
      lapsed = filter (\(oid, p) -> Projection.controllerOfGiven grants oid gs /= Just p) marked
  Monad.unless (Foldable.null lapsed) $
    State.put gs {GameState.objects = Foldable.foldr (Map.adjust (\o -> o {Object.ringBearerFor = Nothing}) . fst) (GameState.objects gs) lapsed}
  pure (not (Foldable.null lapsed))
