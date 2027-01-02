{-# LANGUAGE Safe #-}

-- CR 602.2's activation, below the resolver: Parun.Engine.Activate hands it the
-- performer.
module Parun.Engine.Activate.Announce where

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
import qualified Parun.Engine.QuantitySlot as QuantitySlot
import qualified Parun.Engine.Referent as Referent
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Resolve.Slots as Slots
import qualified Parun.Engine.Target as Target
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.Announcement as Announcement
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.CandidateCost as CandidateCost
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Completion as Completion
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostStep as CostStep
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Instructed as Instructed
import qualified Parun.Types.InstructedAct as InstructedAct
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.ManaAbilityPerformer as ManaAbilityPerformer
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
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.RevealWindow as RevealWindow
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StackedAbility as StackedAbility
import qualified Parun.Types.StaticRead as StaticRead
import qualified Parun.Types.TappedForKeyword as TappedForKeyword
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Undoing as Undoing
import qualified Parun.Types.XDecision as XDecision
import qualified Parun.Types.Zone as Zone

-- CR 602.2a: an ability activated from a hidden zone reveals the card that has
-- it (CR 701.20a), whatever its cost. The revealer is the activating player,
-- the hand being theirs.
--
-- This reveal is also what CR 702.49a's and CR 702.57a's "Reveal this card from
-- your hand" come to, so paying CostComponent.RevealThis reveals nothing.
--
-- Answers whether it revealed.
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
-- while this upkeep lasts, or until it leaves its hand, which ends the window
-- anyway (CR 400.7).
revealWindowFor :: ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> ObjectId.ObjectId -> GameState.GameState -> RevealWindow.RevealWindow
revealWindowFor ability abilId gs = case ActivatedAbility.keyword ability of
  Just Keyword.Type.Forecast -> RevealWindow.DuringUpkeep (TurnRegisters.turnNumber (GameState.turn gs))
  _ -> RevealWindow.WhileOnStack abilId

-- CR 602.2: announce the activation, put the ability on the stack, then walk CR
-- 601.2b-i as CR 602.2b sends it. Reject-not-repair on an illegal mode or
-- target answer.
--
-- `before` is the pre-announcement state and is the ONLY thing the rejection
-- paths restore to, which puts CR 602.2a's reveal inside the rollback.
-- Everything else reads `gs`, the state as of the announcement.
--
-- `instead` is a cost paid in place of every one the ability states (an effect
-- activating it without paying its cost), as CR 118.9's would be, so CR 601.2f
-- still adds to it (CR 118.9d).
--
-- `perform` runs the mana abilities activated while the cost is paid, a subgame
-- a triggered one starts included (CR 605.4a). `refused` names the
-- completions CR 733.3 forbids (Parun.Engine.Fragmented.forbidden). Answers how
-- a completed activation was announced and paid, and Nothing for one rejected.
--
-- An activation reversed after its targets were drawn at random is made again,
-- the draw standing, until the same answers fail twice, as a cast is
-- (Parun.Engine.Cast.castSpellWith), save one CR 733.3 refuses.
activateAbility :: Maybe (Cost.Type.Cost Keyword.Type.Keyword) -> (Completion.Completion -> Bool) -> ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Game.Type.Game (Maybe Completion.Completion)
activateAbility instead refused perform pid srcId ability = do
  key <- State.gets (drawKey srcId ability)
  let attempt failed = do
        (completed, answered) <- Replay.recording (activateAbilityOnce instead refused perform pid srcId ability)
        bookkeeping <- State.gets GameState.bookkeeping
        let drawn = Map.member key (Bookkeeping.drawnTargets bookkeeping)
            looped = Map.lookup pid (Bookkeeping.undone bookkeeping) == Just Undoing.RepeatedLoop
        if Maybe.isNothing completed && drawn && not looped && Set.notMember answered failed
          then attempt (Set.insert answered failed)
          else pure completed
  attempt Set.empty

-- Bookkeeping.drawnTargets' key for this ability of `srcId`.
drawKey :: ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> GameState.GameState -> (ObjectId.ObjectId, Maybe (Acquisition.Acquisition, StackedAbility.StackedAbility))
drawKey srcId ability gs = (srcId, Just (fmap StackedAbility.Activated (Projection.activatedAbilityKey srcId gs ability)))

-- activateAbility's one attempt.
activateAbilityOnce :: Maybe (Cost.Type.Cost Keyword.Type.Keyword) -> (Completion.Completion -> Bool) -> ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Game.Type.Game (Maybe Completion.Completion)
activateAbilityOnce instead refused perform pid srcId ability = Event.announcing . Event.activating $ do
  before <- State.get
  -- CR 602.2a: the reveal precedes the ability becoming an object on the stack.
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
      -- CR 602.2b/700.2a: a selection with one answer is FORCED, unprompted
      -- (Modal.forcedSelection); every single-mode ability is.
      --
      -- CR 700.2a: a mode an earlier activation chose and the modal remembers
      -- can't be chosen, as an unfillable one can't. Keyed as printed (CR
      -- 612.1; the scenario
      -- three-bowls-of-porridge-offers-only-modes-it-hasnt-chosen).
      legalUnder announced = Set.difference (Target.fillableModes StackObjectKind.ActivatedAbility (ActivatedAbility.name ability) (Target.requirementsOf Map.empty (ActivatedAbility.modal ability)) (Just pid) announced srcId Map.empty (ActivatedAbility.modal ability) gs) (Target.rememberedModes memoryKey (ActivatedAbility.modal ability) pid srcId gs)
      memoryKey = fmap StackedAbility.Activated (Projection.activatedAbilityKey srcId gs ability)
      -- CR 601.2b through CR 602.2b: a number of modes reading nothing announced
      -- is known as they are chosen; the rest wait for settledGiven below
      -- (data/scenarios/blustering-barnyard-channels-*.json).
      selection =
        Modal.settleCounts
          (\quantity -> Target.countingBy (ActivatedAbility.name ability) (Just pid) Map.empty srcId gs quantity <$ Monad.guard (Set.null (QuantitySlot.slots quantity)))
          (Modal.Type.selection (PlayerEffect.withModeEffects pid gs (ActivatedAbility.modal ability)))
      -- CR 601.2e via CR 602.2b: an illegal proposal returns to `before`.
      reject = Nothing <$ (State.modify' (\g -> Game.keepingDraws g before) >> Game.noteUndoing pid Undoing.IllegalProposal)
      stamp = ActivatedAbility.keyword ability
      -- CR 605.1a / 606.2 / 107.5: the ability's facts off its PRINTED cost
      -- (Game.abilityFacts), asked by both gates and the payment alike, so a
      -- cost criterion reads one ability whichever cost is measured, and a
      -- reduction naming a KIND of ability (Fluctuator) applies at all or none.
      facts = Game.abilityFacts AbilityKind.NonManaAbility (Just ability)
      -- The mana this activation may be paid with, asked by both gates and the
      -- payment alike.
      spendableFor = Activatable.spendableFor srcId ability gs
      -- CR 602.2b / 601.2i: the activation as it is recorded once activated,
      -- and as a move made while it is under way records it (Market Gnome).
      activation = Game.activationBy AbilityKind.NonManaAbility pid (Just abilId) srcId (Just ability)
  State.put (Event.nowActivating activation onStack)
  -- Stamped before the cost is paid, so every prompt from here on is asked with
  -- the card revealed. Inside the rollback: every rejection restores `before`.
  Monad.when revealed (Event.stampReveal (revealWindowFor ability abilId gs) srcId)
  -- CR 601.2d: which permanent the cost unattaches, where a division reads it
  -- (Cost.unattachChoices), offered only those the activation could be
  -- announced and paid with. Ahead of the modes, whose targets read it. The
  -- scenario
  -- captain-america-first-avenger-divides-the-chosen-equipment-s-mana-value
  -- proves it.
  mUnattached <-
    Game.chooseAmong
      (\asked chooser offered -> Prompt.ChoosePermanent asked chooser srcId offered Seq.empty Nothing)
      pid
      (Maybe.catMaybes (if Maybe.isNothing instead && Cost.dividesByUnattached ability then Activatable.announceable pid srcId ability gs else []))
  let unattachedSeed = foldMap Activatable.unattachSeed mUnattached
      legal = legalUnder unattachedSeed
      -- CR 601.2h: the cost is then paid with that one.
      costsFor = maybe (Activatable.costsUnattaching mUnattached (PlayerEffect.applying pid gs) pid srcId ability gs) pure instead
  -- Sorted into printed order (CR 608.2c), with a repeated mode's instances
  -- adjacent (CR 700.2d).
  chosenModes <- case Modal.forcedSelection legal selection of
    Just forced -> pure forced
    Nothing -> fmap Seq.sort (Game.choose (Prompt.ChooseModes decider pid abilId legal selection))
  -- Reject-not-repair, guarding every step below.
  if not (Modal.selectionSatisfiedBy legal selection chosenModes)
    then reject
    else do
      let spendable = spendableFor chosenModes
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
      -- a pool's "that player's graveyard" reads it. Nobody to choose rejects
      -- the activation below.
      announcedPlayer <- traverse (\each -> (,) (PlayerSlot.slot each) <$> Players.chooseOne pid abilId Nothing (Players.offer pid gs (PlayerSlot.players each))) (ActivatedAbility.chosenPlayer ability)
      let unchosen = Foldable.any (Maybe.isNothing . snd) announcedPlayer
          chosenSeed =
            Map.union unattachedSeed . Map.fromList $ do
              Just (slot, Just who) <- [announcedPlayer]
              pure (slot, Binding.toPlayer who)
      -- CR 601.2b's announcement of a variable cost (CR 107.3): after the
      -- modes, before CR 118.13a's announcement and CR 601.2c's targets. It
      -- must be asked, since a ManaSymbol.Variable that survives to payment
      -- demands nothing (Mana.waysOf).
      --
      -- The bound rides the PRINTED cost: CR 601.2f's totalling is applied by
      -- payableCostAt rather than baked into the cost handed to it. Nothing
      -- filters the answer against the bound.
      let -- CR 601.2c's slots and their legal recipients, taken ahead of where
          -- they are answered: the gate below has to measure a cost the targets
          -- can still change (aimingSomewhere). Read off `gs`, the pre-stack
          -- board.
          slots = Target.slotsToAnnounce pid srcId gs (Modal.modesTargetSlots chosenModes (ActivatedAbility.modal ability))
          -- The PRE-X map: `unannounced` is True, so a slot's CR 202.3 computed
          -- bound reading the X states no bound rather than an unmeetable one.
          -- A regression fence: no ability in `data/cards/` has both a cost
          -- that reads a bound slot (aimingSomewhere's slotReading) and a slot
          -- with a computed bound. CR 601.2c is ANSWERED from `sets` below.
          unannouncedSets = Target.legalSets StackObjectKind.ActivatedAbility (ActivatedAbility.name ability) (Target.requirementsOf Map.empty (ActivatedAbility.modal ability)) (Just pid) True chosenSeed srcId slots gs
          aimableUnannounced = [(Target.aimingRanges (ActivatedAbility.name ability) (Just pid) srcId Nothing slots unannouncedSets gs, fmap Activatable.aimedReferents unannouncedSets)]
          -- CR 101.1: the ceiling this ABILITY's own words put on X (Blighted
          -- Nightmare). Read once, HERE (CR 601.2b), so a creature that leaves
          -- in response cannot shrink it, and off the SOURCE permanent (CR
          -- 113.7), still in its zone while the cost is unpaid.
          mCeiling = Cost.ceilingOf (ActivatedAbility.name ability) pid srcId (ActivatedAbility.maximumX ability) gs
          -- CR 101.1: the floor the same words put on it, or the defined X
          -- itself (Activatable.leastX).
          floorX = Activatable.leastX pid srcId ability gs
          -- CR 601.4 via CR 602.2b: the instruction the chosen modes are judged
          -- against once a cost is announced (Modal.settle). CR 601.2b
          -- announces the cost's own options with it, so "if you blighted this
          -- way" is read off the records its payment WILL bind
          -- (Cost.announcedRecords). `bound` is the announcement so far and
          -- `counting` its reading of a computed number of modes, if it can be
          -- read yet (data/scenarios'
          -- synthetic-withering-relay-chooses-both-modes-when-its-*).
          settledGiven bound counting cost =
            let context = Target.slotContext (ActivatedAbility.name ability) (Just pid) False bound (Game.acquisitionFor (ActivatedAbility.name ability) srcId gs) srcId Nothing gs
                recorded = context {Filter.boundAmounts = Map.union (Filter.boundAmounts context) (Map.fromSet (const 0) (Cost.announcedRecords cost))}
             in Modal.settle (Condition.holds (Projection.fullView gs) recorded gs srcId) counting selection
      -- CR 601.2b / 118.9 through CR 602.2b: announce which cost is paid
      -- (Activatable.costsFor). Only the payable ones are offered, and a
      -- question with one answer is not asked. The printed cost is FIRST, so a
      -- default answer pays it.
      --
      -- CR 601.4: and only the ones the chosen modes satisfy. X is unannounced
      -- here, so a "choose up to X" is read with no ceiling.
      --
      -- Each cost is asked at every X the gate asks (Activatable.gateXs). A
      -- fence: no card pairs a criterion reading X with a second cost.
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
      -- no choice (the scenario
      -- caller-of-the-untamed-chooses-its-card-as-x-is-defined).
      let optionsPaid = Activatable.optionsPaid mUnattached printedCost pid srcId ability gs
          definingCandidates = Cost.definingCandidates pid srcId ability gs
          -- CR 107.3: the chosen cost's {X}, kept for CR 106.6 once X is
          -- substituted (Cost.announcing).
          paying = Cost.announcing printedCost spendable
      mDefining <- case definingCandidates of
        Just (first : rest@(_ : _)) -> Just <$> Game.choose (Prompt.ChoosePermanent decider pid srcId (first :| rest) Seq.empty Nothing)
        Just [only] -> pure (Just only)
        _ -> pure Nothing
      -- CR 601.2b: a target the defined X reads (Cost.definingSlots) is a
      -- choice made later in the announcement, so the targets are announced
      -- here instead, against no X, and reused at CR 601.2c's position below
      -- (the scenario
      -- reflecting-mirror-x-is-twice-its-target-spell-s-mana-value).
      let standing = Target.standingDraws (drawKey srcId ability before) before
          choosing x bound offered = Target.chooseTargets (Target.selectionAdmitted StackObjectKind.ActivatedAbility (ActivatedAbility.name ability) (Target.requirementsOf Map.empty (ActivatedAbility.modal ability)) (Just pid) bound srcId x slots offered gs) standing (ActivatedAbility.name ability) pid abilId srcId bound x slots offered
      earlyTargets <-
        if Set.null (Cost.definingSlots ability slots)
          then pure Nothing
          else Just <$> choosing 0 chosenSeed unannouncedSets
      let -- CR 107.3c: the X the ability's own text defines, which its activator
          -- does not get to choose, read once.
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
          -- CR 101.1, and CR 101.2 for its direction. REJECT rather than clamp.
          overCeiling = case (mCeiling, mAmount) of
            (Just c, Just x) -> x > c
            _ -> False
          -- The floor's side of the same sentence, rejected the same way.
          underFloor = maybe False (< floorX) mAmount
          -- CR 601.2c's slots and their legal recipients, seeded with CR
          -- 601.2b's X: a slot's own CR 202.3 computed bound reads it (Blighted
          -- Nightmare). Binding.fromChoices also stamps the ability object
          -- below, so the offer and the record cannot spell one X two ways.
          --
          -- The SAME seed reaches Target.selectionLegal's joint check below, so
          -- a slot offered against the announced X is not re-judged against no
          -- X.
          --
          -- `unannounced` is False because the announcement is MADE; a fence,
          -- since it changes nothing while the seed carries the value
          -- (Filter.boundUnannounced).
          seed = Map.union chosenSeed (Binding.fromChoices Map.empty mAmount Seq.empty)
          sets = Target.legalSets StackObjectKind.ActivatedAbility (ActivatedAbility.name ability) (Target.requirementsOf Map.empty (ActivatedAbility.modal ability)) (Just pid) False seed srcId slots gs
          aimable = [(Target.aimingRanges (ActivatedAbility.name ability) (Just pid) srcId (Just (Maybe.fromMaybe 0 mAmount)) slots sets gs, fmap Activatable.aimedReferents sets)]
          -- CR 601.4 via CR 602.2b: the chosen modes judged against the
          -- instruction as the announcement settles it (Modal.settle), its
          -- ceiling reading the X just announced, so a "choose up to X" refuses
          -- more modes than the X paid (data/scenarios'
          -- synthetic-tiered-relay-chooses-up-to-the-x-*). The modes were
          -- checked above against no ceiling, CR 601.2b choosing them before X.
          settledSelection = settledGiven seed (Just . Target.countingBy (ActivatedAbility.name ability) (Just pid) seed srcId gs) printedCost
      -- CR 602.2: an activation a player cannot comply with is illegal, and the
      -- X just named is where that can first become true. The gate looks ahead
      -- to CR 601.2c's candidate targets (aimingSomewhere); a choice that
      -- reduces nothing loses the ability at the payment rather than here.
      -- Measured against the POST-X map, exact once the value is named.
      --
      -- Asked before CR 118.13a's announcement below: an X large enough to
      -- leave neither of CR 107.4f's routes payable would leave Mana.announce
      -- with no offer to make.
      --
      -- The announcement is NOT clamped to affordableX: it is honoured and then
      -- loses the ability. An answer outside the offered costs is rejected.
      if xWithdrawn || unchosen || undefinedX || overCeiling || underFloor || not (Modal.selectionSatisfiedBy legal settledSelection chosenModes) || (Foldable.length offeredCosts > 1 && Foldable.notElem printedCost offeredCosts) || not (Activatable.payableCostAt aimable (Maybe.fromMaybe 0 mAmount) facts paying pid srcId gs announcedAtX)
        then reject
        else do
          -- CR 118.13a's announcement, at CR 601.2b's position and not when the
          -- cost is paid.
          --
          -- Measured through the SAME totalling payableCostAt gated on, off the
          -- same adjustments: against the printed cost instead, a reduction
          -- could hide a route and Mana.announce would elide the prompt and pay
          -- life on the player's behalf. Run on the cost carrying the ANNOUNCED
          -- X, CR 601.2b's own order.
          --
          -- CR 601.2f's additional components are on the cost by this point
          -- (Cost.plusComponents): without the added "Sacrifice a land" in
          -- view, a Phyrexian symbol would be offered against a board that has
          -- one land too many.
          --
          -- TARGET-BLIND, unlike the gate above: CR 601.2c's targets are not
          -- announced until below, where the target-aware adjustments (Dwarven
          -- Mauler; Kopala, Warden of Waves) are gathered again.
          let gathered = Cost.activationAdjustments Set.empty facts pid srcId gs
          -- No Phyrexian life record comes back: CR 702.150a reads only what
          -- the player who CAST a spell announced.
          --
          -- CR 701.67a's taps are counted into the totalling the announcement
          -- measures through (Cost.substitutedManas): a half this offer makes
          -- payable is a half CR 601.2b leaves to the payer.
          announcedCost <- Cost.announceNonManaActivation paying (Maybe.fromMaybe 0 mAmount) pid srcId ability gathered gs announcedAtX
          (chosen, drawn, seats) <- maybe (choosing (Maybe.fromMaybe 0 mAmount) seed sets) pure earlyTargets
          State.modify' (Target.rememberDraws (drawKey srcId ability before) slots chosen Map.empty)
          if not (Target.selectionLegal StackObjectKind.ActivatedAbility (ActivatedAbility.name ability) (Target.requirementsOf Map.empty (ActivatedAbility.modal ability)) (Just pid) seed srcId (Maybe.fromMaybe 0 mAmount) slots sets chosen gs)
            then reject
            else do
              -- CR 602.2b / 601.2d: the division among the targets just fixed.
              announcedDivisions <- Target.announceDivision standing (ActivatedAbility.name ability) pid abilId srcId seed slots seats chosen
              case announcedDivisions of
                Nothing -> reject
                Just divisions -> do
                  State.modify' (Target.rememberDraws (drawKey srcId ability before) slots chosen divisions)
                  -- CR 113.7: bind the source permanent under the reserved self
                  -- slot, so "this creature" resolves as a slot read, and CR
                  -- 109.5's "you", the activating player `pid`, under its own.
                  --
                  -- CR 601.2b's announced X is stamped alongside, onto the
                  -- ABILITY object and not the source permanent, which paying
                  -- may sacrifice (Cinder Elemental; CR 113.7a).
                  --
                  -- CR 201.5a: a granted ability that refers to its granter
                  -- binds it too (Referent.granterReferredTo), so CR 608.2h
                  -- reads a granter that has left off its last known
                  -- information.
                  --
                  -- What the source is attached to is stamped too where the
                  -- ability refers to it (Referent.hostReferredTo), so a target
                  -- judged against it survives the source moving: the scenario
                  -- plasma-caster-moved-in-response-still-flips-for-the-blocker.
                  let declared = Projection.delayedSnapshotOf srcId gs
                  State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.bindings = maybe id Binding.setAttachedHost (Monad.guard (Referent.hostReferredTo declared (Left ability)) *> Game.hostOf srcId gs) (maybe id Binding.setGranter (Referent.granterReferredTo declared (Left ability)) (Binding.setAnnouncedTargets chosen (Binding.setThisAbility abilId (Binding.setYou pid (Binding.setTriggerSource srcId (Target.stampChoosers slots seats (Target.stampDefendingPlayers srcId slots chosen g (Binding.setDivisions divisions (Binding.setPaid (maybe Map.empty (Binding.paidObjects Binding.definingCard . Set.singleton . Recipient.ToObject) mDefining) (Map.unions [chosenSeed, optionsPaid, Binding.fromChoices chosen mAmount chosenModes]))))))))))}) abilId (GameState.objects g)})
                  -- CR 601.2c's board, before CR 601.2g/h's window and payment can
                  -- change it: what Event.becameTarget samples below.
                  announced <- State.get
                  -- CR 601.2f through CR 602.2b: the reductions that apply are
                  -- announced (CR 118.7e's choice of half) and then applied to
                  -- the announced cost; the record announced is the record
                  -- applied.
                  --
                  -- CR 601.2f's ORDER is asked at the same seam: Heartstone's
                  -- floor beside Blossoming Tortoise's absence of one on an
                  -- animated Mishra's Foundry. The ANNOUNCED cost goes in
                  -- because the order is chosen against the cost it will be
                  -- applied to.
                  --
                  -- Gathered a SECOND time now that CR 601.2c's targets exist,
                  -- and `totalWith` charges this record's increases and
                  -- reductions. The CR 601.2f components cannot differ, since
                  -- Parun.Codec.CostModifier refuses a target criterion on an
                  -- addition to an activation, so the ones measured above are
                  -- the ones charged below.
                  let aimedAt = Set.unions (fmap Activatable.aimedReferents (Map.elems chosen))
                      targeted = Cost.activationAdjustments aimedAt facts pid srcId gs
                  -- The total comes back confined where the ability says "Spend
                  -- only black mana on X" (Cost.confineX).
                  (adjustments, chosenTotal) <- Cost.announceTotal (ManaNarrowing.onX spendable) (Maybe.fromMaybe 0 mAmount) pid srcId gs announcedCost targeted
                  -- A computed amount is locked in once the targets are chosen
                  -- and before any of the cost is paid.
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
                  State.modify' (ActivationRestriction.logActivation announced pid srcId (Just ability) AbilityKind.NonManaAbility (Set.fromList (Maybe.mapMaybe Recipient.objectOf (Set.toList aimedAt))))
                  -- CR 601.2g/h via Parun.Engine.Cost.pay. The gates above
                  -- prove SOME sequence of choices pays, but Unpaid is
                  -- reachable all the same: a mis-tapped colour is a choice the
                  -- engine must honour (Cost.payMana).
                  --
                  -- CR 701.67a's offer is handed to the PAYMENT rather than
                  -- made here: CR 601.2g's mana window opens first, and the
                  -- payer says how much of the waterbend cost they tap for once
                  -- it closes (Cost.paySubstituting). The bindings the
                  -- substitution makes are dropped, since no printing reads
                  -- back which permanents a waterbend cost tapped.
                  (payment, manaPayment) <- Cost.payNonManaActivation (refused . completedBy) perform before (Just abilId) paying pid srcId ability announcedAtX paidCost
                  completed <- State.gets completedBy
                  case payment of
                    -- CR 602.2b / 601.2i: record that the ability has become
                    -- activated, which is also the whole of CR 606.3's
                    -- once-per-turn limit's storage
                    -- (Activatable.loyaltyActivatedThisTurn). Every rejecting
                    -- path restores `before`, so no rejected activation leaves
                    -- a record of any kind below.
                    Payment.Paid bound -> do
                      -- The next activation draws anew.
                      State.modify' (\g -> g {GameState.bookkeeping = (GameState.bookkeeping g) {Bookkeeping.drawnTargets = Map.delete (drawKey srcId ability before) (Bookkeeping.drawnTargets (GameState.bookkeeping g))}})
                      State.modify' (Event.recordEvent (GameEvent.AbilityActivated (Game.activationPaidFor bound activation)))
                      -- CR 601.2f: what others' effects added to the cost.
                      State.modify' (Event.recordTaxes pid (Natural.length (foldMap ManaPayment.units manaPayment)) (PlayerEffect.activationTaxes aimedAt facts pid srcId gs))
                      -- CR 106.6: the delayed abilities on the mana spent to
                      -- activate it trigger.
                      State.modify' (Cost.armSpentOnAbility pid (foldMap ManaPayment.units manaPayment) (Just abilId))
                      -- CR 608.2h: the slots the PAYMENT bound, folded onto the
                      -- ability object so "the sacrificed creature's power" has
                      -- a name to read at resolution (Jarad, Golgari Lich
                      -- Lord). Onto the ABILITY because the source may itself
                      -- be what was sacrificed (CR 113.7a).
                      State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.bindings = Binding.setPaid bound (Object.bindings o)}) abilId (GameState.objects g)})
                      -- CR 602.2b: which of the spent mana paid the ability's {X}
                      -- (Object.manaSpentOnX), split off CR 601.2f's total the mana
                      -- was spent against, an increase's included.
                      xNow <- State.gets (Game.lookupObject abilId >=> (Binding.amountOf Binding.variableX . Object.bindings))
                      Cost.recordXShares manaPayment pid abilId (Slots.hasRead StaticRead.ReadsManaSpentOnX (Modal.allEffects (ActivatedAbility.modal ability))) (Maybe.listToMaybe =<< ((\x paid -> Cost.splitX Nothing x CostAdjustments.Engine.noAdjustments paid paid) <$> xNow <*> Cost.Type.mana paidCost))
                      -- CR 602.5b: both counted riders' storage.
                      State.modify' (ActivationRestriction.recordActivation srcId ability)
                      -- CR 702.122b / 702.171c / 702.184a: the creatures this
                      -- crew, saddle or station cost tapped crewed the
                      -- Vehicle, saddled the Mount or stationed the permanent
                      -- as they were tapped, so an ability that never resolves
                      -- still leaves the relation (data/scenarios/crew's "a
                      -- countered crew ability still crewed the Vehicle"). One
                      -- event each, since each crewed it (CR 702.122b) and may
                      -- trigger an ability (CR 603.2c). A case on the rule-702
                      -- keyword stamp, never on an effect.
                      let tappedUnder slot = Set.fromList (Maybe.mapMaybe Recipient.objectOf (foldMap Set.toList (Map.lookup slot (Binding.targetsOf bound))))
                          costTapped = Set.union (tappedUnder Binding.tappedForTotalPower) (tappedUnder Binding.tappedPermanent)
                      Foldable.for_ (Keyword.tapKeywordOf =<< stamp) $ \keyword ->
                        Foldable.for_ costTapped $ \creature ->
                          State.modify' (Event.recordEvent (GameEvent.TappedForKeyword TappedForKeyword.MkTappedForKeyword {TappedForKeyword.keyword = keyword, TappedForKeyword.permanent = srcId, TappedForKeyword.creature = creature}))
                      -- CR 602.2b / 601.2h: each permanent a tap component of
                      -- the cost tapped became tapped to pay for this source's
                      -- ability (Vodalian War Machine), recorded at the payment
                      -- for the crew record's reason. The source's own {T} is
                      -- not recorded: no reader can observe it.
                      Cost.recordTapsToPay srcId [Keyword.familyOf =<< stamp] costTapped
                      -- CR 601.2c through CR 602.2b: each chosen object became
                      -- a target of this ability, the ABILITY object and not
                      -- its source permanent (CR 113.7a), under `pid` (CR
                      -- 113.8). After the payment, since everything above can
                      -- still restore `before` and unwind the activation.
                      Event.becameTarget announced abilId StackObjectKind.ActivatedAbility pid Nothing (Target.playerChose slots chosen) chosen
                      Event.selectedAtRandom announced (Target.drewTargets slots seats chosen)
                      -- CR 700.13: and activating it may be a crime.
                      Event.committedCrime announced abilId pid chosen
                      -- CR 406.4 through CR 602.2b: reveal a target drawn out
                      -- of a face-down pile.
                      Foldable.traverse_ (Event.reveal RevealCause.Ordinary pid) drawn
                      -- CR 121.8: a card drawn while paying for the ability
                      -- turns face up and its reveal is offered.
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
