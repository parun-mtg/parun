{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}

-- | What the search bot (Parun.Play.Search) finds worth searching: the actions
-- of a menu, and the declarations of attackers and blockers.
module Parun.Play.Search.Choices where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Action as Engine.Action
import qualified Parun.Engine.Activatable as Activatable
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Combat as Engine.Combat
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Engine.Game
import qualified Parun.Engine.Modal as Engine.Modal
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection.View
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Play.Polarity as Polarity
import qualified Parun.Play.Search.Evaluation as Evaluation
import qualified Parun.Play.Search.Payment as Payment
import qualified Parun.Play.Search.Step as Step
import qualified Parun.Play.Tactics as Tactics
import qualified Parun.Types.Action as Action
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Combat as Combat
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Features as Features
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.InherentTriggerSource as InherentTriggerSource
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.PastActivation as PastActivation
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Polarity as Polarity.Type
import qualified Parun.Types.Program as Program
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.SearchBudget as SearchBudget
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Visibility as Visibility
import qualified Parun.Types.Zone as Zone

-- | A budget whose playouts reach past the next turn, and so the attack made
-- in it.
farther :: SearchBudget.SearchBudget -> SearchBudget.SearchBudget
farther budget = budget {SearchBudget.turns = max 1 (SearchBudget.turns budget), SearchBudget.prompts = max 40 (SearchBudget.prompts budget)}

-- | Whether an action activates an ability whose cost may tap a creature
-- `pid` controls (CR 602.2b) on their own turn, leaving it tapped (CR 502.3)
-- through the next while an opponent has a creature to attack with.
-- Parun.SearchChoicesSpec's Salt Road Patrol is the proof.
exposes :: PlayerId.PlayerId -> GameState.GameState -> Action.Action -> Bool
exposes pid gs action = case action of
  Action.Activate oid ability ->
    let tapping = Foldable.fold (Payment.tapPools pid oid ability gs)
        isCreature = Set.member CardType.Creature . ProjectedCharacteristics.cardTypes . flip Projection.project gs
        opposing x = maybe False (/= pid) (Projection.View.controllerOf x gs)
     in TurnRegisters.activePlayer (GameState.turn gs) == pid
          && Foldable.any isCreature tapping
          && Foldable.any (\x -> opposing x && isCreature x) (GameState.battlefield gs)
  _ -> False

-- | The actions of a priority menu worth searching: all but CR 605.3a's mana
-- abilities activated at priority, which a payment activates as it needs
-- (CR 601.2g), life paid for mana at priority (Action.PayLifeForMana), a
-- 'premature' action, a spell that 'squanders' its card whatever it targets
-- and an ability activated for nothing 'again' this turn, which nothing would
-- stop being activated forever. `top` is 'hasty''s.
options :: Visibility.Visibility -> PlayerId.PlayerId -> GameState.GameState -> [Action.Action] -> [Action.Action]
options top pid gs =
  let early = premature top pid gs
   in filter $ \action -> case action of
        Action.ActivateManaAbility {} -> False
        Action.PayLifeForMana {} -> False
        -- The card named is any of a mana cost, too many to search.
        Action.CastAsAnother {} -> False
        -- CR 733.2a: a shortcut only does what the bot can choose itself.
        Action.RepeatPass -> False
        Action.PassAhead -> False
        _ | early action || squanders pid gs action [] -> False
        Action.Activate oid ability | again gs action -> costly pid oid ability gs
        _ -> True

-- | Whether an action would do as well later: nothing is on the stack to
-- answer, no mana is in `pid`'s pool to lose (CR 500.5), and it 'idles' or is
-- 'hasty'.
premature :: Visibility.Visibility -> PlayerId.PlayerId -> GameState.GameState -> Action.Action -> Bool
premature top pid gs =
  let calm =
        Foldable.null (TurnRegisters.stack (GameState.turn gs))
          && Foldable.all (Foldable.null . Mana.unwrap) (Map.lookup pid (GameState.manaPool gs))
      rushed = hasty top pid gs
   in \action -> calm && (idles gs action || rushed action)

