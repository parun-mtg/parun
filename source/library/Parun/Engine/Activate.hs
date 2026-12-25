{-# LANGUAGE Safe #-}

module Parun.Engine.Activate where

import Control.Monad ((>=>))
import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Activatable as Activatable
import qualified Parun.Engine.ActivationRestriction as ActivationRestriction
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.CostAdjustments as CostAdjustments.Engine
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Caused as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Reveal as Event
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Fragmented as Fragmented
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Players as Players
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Referent as Referent
import qualified Parun.Engine.Resolve.Common as Resolve
import qualified Parun.Engine.Resolve.Effect as Resolve
import qualified Parun.Engine.Resolve.Slots as Slots
import qualified Parun.Engine.Target as Target
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.Announcement as Announcement
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.CandidateCost as CandidateCost
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Completion as Completion
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostStep as CostStep
import qualified Parun.Types.Crewing as Crewing
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Instructed as Instructed
import qualified Parun.Types.InstructedAct as InstructedAct
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.ManaPayment as ManaPayment
import qualified Parun.Types.Modal as Modal.Type
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Payment as Payment
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerSlot as PlayerSlot
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Result as Result
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.RevealWindow as RevealWindow
import qualified Parun.Types.Saddling as Saddling
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StackedAbility as StackedAbility
import qualified Parun.Types.StaticRead as StaticRead
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Undoing as Undoing
import qualified Parun.Types.XDecision as XDecision
import qualified Parun.Types.Zone as Zone

-- CR 602.2a: an ability activated from a hidden zone reveals the card that has
-- it (CR 701.20a). Note what the rule does NOT say: there is no qualifier about
-- the cost. The "cost that can't be paid while the object is on the battlefield"
-- clause people remember is CR 113.6j, which is about where an ability FUNCTIONS.
--
-- The revealer is the activating player. CR 602.2a is worded passively and names
-- nobody, but the hidden zone being read is theirs -- CR 400.3 puts every card in
-- a hand in its owner's, and Activatable.activatorOf gives a card in a hand to that
-- owner precisely because CR 108.4 leaves it with no controller.
--
-- Reaches exactly the hand today: abilitiesFor serves the battlefield, the hand,
-- the graveyard and the command zone and answers [] elsewhere -- and of those
-- four only a hand is hidden (CR 400.2 names the graveyard and the command zone
-- among the public zones), so the library offers
-- nothing to activate, and mana abilities never reach this function (CR 605.3b
-- keeps them off the stack).
--
-- This reveal is also what CR 702.49a's and CR 702.57a's "Reveal this card from
-- your hand" come to: rule 602.2a fires on the same activation and rule 701.20a
-- gives the two one duration, so paying CostComponent.RevealThis reveals nothing.
--
-- Answers whether it revealed, so the caller can stamp CR 701.20a's duration
-- once the ability's stack object exists: `revealWindowFor`.
revealIfHidden :: PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game Bool
revealIfHidden pid srcId = do
  gs <- State.get
  case fmap Object.zone (Game.lookupObject srcId gs) of
    Just zone | Game.isHiddenZone zone -> do
      Event.reveal RevealCause.Ordinary pid srcId
      pure True
    _ -> pure False

-- How long CR 602.2a's reveal lasts. CR 701.20a: until the ability leaves the
-- stack, which is CR 702.49b's ninjutsu window too. CR 702.57b: a forecast card
-- stays revealed while this upkeep lasts, or until it leaves its hand, which
-- ends the window anyway (CR 400.7).
revealWindowFor :: ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> ObjectId.ObjectId -> GameState.GameState -> RevealWindow.RevealWindow
revealWindowFor ability abilId gs = case ActivatedAbility.keyword ability of
  Just Keyword.Type.Forecast -> RevealWindow.DuringUpkeep (TurnRegisters.turnNumber (GameState.turn gs))
  _ -> RevealWindow.WhileOnStack abilId

-- The no-subgame activation (every test that activates directly): a triggered
-- mana ability that plays a subgame while the cost is paid would draw. Engine's
-- live loop uses activateAbilityWith.
activateAbility :: PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Game.Type.Game ()
activateAbility pid srcId ability = Monad.void (activateAbilityWith (const False) Resolve.noSubgame pid srcId ability)

-- CR 602.2: announce the activation, revealing the card if it is coming from a
-- hidden zone (602.2a), put the ability on the stack (a fresh OfAbility object),
-- then walk CR 601.2b-i as CR 602.2b sends it -- choose modes, announce the value
-- of X, announce the hybrid and Phyrexian symbols (CR 118.13a), stamp targets,
-- pay -- and keep priority (117.3c). Reject-not-repair on an illegal mode or
-- target answer.
--
-- An announced X can lose the activation all by itself: enumeration measures the
-- cost at the least X the ability permits, and the value the player names is theirs to
-- name freely. See the gate below.
--
-- `before` is the pre-announcement state and is the ONLY thing the rejection
-- paths restore to, which is what puts CR 602.2a's reveal inside the rollback:
-- an activation the engine refused revealed nothing, and must leave no reveal
-- in the log claiming otherwise. Everything else reads `gs`, the state as of the
-- announcement.
--
-- `runSubgame` is the injected nested-game runner, for a subgame a triggered
-- mana ability starts while the cost is paid (CR 605.4a). `refused` names the
-- completions CR 733.3 forbids (Parun.Engine.Fragmented.forbidden). Answers
-- how a completed activation was announced and paid, and Nothing for one
-- rejected.
activateAbilityWith :: (Completion.Completion -> Bool) -> Game.Type.Game Result.Result -> PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Game.Type.Game (Maybe Completion.Completion)
activateAbilityWith refused runSubgame pid srcId ability = Event.announcing . Event.activating $ do
  before <- State.get
  -- CR 602.2a's own order: the reveal is part of announcing, and so precedes
  -- the ability becoming an object on the stack (the rest of that same rule).
  revealed <- revealIfHidden pid srcId
  gs <- State.get
  let (abilId, gs1) = Game.freshObjectId gs
      (ts, gs2) = Game.freshTimestamp gs1
      obj =
        Object.newSettled
          pid
          ( Source.OfAbility
              ActivatedAbilitySource.MkActivatedAbilitySource
                { ActivatedAbilitySource.source = srcId,
                  ActivatedAbilitySource.ability = ability,
                  ActivatedAbilitySource.delayed = Projection.delayedSnapshotOf srcId gs,
                  -- CR 607.5: the pair the ability belongs to, as it is announced.
                  ActivatedAbilitySource.acquisition = Game.acquisitionFor (ActivatedAbility.name ability) srcId gs
                }
          )
          Zone.Stack
          ts
      onStack = Game.putOnStack (Bookkeeping.nextEventGroup (GameState.bookkeeping gs2)) abilId gs2 {GameState.objects = Map.insert abilId obj (GameState.objects gs2)}
      decider = Decide.deciderFor pid gs
      -- CR 602.2b/700.2a, mirroring Cast.castSpell's mode block: a selection with
      -- one answer is FORCED, unprompted -- every single-mode ability is exactly
      -- {ModeIndex 0}. A real choice issues ChooseModes. Modal.forcedSelection is
      -- what tells the two apart, CR 700.2d's exception included.
      --
      -- CR 700.2a: a mode an earlier activation chose and the modal remembers
      -- can't be chosen, as an unfillable one can't. Keyed as printed (CR
      -- 612.1), as Engine.placeBorne keys a trigger's. data/scenarios'
      -- three-bowls-of-porridge-offers-only-modes-it-hasnt-chosen proves it.
      legalUnder announced = Set.difference (Target.fillableModes StackObjectKind.ActivatedAbility (ActivatedAbility.name ability) (Target.requirementsOf Map.empty (ActivatedAbility.modal ability)) (Just pid) announced srcId Map.empty (ActivatedAbility.modal ability) gs) (Target.rememberedModes memoryKey (ActivatedAbility.modal ability) srcId gs)
      memoryKey = fmap StackedAbility.Activated (Projection.activatedAbilityKey srcId gs ability)
      selection = Modal.Type.selection (ActivatedAbility.modal ability)
      -- CR 601.2e via CR 602.2b: an illegal proposal returns to `before`.
      reject = Nothing <$ (State.put before >> Game.noteUndoing pid Undoing.IllegalProposal)
      -- CR 601.2f's reductions can name the KIND of ability (Fluctuator's
      -- "cycling abilities"), so every totalling below is asked with this
      -- ability's provenance -- the two gates and the payment alike, or a
      -- reduction the gate withheld could still be applied when the cost is
      -- paid. Read off the ability's own stamp, so the answer does not depend on
      -- the zone its source is in when this is asked.
      stamp = ActivatedAbility.keyword ability
      -- CR 605.1a / 606.2 / 107.5: the ability's facts off its PRINTED cost
      -- (Game.abilityFacts), asked by both gates and the payment alike, so a
      -- cost criterion reads one ability whichever cost is measured.
      facts = Game.abilityFacts AbilityKind.NonManaAbility (Just ability)
      -- The mana this activation may be paid with, asked by both gates and the
      -- payment alike (ActivationRestriction.SpendOnly, SpendOnlyOnX).
      spendable = ActivationRestriction.spendable srcId (ActivatedAbility.restrictions ability) gs
      -- CR 602.2b / 601.2i: the activation as it is recorded once activated,
      -- and as a move made while it is under way records it (Market Gnome).
      activation = Game.activationBy AbilityKind.NonManaAbility pid (Just abilId) srcId (Just ability)
  State.put (Event.nowActivating activation onStack)
  -- Stamped before the cost is paid, so every prompt from here on is asked with
  -- the card revealed. Inside the rollback: every rejection restores `before`.
  Monad.when revealed (Event.stampReveal (revealWindowFor ability abilId gs) srcId)
  -- CR 601.2d: which permanent the cost unattaches, where a division reads it
  -- (Cost.unattachChoices), offered only those the activation could be announced
  -- and paid with (Activatable.announceable): one of mana value 0 leaves nothing
  -- to divide, and one the mana must take can't be unattached. Ahead of the
  -- modes, whose targets read it. The scenarios
  -- captain-america-first-avenger-divides-the-chosen-equipment-s-mana-value and
  -- captain-america-first-avenger-does-not-divide-for-an-equipment-its-mana-would-take
  -- prove it.
  mUnattached <-
    Game.chooseAmong
      (\asked chooser offered -> Prompt.ChoosePermanent asked chooser srcId offered Seq.empty Nothing)
      pid
      (Maybe.catMaybes (if Cost.dividesByUnattached ability then Activatable.announceable pid srcId ability gs else []))
  let unattachedSeed = foldMap Activatable.unattachSeed mUnattached
      legal = legalUnder unattachedSeed
      -- CR 601.2h: the cost is then paid with that one.
      costsFor = Activatable.costsUnattaching mUnattached (PlayerEffect.applying pid gs) pid srcId ability gs
  -- Sorted on the way in, for the reason Cast.castProposed gives: printed order
  -- (CR 608.2c), with a repeated mode's instances adjacent (CR 700.2d).
  chosenModes <- case Modal.forcedSelection legal selection of
    Just forced -> pure forced
    Nothing -> fmap Seq.sort (Game.choose (Prompt.ChooseModes decider pid abilId legal selection))
  -- Reject-not-repair: an answer that does not satisfy the printed instruction
  -- makes the whole activation a no-op, guarding every step below.
  if not (Modal.selectionSatisfiedBy legal selection chosenModes)
    then reject
    else do
      -- CR 700.17: the activating player faced a dilemma, rewound with the rest
      -- of the activation by a rejection below.
      Monad.when (Modal.facesDilemma chosenModes (ActivatedAbility.modal ability)) $
        State.modify' (Event.recordEvent (GameEvent.Instructed (Instructed.MkInstructed InstructedAct.FaceDilemma (Just pid) abilId)))
      -- CR 700.2a: remembered as chosen once announced, so an activation
      -- countered later still bars its modes; a rejection below rewinds it.
      State.modify' (Target.rememberModes memoryKey (ActivatedAbility.modal ability) srcId chosenModes)
      -- CR 115.10a through CR 602.2b: the player the ability chooses as it is
      -- announced -- Lodestone Bauble's "a player", which is not a target, so
      -- hexproof and shroud do not refuse it (Players.chooseOne). Asked after
      -- the modes and before X (Bargaining Table's ruling) and targets
      -- (Lodestone Bauble's), and bound under its slot in every seed below, so
      -- a pool's "that player's graveyard" reads it at CR 601.2c and CR 608.2b
      -- alike. Nobody to choose rejects the activation below.
      announcedPlayer <- traverse (\each -> (,) (PlayerSlot.slot each) <$> Players.chooseOne pid abilId Nothing (Players.offer pid gs (PlayerSlot.players each))) (ActivatedAbility.chosenPlayer ability)
      let unchosen = Foldable.any (Maybe.isNothing . snd) announcedPlayer
          chosenSeed =
            Map.union unattachedSeed . Map.fromList $ do
              Just (slot, Just who) <- [announcedPlayer]
              pure (slot, Binding.toPlayer who)
      -- CR 602.2b routes the rest of the activation through CR 601.2b-i, so CR
      -- 601.2b's announcement of a variable cost (CR 107.3) governs an activation
      -- cost's {X} too, and it is asked HERE -- after the modes, before CR
      -- 118.13a's announcement and before CR 601.2c's targets, which is 601.2b's
      -- own order.
      --
      -- Cinder Elemental exercises it. Not asking was not a missing question but
      -- a free {X}: a ManaSymbol.Variable that survives to payment demands
      -- nothing (Mana.waysOf), so the engine was announcing 0 on the player's
      -- behalf (#544).
      --
      -- The bound rides the PRINTED cost, which is what `activatable` gated on:
      -- both go through payableCostAt, so CR 601.2f's totalling is applied by the
      -- predicate rather than baked into the cost handed to it. Nothing filters
      -- the answer against the bound (see Prompt.ChooseX).
      let -- CR 601.2c's slots and their legal recipients, taken HERE rather than
          -- below where they are answered: the gate one step down has to measure
          -- a cost the targets can still change, so it is handed what they could
          -- be (aimingSomewhere). Read off `gs`, the same pre-stack board
          -- Target.chooseTargets is offered from, so one binding serves both.
          slots = Target.announcedSlots pid srcId gs (Modal.modesTargetSlots chosenModes (ActivatedAbility.modal ability))
          -- The PRE-X map, and it says so: `unannounced` is True, so a slot's CR
          -- 202.3 computed bound reading the X states no bound rather than an
          -- unmeetable one, and the lookahead measures the cost against every
          -- recipient the announcement could still reach. candidateSlotsGiven's
          -- call is the same one, for the reason its own note gives.
          --
          -- NO GAMEPLAY OBSERVER today, and the flag is kept anyway because CR
          -- 601.2b has not happened yet where it is read: this map is consulted
          -- only by a cost that READS A BOUND SLOT (aimingSomewhere's slotReading),
          -- and no ability in `data/cards/` has both such a cost and a slot with a
          -- computed bound -- the whole suite stays green with this True flipped to
          -- False.
          --
          -- The map CR 601.2c is ANSWERED from is the second one below, taken once
          -- the X exists.
          unannouncedSets = Target.legalSets StackObjectKind.ActivatedAbility (ActivatedAbility.name ability) (Target.requirementsOf Map.empty (ActivatedAbility.modal ability)) (Just pid) True chosenSeed srcId slots gs
          aimableUnannounced = [(Target.aimingRanges (ActivatedAbility.name ability) (Just pid) srcId Nothing slots unannouncedSets gs, fmap Activatable.recipientObjects unannouncedSets)]
          -- CR 101.1: the ceiling this ABILITY's own words put on the value about
          -- to be announced -- Blighted Nightmare's "X can't be greater than the
          -- greatest toughness among creatures you control". Read HERE and once,
          -- the timing CR 601.2b fixes through 602.2b, so a creature that leaves in
          -- response cannot shrink it.
          --
          -- Off the SOURCE permanent (`srcId`) rather than the ability object: CR
          -- 113.7 makes that permanent the ability's source, and it is the object
          -- every other quantity on this road is evaluated against. It is still in
          -- its zone here, the activation cost being unpaid until below.
          mCeiling = Cost.ceilingOf (ActivatedAbility.name ability) pid srcId (ActivatedAbility.maximumX ability) gs
          -- CR 101.1: the floor the same words put on it -- Katara, Water Tribe's
          -- Hope's "X can't be 0" -- or the defined X itself (Activatable.leastX).
          floorX = Activatable.leastX pid srcId ability gs
          -- CR 601.4 via CR 602.2b: the instruction the chosen modes are judged
          -- against once a cost is announced (Modal.settle). CR 601.2b announces
          -- the cost's own options with it, so "if you blighted this way" is read
          -- off the records its payment WILL bind (Cost.announcedRecords),
          -- Cast.castProposed's `settledFor` exactly. `bound` is the announcement
          -- so far and `counting` its reading of a computed number
          -- of modes, if it can be read yet.
          -- data/scenarios/synthetic-withering-relay-chooses-both-modes-when-its-blight-was-announced.json
          -- proves the read.
          settledGiven bound counting cost =
            let context = Target.slotContext (ActivatedAbility.name ability) (Just pid) False bound (Game.acquisitionFor (ActivatedAbility.name ability) srcId gs) srcId Nothing gs
                recorded = context {Filter.boundAmounts = Map.union (Filter.boundAmounts context) (Map.fromSet (const 0) (Cost.announcedRecords cost))}
             in Modal.settle (Condition.holds (Projection.fullView gs) recorded gs srcId) counting selection
      -- CR 601.2b / 118.9 through CR 602.2b: announce which cost is paid, the
      -- printed activation cost or an alternative an effect offers in its place
      -- (Kíli the Resourceful's {0} for an equip cost), and which option of each
      -- choice printed inside it (ActivatedAbility.costChoices) -- after the
      -- modes and before X and targets, Cast.castSpellWith's position for a
      -- spell's alternative cost. Only the payable ones are offered, as the gate
      -- measured them, and a question with one answer is not asked. The
      -- printed cost is FIRST, so a default answer pays it.
      --
      -- CR 601.4: and only the ones the chosen modes satisfy, so Synthetic
      -- Withering Relay's blight is the one cost offered beside both modes and
      -- is not offered beside one. X is unannounced here, so a "choose up to X"
      -- is read with no ceiling, as the modes themselves were above.
      --
      -- Each cost is asked at every X the gate asks (Activatable.gateXs). A
      -- fence: no card pairs a criterion reading X with a second cost, and one
      -- cost is paid whether offered or not.
      let admitsModes cost = Modal.selectionSatisfiedBy legal (settledGiven Map.empty (const Nothing) cost) chosenModes
          offeredCosts = filter (\cost -> admitsModes cost && Foldable.any (\x -> Activatable.payableCostAt aimableUnannounced x facts spendable pid srcId gs cost) (Activatable.gateXs mCeiling floorX pid srcId gs cost)) costsFor
      printedCost <- case offeredCosts of
        _ : _ : _ -> CandidateCost.cost <$> Game.choose (Prompt.ChooseCost decider pid abilId (fmap Cost.untagged offeredCosts) Seq.empty CostStep.Announcement)
        [only] -> pure only
        -- Unpayable, so the gate below rejects it. Reading costsFor keeps the
        -- permanent chosen to unattach; a fence, one being offered only where a
        -- cost with it is payable.
        [] -> pure (Maybe.fromMaybe (ActivatedAbility.cost ability) (Maybe.listToMaybe costsFor))
      -- CR 601.2b: a choice that defines X is made as X would be announced
      -- rather than as the ability resolves (Caller of the Untamed's ruling of
      -- 2016-08-23), and bound below as Binding.definingCard. One candidate is
      -- no choice; data/scenarios/caller-of-the-untamed-chooses-its-card-as-x-is-defined.json
      -- proves the timing.
      let definingCandidates = Cost.definingCandidates pid srcId ability gs
          -- CR 107.3: the chosen cost's {X}, kept for CR 106.6 once X is
          -- substituted (Cost.announcing).
          paying = Cost.announcing printedCost spendable
      mDefining <- case definingCandidates of
        Just (first : rest@(_ : _)) -> Just <$> Game.choose (Prompt.ChoosePermanent decider pid srcId (first :| rest) Seq.empty Nothing)
        Just [only] -> pure (Just only)
        _ -> pure Nothing
      -- CR 601.2b: a target the defined X reads (Cost.definingSlots) is a
      -- choice made later in the announcement, so the targets are announced
      -- here instead, against no X, and reused at CR 601.2c's position below.
      -- data/scenarios/reflecting-mirror-x-is-twice-its-target-spell-s-mana-value.json
      -- proves the read.
      earlyTargets <-
        if Set.null (Cost.definingSlots ability slots)
          then pure Nothing
          else Just <$> Target.chooseTargets (ActivatedAbility.name ability) pid abilId srcId chosenSeed 0 slots unannouncedSets
      let -- CR 107.3c: the X the ability's own text defines, which its activator
          -- does not get to choose -- read here and once, the ceiling's timing.
          defined = Cost.definedX (sequenceA =<< announcedPlayer) mDefining (maybe Map.empty (\(aimed, _, _) -> aimed) earlyTargets) pid srcId ability gs
          -- CR 107.3c: no card to define X leaves it undefined, and an answer
          -- outside the offer is rejected. A fence: Activatable's gate and the
          -- offer keep both out of reach, so no test observes it.
          undefinedX = Cost.undefinedX pid srcId ability gs || maybe False (\offered -> maybe True (\y -> Foldable.notElem y offered) mDefining) definingCandidates
      -- A withdrawal (CR 734.1) rewinds the activation at the gate below.
      xAnswer <-
        if Cost.hasVariable printedCost
          then maybe (fmap Just (Game.choose (Prompt.ChooseX decider pid abilId Binding.variableX floorX (Activatable.affordableX mCeiling aimableUnannounced facts spendable pid srcId gs printedCost)))) (pure . Just . XDecision.Announces) defined
          else pure Nothing
      let mAmount = case xAnswer of
            Just (XDecision.Announces x) -> Just x
            _ -> Nothing
          xWithdrawn = xAnswer == Just XDecision.Withdraws
          announcedAtX = maybe printedCost (\x -> Cost.substituteX x printedCost) mAmount
          -- CR 101.1, and CR 101.2 for its direction, exactly as Cast.castProposed
          -- reads a face's: the ability's printed sentence overrides the rule that
          -- would otherwise leave X free, and a "can't" beats the permission.
          -- REJECT rather than clamp, which is this whole step's posture.
          overCeiling = case (mCeiling, mAmount) of
            (Just c, Just x) -> x > c
            _ -> False
          -- The floor's side of the same sentence, rejected the same way.
          underFloor = maybe False (< floorX) mAmount
          -- CR 601.2c's slots and their legal recipients as the announcement
          -- ACTUALLY made can reach them, seeded with CR 601.2b's X: a slot's own
          -- CR 202.3 computed bound reads it (Blighted Nightmare's "creature card
          -- with mana value X or less"), and `unannounced` is False because the
          -- value exists by now. Cast.castProposed's shape exactly, and
          -- Binding.fromChoices is the same writer CR 601.2c's record stamps
          -- the ability object with below, so the offer and the record cannot
          -- spell one X two ways.
          --
          -- The SAME seed reaches Target.selectionLegal's joint check below, so a
          -- slot offered against the announced X is not re-judged against no X.
          --
          -- `unannounced` is False because the announcement is MADE; it changes
          -- nothing while the seed carries the value, which is what makes flipping
          -- it here leave the suite green (Filter.boundUnannounced answers only
          -- where the seed cannot supply the number).
          seed = Map.union chosenSeed (Binding.fromChoices Map.empty mAmount Seq.empty)
          sets = Target.legalSets StackObjectKind.ActivatedAbility (ActivatedAbility.name ability) (Target.requirementsOf Map.empty (ActivatedAbility.modal ability)) (Just pid) False seed srcId slots gs
          aimable = [(Target.aimingRanges (ActivatedAbility.name ability) (Just pid) srcId (Just (Maybe.fromMaybe 0 mAmount)) slots sets gs, fmap Activatable.recipientObjects sets)]
          -- CR 601.4 via CR 602.2b: the chosen modes judged against the
          -- instruction as the announcement settles it (Modal.settle), its
          -- ceiling reading the X just announced, so Synthetic Tiered Relay's
          -- "choose up to X" refuses more modes than the X paid, which
          -- data/scenarios/synthetic-tiered-relay-chooses-up-to-the-x-its-activation-announced.json
          -- proves. The modes were checked above against no ceiling, CR 601.2b
          -- choosing them before X.
          settledSelection = settledGiven seed (Just . Target.countingBy (ActivatedAbility.name ability) (Just pid) seed srcId gs) printedCost
      -- CR 602.2: an activation a player cannot comply with is illegal, and the
      -- game returns to the moment before it started. The X just named is where
      -- that can first become true: `activatable` measured the cost at the
      -- least X the ability permits, the only value it can know before an
      -- announcement exists. Both gates look ahead to CR 601.2c's candidate targets the same
      -- way (aimingSomewhere); what the player actually aims at is charged
      -- below, and a choice that reduces nothing loses the ability at the
      -- payment rather than here.
      --
      -- Measured against the POST-X map, which the earlier gates could not be:
      -- once the value is named the candidate set is exact, so a cost reading a
      -- bound slot is priced against what CR 601.2c will actually offer rather
      -- than against the wider pre-announcement lookahead.
      --
      -- Asked with the same predicate that floor was asked with, so a gate and an
      -- announcement cannot disagree about what a cost is. That matters beyond
      -- tidiness: CR 118.13a's announcement below runs on this cost, and an X
      -- large enough to leave neither of CR 107.4f's routes payable would leave
      -- Mana.announce with no offer to make. This gate is what keeps that arm out
      -- of reach from here (#417).
      --
      -- Reject-not-repair, the posture every other step here takes: the
      -- announcement is NOT clamped to affordableX -- CR 601.2b lets the player
      -- announce the value freely -- it is honoured and then loses the ability.
      -- Asked unconditionally rather than only when there is an {X}, which buys
      -- one predicate over one cost instead of two spellings of when the gate
      -- applies.
      -- An answer outside the offered costs is rejected, ChooseCost's contract.
      if xWithdrawn || unchosen || undefinedX || overCeiling || underFloor || not (Modal.selectionSatisfiedBy legal settledSelection chosenModes) || (Foldable.length offeredCosts > 1 && Foldable.notElem printedCost offeredCosts) || not (Activatable.payableCostAt aimable (Maybe.fromMaybe 0 mAmount) facts paying pid srcId gs announcedAtX)
        then reject -- the whole activation is a no-op
        else do
          -- CR 118.13a's announcement, which names an activated ability's
          -- activation cost, happens here at 601.2b's position and not when the
          -- cost is paid. Moltensteel Dragon exercises it; rule 118.13b's cost
          -- paid during a resolution announces at its own site
          -- (Parun.Engine.Resolve.Effect.payGatePaidBy), and rule 118.13c's special
          -- action at each of its own (Parun.Engine.FaceDown.turnFaceUp and
          -- its five siblings).
          --
          -- Measured through the SAME totalling payableCostAt gated on, off the
          -- same adjustments -- against the printed cost instead, a reduction
          -- could hide a route and Mana.announce would elide the prompt and pay
          -- life on the player's behalf (#416, for the spell that named it).
          --
          -- Run on the cost carrying the ANNOUNCED value, which is CR 601.2b's own
          -- order (the value of X precedes the hybrid and Phyrexian
          -- announcements).
          --
          -- CR 601.2f's additional components are on the cost by this point
          -- (Cost.plusComponents), which is what payableCostAt measured and what
          -- Cost.pay will charge. It matters to the announcement itself: the
          -- offers are filtered against the claims a component makes on a zone,
          -- so a Phyrexian symbol offered without the added "Sacrifice a land"
          -- in view would be offered against a board that has one land too many.
          -- TARGET-BLIND, unlike the gate above, and deliberately: that gate
          -- asks whether SOME aiming pays and may look ahead, while this is a
          -- CHOICE the player makes against one definite cost, and CR 601.2c's
          -- targets are not announced until below. So no target-aware
          -- adjustment is in view -- Dwarven Mauler's reduction, nor Kopala,
          -- Warden of Waves' increase, which makes the targeted total DEARER
          -- than this one -- and that is CR 601.2b's own order: the halves are
          -- announced before the targets exist. Both are gathered again below,
          -- once they do.
          let gathered = Cost.activationAdjustments Set.empty facts pid srcId gs
          -- The Phyrexian life record is DISCARDED here: CR 702.150a reads what
          -- the player who CAST a spell announced, and no rule asks the same of
          -- an activation cost.
          -- CR 701.67a's taps counted into the totalling the announcement
          -- measures through, Cast.castSpellWith's posture and for its reason
          -- (Cost.substitutedManas): a half this offer makes payable is a half
          -- CR 601.2b leaves to the payer rather than to the fallback.
          announcedCost <- Cost.announceNonManaActivation paying (Maybe.fromMaybe 0 mAmount) pid srcId ability gathered gs announcedAtX
          (chosen, drawn, seats) <- maybe (Target.chooseTargets (ActivatedAbility.name ability) pid abilId srcId seed (Maybe.fromMaybe 0 mAmount) slots sets) pure earlyTargets
          if not (Target.selectionLegal StackObjectKind.ActivatedAbility (ActivatedAbility.name ability) (Target.requirementsOf Map.empty (ActivatedAbility.modal ability)) (Just pid) seed srcId (Maybe.fromMaybe 0 mAmount) slots sets chosen gs)
            then reject -- the whole activation is a no-op
            else do
              -- CR 602.2b / 601.2d: the division among the targets just fixed.
              announcedDivisions <- Target.announceDivision (ActivatedAbility.name ability) pid abilId srcId seed slots seats chosen
              case announcedDivisions of
                Nothing -> reject
                Just divisions -> do
                  -- CR 113.7: bind the source permanent under the reserved self slot, so
                  -- an activated ability that refers to "this creature" (Longtusk Cub)
                  -- resolves the reference as a slot read -- exactly as
                  -- Engine.placeBorne does for a TRIGGERED ability's source.
                  --
                  -- CR 109.5 binds the controller under the reserved you slot in the
                  -- same breath: "The words 'you' and 'your' on an object refer to the
                  -- object's controller ... For an activated ability, this is the
                  -- player who activated the ability." That player is `pid`, the one
                  -- CR 602.2 lets activate this ability at all -- so Brothers of Fire's
                  -- "and 1 damage to you" reaches a player, exactly as
                  -- Engine.placeBorne does for a TRIGGERED ability's controller.
                  --
                  -- CR 601.2b's announced X is stamped alongside, onto the ABILITY object
                  -- and not the source permanent -- Cinder Elemental sacrifices that
                  -- permanent to pay, so the ability is the only holder still there to
                  -- read at resolution (Quantity.evaluateFor). CR 113.7a is why the
                  -- ability keeps all three once its source is gone: "Once activated or
                  -- triggered, an ability exists on the stack independently of its
                  -- source."
                  --
                  -- CR 201.5a: a granted ability that refers to its granter binds
                  -- it too (Referent.granterReferredTo), so CR 608.2h reads a
                  -- granter that has left off its last known information.
                  --
                  -- What the source is attached to is stamped too where the
                  -- ability refers to it (Referent.hostReferredTo), so a target
                  -- judged against it survives the source moving: the scenario
                  -- plasma-caster-moved-in-response-still-flips-for-the-blocker.
                  let declared = Projection.delayedSnapshotOf srcId gs
                  State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.bindings = maybe id Binding.setAttachedHost (Monad.guard (Referent.hostReferredTo declared (Left ability)) *> Game.hostOf srcId gs) (maybe id Binding.setGranter (Referent.granterReferredTo declared (Left ability)) (Binding.setAnnouncedTargets chosen (Binding.setThisAbility abilId (Binding.setYou pid (Binding.setTriggerSource srcId (Target.stampChoosers slots seats (Target.stampDefendingPlayers srcId slots chosen g (Binding.setDivisions divisions (Binding.setPaid (maybe Map.empty (Binding.paidObjects Binding.definingCard . Set.singleton . Recipient.ToObject) mDefining) (Map.union chosenSeed (Binding.fromChoices chosen mAmount chosenModes)))))))))))}) abilId (GameState.objects g)})
                  -- CR 601.2c's board, before CR 601.2g/h's window and payment can
                  -- change it: what Event.becameTarget samples below.
                  announced <- State.get
                  -- CR 601.2f, at the position CR 602.2b gives it and in Cast.castSpell's
                  -- own order: the reductions that apply to this activation are announced
                  -- (CR 118.7e's choice of half) and then applied to the announced cost.
                  -- The record announced is the record applied, so the cost paid is the
                  -- cost the gates measured -- one reduction cannot be gathered twice
                  -- from two states.
                  --
                  -- CR 118.7e asks only of a reduction written with a hybrid symbol.
                  -- Heartstone's {1} is generic, and power-up's (CR 702.193b) is the
                  -- permanent's mana cost, colored mana included. The seam is here
                  -- rather than skipped so that a hybrid reduction cannot arrive at a
                  -- path that never asks.
                  --
                  -- CR 601.2f's ORDER is asked at the same seam and does reach a board:
                  -- Heartstone's floor beside Blossoming Tortoise's absence of one on an
                  -- animated Mishra's Foundry is two orders at two prices. The ANNOUNCED
                  -- cost goes in because the order is chosen against the cost it will be
                  -- applied to.
                  -- CR 601.2c's announced targets, gathered a SECOND time now that
                  -- they exist: Dwarven Mauler's "equip abilities you activate that
                  -- target this creature" is a reduction the pre-target gather above
                  -- cannot see, and CR 601.2f's position after 601.2c is what makes
                  -- reading them here the rule's own order rather than a shortcut.
                  -- The increases and reductions can differ between the two records
                  -- (Kopala, Warden of Waves; Dwarven Mauler), and `totalWith` charges
                  -- this one's; the CR 601.2f components cannot, since
                  -- Parun.Codec.CostModifier refuses a target criterion on an addition
                  -- to an activation, so the ones the announcement above measured are
                  -- the ones charged below.
                  let aimedAt = Set.unions (fmap Activatable.recipientObjects (Map.elems chosen))
                      targeted = Cost.activationAdjustments aimedAt facts pid srcId gs
                  -- The total comes back confined where the ability says "Spend
                  -- only black mana on X" (Cost.confineX).
                  (adjustments, chosenTotal) <- Cost.announceTotal (ManaNarrowing.onX spendable) (Maybe.fromMaybe 0 mAmount) pid srcId gs announcedCost targeted
                  -- Cast.castProposed's lock of a computed amount, one road over.
                  boundGs <- State.get
                  let paidCost = Cost.fixComputedIn chosen boundGs (Cost.totalWith adjustments announcedCost) {Cost.Type.mana = chosenTotal}
                  -- CR 733.3: the announcement and the payment as the game choice
                  -- they complete, refused where a fragmented loop has already made
                  -- it here (Parun.Engine.Fragmented.forbidden). Asked of the state
                  -- the payment leaves, and refused as an unpaid cost is.
                  let announcement =
                        Announcement.MkAnnouncement
                          { Announcement.modes = chosenModes,
                            Announcement.amount = mAmount,
                            Announcement.cost = paidCost,
                            Announcement.targets = chosen
                          }
                      completedBy g = Completion.MkCompletion {Completion.announcement = Just announcement, Completion.paid = Fragmented.paid (Just abilId) g}
                  -- CR 602.2: log the activation as BEGUN, before its payment, so a
                  -- mana ability activated to pay it is logged after it (Tezzeret,
                  -- Betrayer of Flesh's ruling) -- and off `announced`, CR 601.2c's
                  -- board, before a cost can sacrifice the source. A payment that
                  -- reverses restores `before`, and CR 734.1's partial reversal
                  -- drops the announcement's segment (Parun.Engine.Reversal).
                  State.modify' (ActivationRestriction.logActivation announced pid srcId (Just ability) AbilityKind.NonManaAbility aimedAt)
                  -- CR 601.2g/h via Parun.Engine.Cost.pay: the mana window, then the
                  -- components. The gates above prove SOME sequence of choices pays for
                  -- this ability -- but Unpaid is reachable all the same, because the
                  -- mana window then asks the player to make those choices and a
                  -- mis-tapped colour is a choice the engine must honour (Cost.payMana).
                  -- An unpaid cost reverses the whole activation (CR 734.1),
                  -- including the ability object this function put on the stack.
                  -- CR 701.67a's offer is handed to the PAYMENT rather than made
                  -- here, Cast.castSpellWith's posture and for its reason: CR
                  -- 601.2g's mana window opens first, and the payer says how much of
                  -- the waterbend cost they tap for once it closes
                  -- (Cost.paySubstituting). The bindings the substitution makes are
                  -- dropped -- no printing reads back which permanents a waterbend
                  -- cost tapped, where CR 702.51c's convoke does.
                  (payment, manaPayment) <- Cost.payNonManaActivation (refused . completedBy) (Resolve.performManaAbility runSubgame) before (Just abilId) paying pid srcId ability announcedAtX paidCost
                  completed <- State.gets completedBy
                  case payment of
                    -- CR 602.2b / 601.2i: record that the ability has become
                    -- activated, what "whenever you activate" watches (Kurkesh,
                    -- Onakke Ancient) and the whole of CR 606.3's once-per-turn
                    -- limit's storage (Activatable.loyaltyActivatedThisTurn).
                    -- Every path that rejects the activation restores `before`,
                    -- and the log lives in that state, so no rejected activation
                    -- can leave a record behind.
                    Payment.Paid bound -> do
                      State.modify' (Event.recordEvent (GameEvent.AbilityActivated (Game.activationPaidFor bound activation)))
                      -- CR 106.6: the delayed abilities on the mana spent to
                      -- activate it trigger.
                      State.modify' (Cost.armSpentOnAbility pid (foldMap ManaPayment.units manaPayment) (Just abilId))
                      -- CR 608.2h: the slots the PAYMENT bound -- the permanent a
                      -- Sacrifice component put in a graveyard -- folded onto the
                      -- ability object, so "the sacrificed creature's power" has a
                      -- name to read at resolution (Jarad, Golgari Lich Lord). After
                      -- the payment because that is when the payment knows them, and
                      -- onto the ABILITY for the reason CR 113.7a gives above: the
                      -- source may itself be what was sacrificed.
                      State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.bindings = Binding.setPaid bound (Object.bindings o)}) abilId (GameState.objects g)})
                      -- CR 602.2b: which of the spent mana paid the ability's {X}
                      -- (Object.manaSpentOnX), split off CR 601.2f's total the mana
                      -- was spent against, an increase's included.
                      xNow <- State.gets (Game.lookupObject abilId >=> (Binding.amountOf Binding.variableX . Object.bindings))
                      Cost.recordXShares manaPayment pid abilId (Slots.hasRead StaticRead.ReadsManaSpentOnX (Modal.allEffects (ActivatedAbility.modal ability))) (Maybe.listToMaybe =<< ((\x paid -> Cost.splitX Nothing x CostAdjustments.Engine.noAdjustments paid paid) <$> xNow <*> Cost.Type.mana paidCost))
                      -- CR 602.5b: record that THIS ability of this permanent has now
                      -- been activated, which is the whole of both counted riders'
                      -- storage -- see ActivationRestriction.recordActivation, the
                      -- one writer this and CR 605.3b's mana road share. Beside the
                      -- loyalty record above and for its reason: every rejecting path
                      -- restores `before`, so no refused activation leaves one behind.
                      State.modify' (ActivationRestriction.recordActivation srcId ability)
                      -- CR 702.122b / 702.171c: the creatures this crew or saddle
                      -- cost tapped crewed the Vehicle or saddled the Mount as they
                      -- were tapped, so the relation is recorded at the payment and
                      -- an ability that never resolves still leaves it
                      -- (data/scenarios/crew). A case on the rule-702 keyword
                      -- stamp, never on an effect.
                      let tappers = Set.fromList (Maybe.mapMaybe Recipient.objectOf (foldMap Set.toList (Map.lookup Binding.tappedForTotalPower (Binding.targetsOf bound))))
                      case Keyword.familyOf =<< stamp of
                        Just KeywordFamily.Crew ->
                          State.modify' (Event.recordEvent (GameEvent.Crewed Crewing.MkCrewing {Crewing.vehicle = srcId, Crewing.crewedBy = tappers}))
                        Just KeywordFamily.Saddle ->
                          State.modify' (Event.recordEvent (GameEvent.Saddled Saddling.MkSaddling {Saddling.mount = srcId, Saddling.saddledBy = tappers}))
                        _ -> pure ()
                      -- CR 602.2b / 601.2h: each permanent a tap component of the
                      -- cost tapped became tapped to pay for this source's ability
                      -- (Vodalian War Machine's "tapped this turn to pay for its
                      -- abilities"), recorded at the payment for the crew record's
                      -- reason, naming the keyword its stamp names. The source's
                      -- own {T} is not recorded: no reader can observe it.
                      let costTapped = Set.union tappers (Set.fromList (Maybe.mapMaybe Recipient.objectOf (foldMap Set.toList (Map.lookup Binding.tappedPermanent (Binding.targetsOf bound)))))
                      Cost.recordTapsToPay srcId [Keyword.familyOf =<< stamp] costTapped
                      -- CR 601.2c through CR 602.2b: each chosen object became a
                      -- target of this ability, which is what CR 702.21a's ward
                      -- watches -- and an activated ability is the half
                      -- GameEvent.SpellCast could never carry.
                      --
                      -- The ABILITY object and not its source permanent: rule 702.21a
                      -- counters "that spell or ability", and CR 113.7a makes the
                      -- ability the thing on the stack. Its controller is `pid` (CR
                      -- 113.8), the player rule 702.21a offers the cost to.
                      --
                      -- After the payment for Cast.castSpell's reason: everything
                      -- above can still restore `before` and unwind the activation.
                      Event.becameTarget announced abilId StackObjectKind.ActivatedAbility pid Nothing (Target.playerChose slots chosen) chosen
                      Event.selectedAtRandom announced (Target.drewTargets slots seats chosen)
                      -- CR 700.13: and activating it may be a crime.
                      Event.committedCrime announced abilId pid chosen
                      -- CR 406.4 through CR 602.2b: Cast.castProposed's reveal of a
                      -- target drawn out of a face-down pile, as briefly.
                      Foldable.traverse_ (Event.reveal RevealCause.Ordinary pid) drawn
                      -- CR 121.8: the ability has become activated (CR 602.2b), so
                      -- a card drawn while paying for it turns face up and its
                      -- reveal is offered.
                      Event.turnUpKeptDraws
                      pure (Just completed)
                    -- CR 734.1: the payment reversed the activation back to
                    -- `before` itself, keeping what the payer chose to keep of the
                    -- mana window. A CR 733.3 refusal has noted itself there, and
                    -- the priority loop cleared any older note before this action.
                    Payment.Unpaid -> do
                      noted <- State.gets (Map.lookup pid . (Bookkeeping.undone . GameState.bookkeeping))
                      Monad.unless (noted == Just Undoing.RepeatedLoop) (Game.noteUndoing pid Undoing.UnpaidCost)
                      pure Nothing