-- | Whether an action casts a spell or activates an ability in `pid`'s own
-- upkeep or draw step that their main phase would offer as well. The upkeep's
-- last chance before the draw (CR 504.1) stands: any action with no card left
-- to draw (CR 104.3c), and one that 'Polarity.arranges' a library, `top` saying
-- whether `pid` knows their library's top card: Visible where the caller can't
-- tell, which judges fewer actions hasty. Left to the playouts it ties with
-- waiting but for luck, playing the turn out alike. Parun.SearchChoicesSpec's
-- Tiger Claws and Zog, Triceraton Castaway are the proof.
hasty :: Visibility.Visibility -> PlayerId.PlayerId -> GameState.GameState -> Action.Action -> Bool
hasty top pid gs =
  let turn = GameState.turn gs
      before = TurnRegisters.phase turn == Phase.Beginning BeginningStep.Upkeep
      drawn = TurnRegisters.phase turn == Phase.Beginning BeginningStep.DrawStep
      decked = Foldable.null (Map.findWithDefault mempty pid (GameState.library gs))
      early = TurnRegisters.activePlayer turn == pid && (drawn || (before && not decked))
      -- Shared by every action judged: a menu is dear.
      later = fst (Engine.Action.legalMenu pid gs {GameState.turn = turn {TurnRegisters.phase = Phase.PrecombatMain}})
      waits effects action = not (before && Foldable.any (Polarity.arranges top) effects) && Foldable.elem action later
   in \action ->
        early && case action of
          Action.Cast oid _ _ -> waits (foldMap (Engine.Modal.allEffects . Face.spell) (Engine.Game.faceOf oid gs)) action
          Action.Activate _ ability -> waits (Engine.Modal.allEffects (ActivatedAbility.modal ability)) action
          _ -> False

-- | Whether an action pays mana alone to pump until end of turn (CR 514.2) a
-- creature neither attacking nor blocking, which it could as well do once the
-- creature is: no restriction (CR 602.5b) but a count of activations. A pump
-- of anything but its source waits for any creature to attack or block. Left
-- to the playouts it wins by scaring off an attack ('Tactics.attackers') that
-- waiting would punish. Parun.SearchChoicesSpec's Weaselback Redcap is the proof.
idles :: GameState.GameState -> Action.Action -> Bool
idles gs action = case action of
  Action.Activate oid ability ->
    let cost = ActivatedAbility.cost ability
        fighting = combatants gs
        effects = Engine.Modal.allEffects (ActivatedAbility.modal ability)
        waits effect = case Polarity.pumped effect of
          Just (ObjectRef.InSlot slot) | slot == Binding.triggerSource -> Set.notMember oid fighting
          Just _ -> Set.null fighting
          Nothing -> False
        counted restriction = case restriction of
          ActivationRestriction.TimesEachTurn _ -> True
          ActivationRestriction.TimesEver _ -> True
          _ -> False
     in Foldable.null (Cost.components cost)
          && Foldable.all counted (ActivatedAbility.restrictions ability)
          && not (Foldable.null effects)
          && Foldable.all waits effects
  _ -> False

-- | The creatures attacking or blocking (CR 508.1k, 509.1g).
combatants :: GameState.GameState -> Set.Set ObjectId.ObjectId
combatants gs =
  let combat = TurnRegisters.combat (GameState.turn gs)
   in Map.keysSet (Combat.attackers combat) <> Foldable.fold (Combat.blockers combat)

-- | Whether an action, `steps` its line so far, spends a card from `pid`'s
-- hand on a pump until end of turn (CR 514.2) of nothing it would help: no
-- creature of theirs 'relieved', or none among its targets once those are
-- known. A modal spell is judged by its modes 'chosenBy' the line. A spell that
-- may repay its card, or may not wait, is not judged: one doing more than pump
-- and gain life, with buyback (CR 702.27a), triggering
-- when cast, castable only at times, or with another face. One gaining life
-- stands while `pid` is in 'peril'. Left to the playouts the life outscores the card.
-- Parun.SearchChoicesSpec's Moment of Triumph and Mouser Attack! are the proof.
squanders :: PlayerId.PlayerId -> GameState.GameState -> Action.Action -> [Step.Step] -> Bool
squanders pid gs action steps =
  let repaid keyword = case keyword of
        Keyword.Buyback _ -> True
        Keyword.Cascade -> True
        _ -> False
      gaining effect = case effect of
        Effect.GainLife _ -> True
        _ -> False
      helpful effect = Monad.guard (Polarity.polarity (const True) (const False) effect == Just Polarity.Type.Helps) *> Polarity.pumped effect
      -- The recipients of each slot known, none where none was announced.
      recipientsOf step = case step of
        Step.Targeted targets -> targets
        Step.Announced counts -> Set.empty <$ Map.filter (== 0) counts
        _ -> Map.empty
      aimedAt = Map.unions (fmap recipientsOf steps)
      effectsOf modal = foldMap (Foldable.toList . Mode.allEffects . snd) (Engine.Modal.chosenModes (chosenBy steps modal) modal)
   in case action of
        Action.Cast oid _ Facing.FaceUp
          | fmap Object.zone (Engine.Game.lookupObject oid gs) == Just Zone.Hand,
            Just card <- Engine.Game.cardOf oid gs,
            face :| [] <- Card.faces card,
            Foldable.null (Face.castingRestrictions face),
            Foldable.null (Face.triggeredAbilities face),
            not (Foldable.any repaid (Map.keys (Face.keywords face))),
            (gains, pumps) <- List.partition gaining (effectsOf (Face.spell face)),
            Just refs@(_ : _) <- traverse helpful pumps ->
              let instant = Set.member CardType.Instant (ProjectedCharacteristics.cardTypes (Projection.project oid gs))
                  helped = relieved instant pid gs
                  misses = Set.disjoint helped . foldMap Set.singleton . Recipient.objectOf
                  missed ref = case ref of
                    ObjectRef.InSlot slot -> maybe False (Foldable.all misses) (Map.lookup slot aimedAt)
                    _ -> False
               in (Set.null helped || Foldable.all missed refs) && (Foldable.null gains || not (peril instant pid gs))
        _ -> False

-- | The modes a spell's line so far may have chosen (CR 601.2b): those it names;
-- else, one legal selection being taken unasked (Engine.Modal.forcedSelection),
-- every mode but those whose targets it chose none of (CR 700.2c).
chosenBy :: [Step.Step] -> Modal.Modal card ability -> Seq.Seq ModeIndex.ModeIndex
chosenBy steps modal =
  let modesOf step = case step of
        Step.Moded modes -> Just modes
        _ -> Nothing
      slotsOf step = case step of
        Step.Targeted targets -> Map.keysSet targets
        Step.Announced counts -> Map.keysSet counts
        _ -> Set.empty
      aims step = case step of
        Step.Targeted _ -> True
        _ -> False
      slots = foldMap slotsOf steps
      possible mode = not (Foldable.any aims steps) || Map.null (Mode.targetSlots mode) || not (Set.disjoint slots (Map.keysSet (Mode.targetSlots mode)))
      indexed = zip (fmap ModeIndex.MkModeIndex [0 ..]) (Foldable.toList (Modal.modes modal))
   in Maybe.fromMaybe (Seq.fromList (fmap fst (filter (possible . snd) indexed))) (Maybe.listToMaybe (Maybe.mapMaybe modesOf steps))

-- | The creatures `pid` controls that a pump may help now: each fighting with
-- combat damage still to come (CR 510.4), and each an object on the stack may
-- affect, targeting it or nothing. By a sorcery (`instant` False), which can't
-- wait for either, every one until combat is over.
relieved :: Bool -> PlayerId.PlayerId -> GameState.GameState -> Set.Set ObjectId.ObjectId
relieved instant pid gs =
  let turn = GameState.turn gs
      mine oid = Projection.View.controllerOf oid gs == Just pid && Set.member CardType.Creature (ProjectedCharacteristics.cardTypes (Projection.project oid gs))
      affected oid =
        Foldable.any
          ( \object ->
              let targets = Foldable.fold (Projection.View.targetSlotsOfStackObject gs object)
               in disturbs (chosenEffects object gs) && (Set.null targets || Foldable.any ((== Just oid) . Recipient.objectOf) targets)
          )
          (TurnRegisters.stack turn)
      ready oid
        | instant = (damageAhead gs && Set.member oid (combatants gs)) || affected oid
        | otherwise = TurnRegisters.phase turn /= Phase.PostcombatMain
   in Set.filter (\oid -> ready oid && mine oid) (GameState.battlefield gs)

-- | Whether this combat has a combat damage step yet to deal its damage (CR
-- 510.4): priority in one comes once it is dealt (CR 510.3).
damageAhead :: GameState.GameState -> Bool
damageAhead gs =
  let turn = GameState.turn gs
   in case TurnRegisters.phase turn of
        Phase.Combat CombatStep.CombatDamage -> Seq.lookup 0 (TurnRegisters.remaining turn) == Just (Phase.Combat CombatStep.CombatDamage)
        Phase.Combat step -> step < CombatStep.CombatDamage
        _ -> False

-- | Whether life now may matter to `pid`: the unblocked attackers and the
-- objects on the stack about to harm them may leave them less than
-- Tactics.frail, one doing so by no printed number always. An instant may wait
-- where nothing is about to; a sorcery may not.
peril :: Bool -> PlayerId.PlayerId -> GameState.GameState -> Bool
peril instant pid gs =
  let combat = TurnRegisters.combat (GameState.turn gs)
      swings = do
        Monad.guard (damageAhead gs)
        (attacker, attacked) <- Map.toList (Combat.attackers combat)
        Monad.guard (attacked == AttackTarget.OfPlayer pid && Foldable.null (Map.findWithDefault Set.empty attacker (Combat.blockers combat)))
        pure (Just (Tactics.dealt (Tactics.fighter Map.empty gs attacker)))
      cast = do
        object <- TurnRegisters.stack (GameState.turn gs)
        let effects = chosenEffects object gs
            slots = Projection.View.targetSlotsOfStackObject gs object
            sized damage = if damage > 0 then Just damage else Nothing
        if Foldable.all Set.null slots
          then Nothing <$ Monad.guard (Projection.View.controllerOf object gs /= Just pid && Foldable.any ((== Just Polarity.Type.Harms) . Polarity.polarity (const True) (const True)) effects)
          else do
            (slot, recipients) <- Map.toList slots
            Monad.guard (Foldable.any ((== Just pid) . Recipient.playerOf) recipients)
            Monad.guard (Polarity.slotPolarity slot effects == Just Polarity.Type.Harms)
            pure (sized (Polarity.damageTo slot effects))
      blows = swings <> cast
   in not (instant && Foldable.null blows)
        && maybe True (\taken -> Tactics.lifeOf pid gs - Foldable.sum taken < Tactics.frail) (sequenceA blows)

-- | Whether an action activates an ability already activated this turn (CR
-- 602.2) whose whole cost is {0}, or {X}, which X = 0 pays with nothing (CR
-- 107.3a, 118.5).
again :: GameState.GameState -> Action.Action -> Bool
again gs action = case action of
  Action.Activate oid ability ->
    let cost = ActivatedAbility.cost ability
        weightless symbol = symbol == ManaSymbol.Variable || symbol == ManaSymbol.Generic 0
     in Foldable.null (Cost.components cost)
          && Foldable.null (ActivatedAbility.costChoices ability)
          && Maybe.isNothing (ActivatedAbility.definedX ability)
          && Foldable.any (Foldable.all weightless . ManaCost.unwrap) (Cost.mana cost)
          && Foldable.any (\past -> ObjectSnapshot.object (PastActivation.source past) == oid && PastActivation.ability past == Just ability) (Turn.activationsThisTurn gs)
  _ -> False

-- | Whether `pid` could activate the ability for an {X} of 1 or more.
costly :: PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> GameState.GameState -> Bool
costly pid oid ability gs =
  let cost = ActivatedAbility.cost ability
      floored = ability {ActivatedAbility.cost = cost {Cost.components = CostComponent.VariableAtLeast 1 : Cost.components cost}}
   in Foldable.any (Foldable.elem ManaSymbol.Variable . ManaCost.unwrap) (Cost.mana cost)
        && not (Foldable.null (Activatable.announceable pid oid floored gs))

-- | The declarations of attackers searched, from the creatures offered (CR
-- 508.1a): every subset of up to 'widest' declarations, else none, all, each
-- creature alone and all but each. The engine judges each (CR 508.1c, 508.1d).
attacks :: [ObjectId.ObjectId] -> [[ObjectId.ObjectId]]
attacks offered
  | 2 ^ Foldable.length offered <= widest = List.subsequences offered
  | otherwise = ListUtils.nubOrd ([[], offered] <> fmap pure offered <> fmap (\oid -> List.delete oid offered) offered)

-- | 'attacks', with the declaration the rules of thumb make
-- (Tactics.attackers), which more creatures than 'attacks' searches every
-- subset of may leave out, less the imprudent (Tactics.prudent): a playout
-- cut off before the swing back cannot see it.
attackChoices :: PlayerId.PlayerId -> [ObjectId.ObjectId] -> GameState.GameState -> [[ObjectId.ObjectId]]
attackChoices pid offered gs =
  let declared = Tactics.attackers pid offered gs
   in Tactics.prudent pid offered gs (ListUtils.nubOrdOn Set.fromList (attacks offered <> [filter (\oid -> Foldable.elem oid declared) offered]))

-- | 'blocks', with the declaration the rules of thumb make
-- (Tactics.blockers).
blockChoices :: PlayerId.PlayerId -> [(ObjectId.ObjectId, [ObjectId.ObjectId])] -> GameState.GameState -> [Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId)]
blockChoices pid candidates gs = ListUtils.nubOrd (blocks candidates <> [Tactics.blockers pid candidates gs])

-- | The declarations of blockers, each without the creatures it throws away
-- while `pid`'s life is in no danger: those that die to attackers left
-- standing and leave `pid` a card down, by 'undisturbed'; one illegal without
-- them (CR 509.1b-c) is dropped. All stand where blocking nothing leaves `pid`
-- less life than Tactics.frail, or where combat cannot be restarted
-- ('firstBlocks'), and one stands where `pid` could respond to it, a playout
-- judging what a trick makes of the block. Parun.SearchContestSpec's Spined
-- Wurm is the proof.
thrifty :: PlayerId.PlayerId -> GameState.GameState -> [Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId)] -> [Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId)]
thrifty pid gs declarations =
  let cards after = maybe 0 (\count -> Features.hand count + Features.permanents count) (Map.lookup pid (Evaluation.featuresOfAll after))
      standing after oid = Set.member oid (GameState.battlefield after)
      spare unblocked declared = case undisturbed pid declared gs of
        Just (False, after)
          | cards after < cards unblocked,
            kept <- Map.filterWithKey (\blocker attackers -> standing after blocker || not (Foldable.all (standing after) attackers)) declared,
            kept /= declared ->
              if Engine.Combat.legalBlockDeclaration pid kept gs then spare unblocked kept else Nothing
        _ -> Just declared
   in case undisturbed pid Map.empty gs of
        Just (_, unblocked)
          | firstBlocks pid gs && Tactics.lifeOf pid unblocked >= Tactics.frail ->
              ListUtils.nubOrd (Maybe.mapMaybe (spare unblocked) declarations)
        _ -> declarations

-- | The game as combat ends once `pid` declares these blockers (CR 509.1) and
-- every player passes, and whether `pid` had an action that 'responds'
-- before damage; Nothing where the game ends first or asks too much.
undisturbed :: PlayerId.PlayerId -> Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId) -> GameState.GameState -> Maybe (Bool, GameState.GameState)
undisturbed pid declared world =
  let go :: Int -> Bool -> Bool -> Program.Program (Asked.Asked GameState.GameState) a -> Maybe (Bool, GameState.GameState)
      go left blocked responded program = case program of
        Program.Then asked _ k ->
          let gs = Asked.game asked
              continuing = go (left - 1) blocked responded . k
           in case (TurnRegisters.phase (GameState.turn gs), Asked.prompt asked) of
                (Phase.Combat step, prompt)
                  | left == 0 -> Nothing
                  | otherwise -> case prompt of
                      Prompt.DeclareBlockers _ defender _ _
                        | defender == pid && not blocked -> go (left - 1) True responded (k declared)
                      Prompt.ChooseAction _ holder menu ->
                        go (left - 1) blocked (responded || (holder == pid && step == CombatStep.DeclareBlockers && Foldable.any (responds gs) (options Visibility.Visible pid gs menu))) (k Action.Pass)
                      _ -> continuing (Maybe.fromMaybe (Replay.defaultAnswer prompt) (Tactics.judged asked))
                _ -> Just (responded, gs)
        Program.Return _ -> Nothing
   in go 200 False False (State.runStateT Engine.resumeTurnBasedAction world)

-- | Whether an action could change a combat: any but a pass, and a spell or
-- ability whose every effect only has a player draw, discard, mill, or gain
-- or lose life (Polarity.polarity), as cycling's.
responds :: GameState.GameState -> Action.Action -> Bool
responds gs action =
  let telling effects = Foldable.null effects || disturbs effects
   in case action of
        Action.Pass -> False
        Action.Cast oid _ _ -> telling (foldMap (Engine.Modal.allEffects . Face.spell) (Engine.Game.faceOf oid gs))
        Action.Activate _ ability -> telling (Engine.Modal.allEffects (ActivatedAbility.modal ability))
        _ -> True

-- | Whether some effect does more than have a player draw, discard, mill, or
-- gain or lose life (Polarity.polarity).
disturbs :: [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> Bool
disturbs = Foldable.any (Maybe.isNothing . Polarity.polarity (const False) (const True))

-- | The declarations of blockers searched, from the creatures offered, each
-- with the attackers it may block (CR 509.1a-b): every one blocking at most
-- one attacker each, where there are up to 'widest', else none, each blocker
-- alone on each attacker, every blocker on each attacker, and each rotation
-- of the blockers over the attackers, every blocker blocking or one an
-- attacker, each dropping the pairs not offered. The engine judges each
-- (CR 509.1b, 509.1c).
blocks :: [(ObjectId.ObjectId, [ObjectId.ObjectId])] -> [Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId)]
blocks candidates
  | Foldable.product (fmap (toInteger . (+ 1) . Foldable.length . snd) candidates) <= toInteger widest = fmap (Map.fromList . Maybe.catMaybes) (traverse (\(blocker, blockable) -> Nothing : fmap (\attacker -> Just (blocker, Set.singleton attacker)) blockable) candidates)
  | otherwise =
      let blockers = fmap fst candidates
          attacked = ListUtils.nubOrd (Foldable.concatMap snd candidates)
          offered blocker attacker = maybe False (Foldable.elem attacker) (lookup blocker candidates)
          declared pairs =
            Map.fromList
              (fmap (Bifunctor.second Set.singleton) (filter (uncurry offered) pairs))
          rotated k = foldMap (drop k . NonEmpty.toList . NonEmpty.cycle) (NonEmpty.nonEmpty attacked)
       in ListUtils.nubOrd
            ( Map.empty
                : ( do
                      (blocker, blockable) <- candidates
                      attacker <- blockable
                      pure (Map.singleton blocker (Set.singleton attacker))
                  )
                  <> fmap (\attacker -> declared (fmap (\blocker -> (blocker, attacker)) blockers)) attacked
                  <> Foldable.concatMap (\k -> [declared (zip blockers (rotated k)), declared (zip blockers (take (Foldable.length attacked) (rotated k)))]) [0 .. Foldable.length attacked - 1]
            )

-- | The most declarations 'attacks' and 'blocks' search exhaustively, and
-- the most lines 'Aim.deepest' gives but through one step.
widest :: Int
widest = 16

-- | The most answers searched to a prompt a kept line has none for, past
-- which the playout policy answers it: a few targets among a dozen creatures
-- are hundreds of choices, each played out.
broadest :: Int
broadest = 40

-- | Whether `pid` makes the first declaration of blockers, the only one
-- Engine.resumeTurnBasedAction restarts: the first defending player's, from
-- no piles (CR 509.1, Combat.declareBlockers).
firstBlocks :: PlayerId.PlayerId -> GameState.GameState -> Bool
firstBlocks pid gs =
  let combat = TurnRegisters.combat (GameState.turn gs)
   in fmap (Engine.Game.primaryOf gs) (Maybe.listToMaybe (Combat.defenders combat)) == Just pid && Maybe.isNothing (Combat.pileBlocks combat)

-- | Whether a decision is searched: a choice among two or more at a
-- 'restartable' decision.
searchable :: Asked.Asked GameState.GameState r -> Decider.Decider -> PlayerId.PlayerId -> [a] -> Bool
searchable asked decider pid choices = Foldable.length (take 2 choices) == 2 && restartable asked decider pid

-- | Whether a decision can be asked again: the player deciding for
-- themselves (CR 724.1), in a step of the main game, where
-- Engine.resumePriority or Engine.resumeTurnBasedAction restarts it.
restartable :: Asked.Asked GameState.GameState r -> Decider.Decider -> PlayerId.PlayerId -> Bool
restartable asked decider pid =
  let gs = Asked.game asked
   in Decider.unwrap decider == pid
        && Foldable.null (Asked.enclosing asked)
        && Foldable.null (GameState.turnMarkers gs)
        && Map.null (GameState.parkedTurns gs)

-- | The effects the stack object `oid` may carry out: an ability's every
-- mode's, a spell's face's every mode's (Engine.Modal.allEffects).
stackEffects :: ObjectId.ObjectId -> GameState.GameState -> [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)]
stackEffects oid gs = foldMap Engine.Modal.allEffects (snd (stackModals oid gs))

-- | The effects of the modes chosen for `oid` (CR 601.2b), and its shared
-- clauses', once they are bound; 'stackEffects' before.
chosenEffects :: ObjectId.ObjectId -> GameState.GameState -> [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)]
chosenEffects oid gs = case foldMap (Binding.modesOf . Object.bindings) (Engine.Game.lookupObject oid gs) of
  chosen
    | Seq.null chosen -> stackEffects oid gs
    | otherwise -> foldMap (\modal -> Engine.Modal.modesEffects chosen modal <> Foldable.toList (Mode.allEffects (Engine.Modal.sharedMode modal))) (snd (stackModals oid gs))

-- | The stack object `oid`'s kind (CR 601.2c's announcement roads) and the
-- modal payloads it may carry out: an ability's, a spell's face's.
stackModals :: ObjectId.ObjectId -> GameState.GameState -> (StackObjectKind.StackObjectKind, [Modal.Modal Card.Card (GrantedAbility.GrantedAbility Card.Card)])
stackModals oid gs = case fmap Object.source (Engine.Game.lookupObject oid gs) of
  Just (Source.OfAbility src) -> (StackObjectKind.ActivatedAbility, [ActivatedAbility.modal (ActivatedAbilitySource.ability src)])
  Just (Source.OfTrigger src) -> (StackObjectKind.TriggeredAbility, [TriggeredAbility.modal (TriggeredAbilitySource.ability src)])
  Just (Source.OfInherentTrigger src) -> (StackObjectKind.TriggeredAbility, [TriggeredAbility.modal (InherentTriggerSource.ability src)])
  _ -> (StackObjectKind.Spell, fmap Face.spell (Foldable.toList (Projection.View.spellFaceOf oid gs)))
