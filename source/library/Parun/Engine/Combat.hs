{-# LANGUAGE Safe #-}

module Parun.Engine.Combat where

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
import qualified Data.Ord as Ord
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.AttackCost as AttackCost
import qualified Parun.Engine.AttackRequirement as AttackRequirement
import qualified Parun.Engine.Battle as Battle
import qualified Parun.Engine.BlockCost as BlockCost
import qualified Parun.Engine.BlockPermission as BlockPermission
import qualified Parun.Engine.BlockRequirement as BlockRequirement
import qualified Parun.Engine.CombatRestriction as CombatRestriction
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Defender as Defender
import qualified Parun.Engine.Event.Binding as Event.Binding
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Status as Event
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword.Engine
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Players as Players
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Requirement as Requirement
import qualified Parun.Engine.RulePermission as RulePermission
import qualified Parun.Engine.Snapshot as Snapshot
import qualified Parun.Engine.Summoning as Summoning
import qualified Parun.Engine.TapRole as TapRole
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.AttackChoice as AttackChoice
import qualified Parun.Types.AttackOption as AttackOption
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.AttackerBlocked as AttackerBlocked
import qualified Parun.Types.AttackerDeclared as AttackerDeclared
import qualified Parun.Types.AttackerUnblocked as AttackerUnblocked
import qualified Parun.Types.BecameAttacked as BecameAttacked
import qualified Parun.Types.BecameBlocking as BecameBlocking
import qualified Parun.Types.BlockChoice as BlockChoice
import qualified Parun.Types.BlockProducer as BlockProducer
import qualified Parun.Types.BlockRole as BlockRole
import qualified Parun.Types.BlocksDeclared as BlocksDeclared
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Combat as Combat
import qualified Parun.Types.CombatDeclaration as CombatDeclaration
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.Enlisted as Enlisted
import qualified Parun.Types.Exert as Exert
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.HandedChoice as HandedChoice
import qualified Parun.Types.InstructedAct as InstructedAct
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LeftOut as LeftOut
import qualified Parun.Types.ManaAbilityPerformer as ManaAbilityPerformer
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.PayOffer as PayOffer
import qualified Parun.Types.PaymentDecision as PaymentDecision
import qualified Parun.Types.PendingEntryEffect as PendingEntryEffect
import qualified Parun.Types.PlayerEffect as PlayerEffect.Type
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.RowSource as RowSource
import qualified Parun.Types.RuleWaiver as RuleWaiver
import qualified Parun.Types.SeatSide as SeatSide
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TapCause as TapCause
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Undoing as Undoing

emptyCombat :: Combat.Combat
emptyCombat =
  Combat.MkCombat
    { Combat.attackers = Map.empty,
      Combat.blockers = Map.empty,
      Combat.struckFirst = Nothing,
      Combat.joinedUnder = Map.empty,
      Combat.attackedUnder = Map.empty,
      Combat.attackedControlledBy = Map.empty,
      Combat.attackedProtectedBy = Map.empty,
      Combat.attacked = Set.empty,
      Combat.declaredAttacked = Set.empty,
      Combat.declaredAttackedBy = Map.empty,
      Combat.declaredAttackedThisStep = Set.empty,
      Combat.declaredAttackers = Set.empty,
      Combat.hadToAttack = Set.empty,
      Combat.declaredBlockers = Set.empty,
      Combat.blockersDeclared = False,
      Combat.attackingNothing = Set.empty,
      Combat.blockingNothing = Set.empty,
      Combat.removedDefending = Map.empty,
      Combat.defenders = [],
      Combat.barred = [],
      Combat.bands = [],
      Combat.pileBlocks = Nothing,
      Combat.blockedBy = Map.empty
    }

-- CR 511.3: as the end of combat step ends, everything is removed from combat.
-- Combat.defenders is reset alongside on CR 506.2's authority (the designation is
-- scoped to the combat phase) and Combat.blockersDeclared on CR 506.8c's (the
-- next combat phase asks CR 506.8b's question afresh).
--
-- Engine.runStep calls this as the step ENDS, not from runTurnBasedActions: CR
-- 511.1 gives this step no turn-based action. CR 725.1d and CR 725.2d ask for
-- the same removal at a different moment, so Resolve's Effect.EndTurn arm calls
-- it too, guarded on the turn having been ended during a combat phase, and its
-- Effect.EndCombatPhase arm inside CR 725.2g's guard.
clearCombat :: GameState.GameState -> GameState.GameState
clearCombat gs =
  gs
    { GameState.turn =
        (GameState.turn gs)
          { TurnRegisters.combat = emptyCombat
          }
    }

-- CR 508.6 on CR 500.1's span: "you've been attacked this step" is a question
-- about one step, so the record answering it ends with the step. Engine.runStep
-- calls this as EVERY step ends, clearCombat's sibling in placement and its
-- opposite in reach -- CR 500.11 lets any step be skipped, so a reset that ran
-- only in the combat steps (or only as the combat phase ends, where CR 511.3
-- puts clearCombat) would strand the record into a later turn whenever the step
-- carrying it never happened.
clearAttackedThisStep :: GameState.GameState -> GameState.GameState
clearAttackedThisStep gs =
  gs
    { GameState.turn =
        (GameState.turn gs)
          { TurnRegisters.combat = (TurnRegisters.combat (GameState.turn gs)) {Combat.declaredAttackedThisStep = Set.empty}
          }
    }

-- CR 508.8: if no creatures were declared as attackers or put onto the
-- battlefield attacking, skip the declare blockers and combat damage steps.
-- Engine.endStep asks it as the declare attackers step ENDS.
--
-- Combat.attacked and NOT Map.null on Combat.attackers: CR 506.4's removal takes
-- away the attacking, never the declaration, so asking the map skipped both steps
-- for a lone attacker a Ray of Command took during the step.
skipEmptyCombat :: GameState.GameState -> GameState.GameState
skipEmptyCombat gs =
  if Set.null (Combat.attacked (TurnRegisters.combat (GameState.turn gs)))
    then
      gs
        { GameState.turn =
            (GameState.turn gs)
              { TurnRegisters.remaining = Turn.dropSkippedCombatSteps (TurnRegisters.phase (GameState.turn gs)) (TurnRegisters.remaining (GameState.turn gs))
              }
        }
    else gs

-- CR 506.2a: the candidates the attacking player chooses from (CR 102.1, CR
-- 806.1), and under CR 802.2 the defending players themselves -- the whole list
-- rather than one of it. CR 102.3's teammates are not among them, which is what
-- Game.areOpponents answers and Parun.TeamSpec's "CR 102.3 a creature cannot
-- attack its controller's teammate" proves.
--
-- APNAP order (CR 101.4), not player-id order, so the first entry is the next
-- seat rather than the lowest id -- and so that designateDefenders can hand the
-- list to Combat.defenders unchanged, CR 802.4 and CR 802.5 both reading it in
-- that order. Game.turnOrderFrom is the SEATING roster rotated, so it still names
-- a departed seat; stillPlaying is what drops one.
--
-- CR 803.1a and CR 803.1b are that same list cut to ONE SEAT: under attack left
-- only the opponent seated immediately to the attacking player's left may be
-- attacked, and under attack right only the one immediately to their right. The
-- planeswalker and battle halves of those two rules need no clause of their own
-- -- they name what the same one opponent controls or protects, and every
-- attackable planeswalker and battle in this module is already derived from the
-- defending players.
--
-- The seat and not the nearest survivor: CR 803.1a's second sentence says that
-- if the nearest opponent to the left is more than one seat away the player
-- can't attack, so the adjacent SEAT being empty is no attack rather than a
-- fallback to whoever is beyond it. That is what filtering the neighbouring
-- seat through the still-playing list expresses -- Game.turnOrderFrom keeps a
-- departed seat, so it is the emptied seat itself that is named and then
-- dropped. Later turns too:
-- docs/decisions/whether-attack-left-closes-up-over-a-seat-that-emptied.md.
--
-- CR 801.3 cuts the same list to the opponents within the attacking player's range
-- of influence, and so needs no clause for planeswalkers and battles either; no
-- opponent in range leaves the list empty, which is its "can't attack".
--
-- Left is the next seat in GameState.seating and right is the previous one --
-- the two ends of the roster rotated to the active player, their own seat
-- removed. Game.seatsFrom, a seat walk, so a reversed turn order (Aeon Engine)
-- leaves left and right where they sit; not Game.apnapOrder, which also
-- regroups the seats by team under CR 805.6.
attackableOpponents :: GameState.GameState -> [PlayerId.PlayerId]
attackableOpponents = gathered attackableBy

-- CR 805.10a: under the shared team turns option every player on the active
-- team is an attacking player, so the turn's list gathers each one's own
-- (`perSeat`), still in APNAP order from the active seat. Just the active
-- seat's otherwise ('sideOf').
gathered :: (PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]) -> GameState.GameState -> [PlayerId.PlayerId]
gathered perSeat gs =
  let active = TurnRegisters.activePlayer (GameState.turn gs)
      reach = Foldable.concatMap (\x -> perSeat x gs) (sideOf active gs)
   in filter (\x -> Foldable.elem x reach) (Game.turnOrderFrom active gs)

-- attackableOpponents for one attacking player, `pid`.
attackableBy :: PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
attackableBy pid gs =
  let others = drop 1 (Game.seatsFrom SeatSide.Leftward pid gs)
      opponents = opponentsInRangeOf pid gs
      seatedAt neighbour = filter (\p -> Just p == neighbour) opponents
      beside = filter (\p -> Foldable.elem p (Game.neighbours pid gs))
      allowed = case GameSettings.attackOption (MatchScope.settings (GameState.match gs)) of
        Just AttackOption.Leftward -> seatedAt (Maybe.listToMaybe others)
        Just AttackOption.Rightward -> seatedAt (Maybe.listToMaybe (reverse others))
        -- CR 809.3c: either neighbour, over CR 801.2c's seats rather than the
        -- roster (Game.neighbours), so a seat emptied before this turn has
        -- closed up. Under shared team turns each attacking player's own
        -- neighbours:
        -- docs/decisions/whether-an-emperor-games-shared-team-turns-keep-the-adjacent-attack.md.
        Just AttackOption.Adjacent -> beside opponents
        -- Exhaustive rather than a wildcard, so a further attack option is named
        -- by -Werror here instead of silently inheriting CR 507.1's
        -- unrestricted list.
        Just AttackOption.MultiplePlayers -> opponents
        Nothing -> opponents
   in -- CR 811.4: Alternating Teams cuts whatever the option allowed to the
      -- opponents seated next to the attacker -- a no-op under attack left or
      -- right, two seats under attack multiple players (CR 811.2b). "Seated
      -- next to" is read as CR 809.3c's identical phrase is, over
      -- Game.neighbours.
      --
      -- The opponents it cuts are still CR 802.2's defending players;
      -- designateDefenders files them as Combat.barred.
      if GameSettings.alternatingTeams (MatchScope.settings (GameState.match gs)) then beside allowed else allowed

-- CR 801.3: the attacking players' opponents still playing and within the
-- range of influence of one of them, in APNAP order -- attackableOpponents
-- before any attack option or CR 811.4 cuts it. Under CR 802.2 these are the
-- defending players: CR 802.2 names every opponent, but CR 801.2's range
-- covers attacking and making choices, so an opponent outside it is not
-- designated.
opponentsInRange :: GameState.GameState -> [PlayerId.PlayerId]
opponentsInRange = gathered opponentsInRangeOf

-- opponentsInRange for one attacking player, `pid`.
opponentsInRangeOf :: PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
opponentsInRangeOf pid gs =
  let playing = Game.stillPlaying gs
   in filter (\p -> Game.areOpponents gs pid p && Foldable.elem p playing && Game.inRangeOf pid p gs) (Game.turnOrderFrom pid gs)

-- CR 801.3 / 809.3c under CR 805.10a: whether a creature `pid` controls may
-- attack `target`, whose defending player the gathered list holds for some
-- attacking player, perhaps not `pid`. Only shared team turns gather more than
-- one seat's list, so every target passes otherwise.
withinReach :: PlayerId.PlayerId -> GameState.GameState -> AttackTarget.AttackTarget -> Bool
withinReach pid gs target
  | GameSettings.sharedTeamTurns (MatchScope.settings (GameState.match gs)) = Foldable.all (\x -> Foldable.elem x (attackableBy pid gs)) (targetDefender target gs)
  | otherwise = True

-- withinReach for the controller of the creature `oid`: CR 801.3 / 508.7e's
-- cut on what that creature may attack, be it declared, put onto the
-- battlefield attacking or reselected.
withinControllerReach :: ObjectId.ObjectId -> GameState.GameState -> AttackTarget.AttackTarget -> Bool
withinControllerReach oid gs target = Foldable.all (\controller -> withinReach controller gs target) (Projection.controllerOf oid gs)

-- CR 508.1b: what the active player may announce a chosen creature is attacking,
-- for ONE defending player -- which player, planeswalker or battle. CR 506.2's
-- second sentence is the same list scoped to a two-player game, and
-- declarableTargets is CR 802.3's, over every defending player.
--
-- The defending player is FIRST, the one candidate that exists on every board, so
-- an interpreter taking the head gets what Replay.defaultAnswer's fallback gives.
-- Derived at DECLARATION and again at damage assignment (stillAttacked below);
-- re-asking this filter is HALF of CR 506.4's removal, the other half being the
-- record noteAttackingNothing keeps so that a removal already sampled cannot be
-- re-derived away.
attackTargets :: PlayerId.PlayerId -> GameState.GameState -> NonEmpty.NonEmpty AttackTarget.AttackTarget
attackTargets defender gs =
  AttackTarget.OfPlayer defender
    :| fmap AttackTarget.OfPlaneswalker (attackablePlaneswalkers defender gs)
      <> fmap AttackTarget.OfBattle (attackableBattles defender gs)

-- CR 508.1c through CR 802.3a: may this creature be announced as attacking this
-- target? A membership test, the whole judgement having been made once per
-- declaration pass by barredAnnouncements.
attackTargetAllowed :: Set.Set (ObjectId.ObjectId, AttackTarget.AttackTarget) -> ObjectId.ObjectId -> AttackTarget.AttackTarget -> Bool
attackTargetAllowed barred oid target = not (Set.member (oid, target) barred)

-- CR 306.6 / CR 508.1b: the planeswalkers a defending player controls, in
-- ascending id order. PROJECTED rather than printed: CR 613.1d puts card types in
-- layer 4.
--
-- CR 310.9b's first sentence drops one that is also a battle an attacking player
-- (CR 506.2, 805.10a) protects: its protector can never attack it, as either
-- kind. The designation is asked first, so a board with no battle projects
-- nothing more. One gather serves every permanent asked.
attackablePlaneswalkers :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
attackablePlaneswalkers defender gs =
  let attacking = Turn.activePlayers gs
      projected = Projection.projectFrom (Projection.gather gs)
      protectedByAttacker oid =
        maybe False (\x -> Foldable.elem x attacking) (Battle.protectorOf oid gs)
          && Battle.isBattle (projected oid gs)
      isPlaneswalker oid = Set.member CardType.Planeswalker (PC.cardTypes (projected oid gs))
   in filter (\oid -> isPlaneswalker oid && not (protectedByAttacker oid)) (Projection.controls defender gs)

-- CR 310.5 / CR 508.1b: the battles a defending player PROTECTS, in ascending id
-- order.
--
-- Protects, not controls (CR 310.9b), which is what admits the active player's own
-- Siege -- CR 310.12a puts its protector among its controller's opponents -- and
-- why this walks the whole battlefield. CR 310.9b's first sentence needs no check:
-- the argument is the DEFENDING player. PROJECTED card types (CR 613.1d), the
-- protector surviving a permanent ceasing to be a battle (CR 310.9g), with the
-- designation asked FIRST so a board with no battle projects nothing.
attackableBattles :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
attackableBattles defender gs =
  let protects oid = Battle.protectorOf oid gs == Just defender
      isOne oid = Battle.isBattle (Projection.project oid gs)
   in filter (\oid -> protects oid && isOne oid) (Set.toAscList (GameState.battlefield gs))

-- CR 802.2a: which defending player an ANNOUNCEMENT names, or Nothing where it
-- names none of them. Read off the CANDIDATE LISTS CR 508.1b draws the
-- declaration from, which is what barredAnnouncements wants: a gate on the
-- declaration is about a seat a candidate could be announced at, and an
-- announcement outside those lists has nobody to be about. Once a creature IS
-- attacking, Defender.playerOf is the reader -- the lists forget a planeswalker
-- or battle CR 506.4 has removed from combat, and rule 802.2a does not.
targetDefender :: AttackTarget.AttackTarget -> GameState.GameState -> Maybe PlayerId.PlayerId
targetDefender target gs = case target of
  AttackTarget.OfPlayer pid -> if Foldable.elem pid (Defender.defendingPlayers gs) then Just pid else Nothing
  AttackTarget.OfPlaneswalker pw -> Foldable.find (\d -> Foldable.elem pw (attackablePlaneswalkers d gs)) (Defender.defendingPlayers gs)
  AttackTarget.OfBattle battle -> Foldable.find (\d -> Foldable.elem battle (attackableBattles d gs)) (Defender.defendingPlayers gs)

-- CR 802.4a: the attacking creatures one defending player may block -- the ones
-- attacking them, a planeswalker they control, or a battle they protect. Every
-- attacker wherever one player defends, which is what keeps CR 509.1 a special
-- case of CR 802.4a rather than a second rule.
--
-- CR 802.4b is the same list read the other way: the ceiling and the legality
-- check below are handed it, so a defending player's blocks are judged ignoring
-- creatures attacking anyone else.
--
-- Read through Defender.playerOf rather than off the candidate lists, and the
-- difference is CR 506.4c's creature: its planeswalker or battle removed from
-- combat, it "continues to be an attacking creature, although it is not
-- attacking any player, planeswalker, or battle. It may be blocked." Blocked by
-- WHOM is CR 802.2a: "defending player" is one specific player, and for a
-- creature removed from combat it is the controller of the planeswalker, or the
-- protector of the battle, it was attacking before the removal. Rule 506.4c's
-- creature is still attacking, so that sentence reaches it by extension rather
-- than by its letter -- but it is the only seat the rules tie the creature to,
-- and CR 802.4a bars every other defending player, so it stays on that one
-- player's list alone. Folded onto every list instead, CR 802.4b's separate
-- judgement of each player's blocks let two players block it at once.
-- Parun.PlaneswalkerCombatSpec's SplitDefendingPlayer group is the three-seat
-- board that tells the readings apart.
-- docs/decisions/who-may-block-a-creature-attacking-nothing.md.
--
-- A creature attacking a player who has left the game keeps naming that player,
-- who defends nothing any more, so it is on no list: CR 800.4e drops its damage,
-- not the attack, and rule 802.4a offers it to nobody else.
--
-- The seat is rule 802.2a's third sentence throughout, so a planeswalker stolen
-- mid-combat leaves its attacker on the list of the player who controlled it
-- before the theft (Parun.Types.Combat's attackedUnder).
attackersOn :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
attackersOn pid gs =
  let recorded = Combat.attackers (TurnRegisters.combat (GameState.turn gs))
      mine oid = Defender.playerOfAttacker Projection.viewWithLastKnownAnywhere oid gs == Just pid
   in filter mine (Map.keys recorded)

-- CR 506.4: is this planeswalker still one that is being attacked -- or has it
-- been removed from combat since the declaration?
--
-- Asked where the answer is USED (Damage.combatRecipient, at CR 510.1's
-- assignment) rather than sampled into the record, because CR 506.4c is emphatic
-- that Combat.attackers' KEYS must not change when the permanent being ATTACKED
-- leaves -- an attacking creature's own departure does take its key away, which
-- is rule 506.4's first clause (Game.ceaseCombat). Keeping the entry naming a departed
-- planeswalker is required rather than merely harmless: CR 702.19e is an exception
-- to CR 506.4c, so the entry is what lets Damage.combatRecipient tell "was
-- attacking a planeswalker that is gone" from "was never attacking anything"
-- (Thrasta, Tempest's Roar).
--
-- A LIVE derivation, and only half of rule 506.4's answer: the rule names events,
-- so a permanent removed from combat stays removed even once the board looks the
-- way it did before. Combat.attackingNothing is the half that remembers, sampled
-- from this very function by noteAttackingNothing below and asked ahead of it by
-- both callers (Damage.combatRecipient and
-- Projection.viewOfCharacteristics).
stillAttacked :: ObjectId.ObjectId -> GameState.GameState -> Bool
stillAttacked oid gs =
  -- No defending player is no attack (see Parun.Engine.Defender.defendingPlayers).
  Foldable.any (\defender -> Foldable.elem oid (attackablePlaneswalkers defender gs)) (Defender.defendingPlayers gs)

-- CR 506.4 for a battle: is this one still being attacked, or has it left the
-- battlefield since the declaration? stillAttacked's twin, built out of the same
-- candidate list CR 508.1b drew the declaration from -- so CR 613.1d's type change
-- and CR 506.4's "leaves the battlefield" both fall out of the list.
--
-- The list asks only whether SOME defending player protects the battle, so a
-- protector moved (CR 310.9f) to a player who also defends (CR 802.2) still
-- finds it. Rule 506.4's PROTECTOR clause is therefore noteAttackingNothing's,
-- against the protector recorded in Parun.Types.Combat's attackedUnder; the
-- "protector changes mid-combat" pair in data/scenarios/battle is the board.
--
-- Rule 506.4's CONTROLLER clause is NOT here either, because this list cannot
-- see it: a control change leaves the protector where it was, so every candidate
-- list still finds the battle. noteAttackingNothing asks it separately, against
-- Parun.Types.Combat's attackedControlledBy.
stillAttackedBattle :: ObjectId.ObjectId -> GameState.GameState -> Bool
stillAttackedBattle oid gs =
  Foldable.any (\defender -> Foldable.elem oid (attackableBattles defender gs)) (Defender.defendingPlayers gs)

-- CR 506.4 / 506.4e: is the permanent this announcement named still being
-- attacked? The announcement's kind is only where the attack started: a
-- permanent that is both a planeswalker and a battle stays attacked while it is
-- either, so each arm also asks the other kind's question.
--
-- The planeswalker arm's second disjunct is CR 506.4e's third sentence: still a
-- battle, it is still attacked, whoever protects it -- a defending player, a
-- player who defends nothing (CR 507.1), or nobody (CR 704.5x leaves one that
-- became a battle while attacked unprotected). Its second sentence, a
-- planeswalker announcement whose permanent stopped being a battle its
-- protector does not control, needs to know it WAS a battle, so it is
-- noteAttackingNothing's, against Parun.Types.Combat's attackedControlledBy.
--
-- CR 506.4e's second sentence is the battle arm's second disjunct: one that
-- stops being a battle stays attacked as a planeswalker only while its protector
-- controls it. That conjunct is a regression fence: CR 310.9a and CR 310.11 keep
-- a battle with no battle types protected by its controller.
--
-- data/scenarios/planeswalker-combat's "cr-506-4e-whole-card" scenarios prove
-- the disjuncts.
targetStillAttacked :: AttackTarget.AttackTarget -> GameState.GameState -> Bool
targetStillAttacked target gs =
  let stillBattle oid =
        Set.member oid (GameState.battlefield gs)
          && Battle.isBattle (Projection.project oid gs)
   in case target of
        AttackTarget.OfPlayer _ -> True
        AttackTarget.OfPlaneswalker pw -> stillAttacked pw gs || stillBattle pw
        AttackTarget.OfBattle battle ->
          stillAttackedBattle battle gs
            || (stillAttacked battle gs && Projection.controllerOf battle gs == Battle.protectorOf battle gs)

-- CR 506.4's comparand for a CR 508.1b announcement whose permanent is a
-- BATTLE: who controls that battle. Nothing for a player or a planeswalker that
-- is no battle -- Parun.Types.Combat's attackedControlledBy says why the
-- planeswalker needs none, and why one that is a battle too gets an entry.
--
-- One function so that the two writers of `attackers` cannot record the seat
-- differently, which is what Defender.playerOf is for attackedUnder beside it.
attackedBattleController :: AttackTarget.AttackTarget -> GameState.GameState -> Maybe PlayerId.PlayerId
attackedBattleController target gs = case target of
  AttackTarget.OfBattle battle -> Projection.controllerOf battle gs
  AttackTarget.OfPlaneswalker pw
    | Battle.isBattle (Projection.project pw gs) -> Projection.controllerOf pw gs
  _ -> Nothing

isCreatureObject :: ObjectId.ObjectId -> GameState.GameState -> Bool
isCreatureObject = isCreatureObjectGiven Map.empty

isCreatureObjectGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> Bool
isCreatureObjectGiven = Projection.isCreatureGiven

-- CR 508.1f / 702.20b: whether attacking leaves `oid` untapped -- vigilance, or
-- a RuleWaiver.AttackTap among `waived` (Johan). The one question both the
-- declaration and its CR 508.1h affordability ask.
attacksUntapped :: Map.Map (ObjectId.ObjectId, RuleWaiver.RuleWaiver) a -> ObjectId.ObjectId -> GameState.GameState -> Bool
attacksUntapped waived oid gs = Projection.hasKeyword Keyword.Vigilance oid gs || Map.member (oid, RuleWaiver.AttackTap) waived

-- CR 508.1a: an attacking creature must be untapped, controlled by the active
-- player, and not summoning sick (CR 302.6), plus the PER-CREATURE half of CR
-- 508.1c: a creature failing one of those is in no legal declaration at all.
-- Under the shared team turns option each active player is an attacking player
-- (CR 805.10a).
--
-- CR 508.1c's SET-SHAPED half (Bonded Construct's "can't attack alone") is
-- attackDeclarationAllowed's, since such a creature is still a candidate -- taking
-- it off the list would forbid the declaration CR 508.1c's own Example calls
-- legal.
--
-- NOT the PAIRWISE shape, a restriction naming what the attack is aimed at
-- (Blazing Archon): CR 508.1b's announcement has not been made when this list is
-- built, so that one is asked of the (creature, target) pair instead
-- (attackTargetAllowed). A creature every announcement of which is forbidden is
-- dropped in attemptAttackDeclaration rather than here, which is the same
-- posture and one step later.
--
-- canAttackGiven is the half a LOOP wants: the board, `restricted` and
-- `waived` are each one battlefield-wide walk, taken once per declaration pass. An
-- absent projection is a cache miss the projection recovers from, while an absent
-- restriction set is a wrong answer -- which is why canAttack computes one.
canAttack :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
canAttack pid oid gs = canAttackGiven (Snapshot.onDemand gs) (CombatRestriction.cantAttack [oid] gs) (RulePermission.waivers [oid] gs) pid oid gs

canAttackGiven :: Snapshot.Snapshot -> Set.Set ObjectId.ObjectId -> Map.Map (ObjectId.ObjectId, RuleWaiver.RuleWaiver) (Maybe (Set.Set (PlayerId.PlayerId, AttackTargetKind.AttackTargetKind))) -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
canAttackGiven (Snapshot.MkSnapshot {Snapshot.projected = pcs, Snapshot.grants = grants}) restricted waived pid oid gs = case Game.lookupObject oid gs of
  Nothing -> False
  Just obj ->
    Projection.controllerOfGiven grants oid gs == Just pid
      && Turn.isActive gs pid
      -- CR 506.3 wants a permanent, so the test is battlefield MEMBERSHIP and not
      -- Object.zone: a phased-out permanent is one the game treats as not
      -- existing (CR 702.26b) whose zone still reads Zone.Battlefield (CR 702.26d).
      && Set.member oid (GameState.battlefield gs)
      && Object.tapped obj == TapState.Untapped
      -- CR 302.6, relaxed by CR 702.10b: a creature with haste can attack even if
      -- it hasn't been controlled continuously since its controller's most recent
      -- turn began. `waived` lets one attack as though it had haste (Instill
      -- Energy); it stays out of the shared predicate, whose {T} readers it doesn't
      -- relax. A waiver bound to what the attack is aimed at keeps the creature
      -- a candidate here and is asked of each announcement in
      -- barredAnnouncements (Frenzied Saddlebrute).
      && (Summoning.settledOrHastyGiven pcs pid oid gs || Map.member (oid, RuleWaiver.AttackSickness) waived)
      && isCreatureObjectGiven pcs oid gs
      -- CR 508.1a's "they can't also be battles". A separate conjunct from the
      -- creature test above and not a consequence of it: CR 205.1b's "in addition
      -- to its other types" leaves a permanent both, and
      -- data/scenarios/combat/cr-508-1a-a-creature-that-is-also-a-battle-is-not-offered-as-an-attacker.json
      -- is the board.
      && not (Projection.isBattleGiven pcs oid gs)
      -- CR 508.1c through CR 702.3b: a creature with defender can't attack. It may
      -- still block -- 702.3b says nothing about blocking. `waived` holds the
      -- creatures an effect lets attack as though they didn't have it (Prison
      -- Barricade kicked).
      && (not (Projection.hasKeywordGiven pcs Keyword.Defender oid gs) || Map.member (oid, RuleWaiver.Defender) waived)
      -- CR 508.1c: every per-creature attacking restriction in force -- printed
      -- (Pacifism), CR 701.35a's detain, stored by the resolution that said it
      -- (Netter en-Dal), or on the controller (Angelic Arbiter).
      && not (Set.member oid restricted)

-- CR 805.10b / 805.10d: the players who declare as one alongside `pid` --
-- `pid`, then each still-playing teammate under the shared team turns option, in
-- seat order. Just `pid` otherwise, which is CR 508.1's and CR 509.1's one
-- declaring player.
sideOf :: PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
sideOf pid gs = pid : filter (\p -> p /= pid && Turn.sharesTurn gs pid p) (Game.stillPlaying gs)

legalAttackers :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
legalAttackers pid gs =
  let board = Snapshot.whole gs
      controlled = Projection.controlsGiven (Snapshot.grants board) pid gs
      restricted = CombatRestriction.cantAttack controlled gs
      waived = RulePermission.waivers controlled gs
   in filter (\oid -> canAttackGiven board restricted waived pid oid gs) controlled

-- CR 506.5: a creature attacks alone if it is the only creature DECLARED as an
-- attacker during the declare attackers step. `alone` maps each announcement a
-- CR 508.1c restriction forbids without company to the company each such
-- restriction wants (Parun.Engine.CombatRestriction.cantAttackAlone), so a
-- declaration is disallowed exactly when it makes such an announcement and fails
-- one of those demands. Bonded Construct's is one of every other candidate, which
-- is CR 506.5's "alone"; Okk's one of the candidates with greater power; Orcish
-- Conscripts' two; Errantry's none.
--
-- Read off the DECLARATION and not off Combat.attackers, CR 506.5's own word being
-- "declared": a creature put onto the battlefield attacking never was declared, so
-- it is not company (CR 508.4c). Two restricted creatures attacking TOGETHER is
-- legal when each is in the other's set, which is CR 508.1c's own Example; two
-- Okks are not, neither having greater power than the other.
--
-- Asked of the ANNOUNCEMENT, for CR 508.5a's reason: a gate naming the defending
-- player is read at the seat the restricted creature is announced against
-- (`aloneAnnouncements`).
aloneAllows :: Map.Map (ObjectId.ObjectId, AttackTarget.AttackTarget) [CombatRestriction.Company] -> Map.Map ObjectId.ObjectId AttackTarget.AttackTarget -> Bool
aloneAllows alone declaration =
  Foldable.all
    (\announcement -> Foldable.all (CombatRestriction.companyHolds (\x -> Map.member x declaration)) (Map.findWithDefault [] announcement alone))
    (Map.toList declaration)

-- CR 508.1c / CR 506.5 through CR 508.5a: every announcement whose creature
-- can't attack without company at that announcement's defending player, with the
-- company it wants -- the map `aloneAllows` reads. barredAnnouncements' shape:
-- the seat-keyed answer CombatRestriction gives is mapped onto CR 508.1b's
-- announcement list through targetDefender, so a planeswalker's controller
-- answers for an attack on it.
aloneAnnouncements :: [ObjectId.ObjectId] -> GameState.GameState -> Map.Map (ObjectId.ObjectId, AttackTarget.AttackTarget) [CombatRestriction.Company]
aloneAnnouncements candidates gs =
  let alone = CombatRestriction.cantAttackAlone candidates (Defender.defendingPlayers gs) gs
   in if Map.null alone
        then Map.empty
        else
          Map.fromList
            ( do
                oid <- candidates
                target <- declarableTargets gs
                company <- Maybe.maybeToList (targetDefender target gs >>= \d -> Map.lookup (oid, d) alone)
                pure ((oid, target), company)
            )

-- CR 508.1c: if any restriction is disobeyed the DECLARATION is illegal.
-- blockDeclarationAllowed's attacking twin, and the seam a set-shaped attacking
-- restriction is added at.
--
-- Only the SET-SHAPED restrictions are asked here; the per-creature ones keep a
-- creature off `candidates` entirely. Both conjuncts are gathered by the caller so
-- the declaration check and the ceiling cannot judge different boards.
--
-- A FENCE, because nothing else is one: attackCeilingGiven's flow is exact
-- only while this answer is a family of cardinality caps over announcements plus
-- the size-one exception, and the one conjunct naming WHICH creatures may attack
-- together (aloneAllows' hard demands) is answered there by pinning rather than
-- by the flow. Another such conjunct would make that search answer CR 508.1d
-- with a number no player can attain, and -Werror would say nothing. Re-derive
-- the argument there before adding one.
--
-- The declaration and not its key set, which is CR 802.3a's doing: a bound
-- naming a player is judged against the creatures attacking THAT player, so the
-- announcements are part of the question. The caps stay caps -- neither conjunct
-- asks which creatures are under them -- and the flow carries each seat's as the
-- capacity of that seat's announcement, so the search chooses the announcements
-- rather than reading them as fixed.
--
-- CR 508.1c's aimed-at restriction is NOT such a conjunct, which is why it is not
-- here: it forbids (creature, target) pairs independently of every other creature,
-- so the search stays exact by narrowing each creature's announcements instead
-- (attackCeilingGiven's `announceable`).
attackDeclarationAllowed :: CombatRestriction.AttackLimits -> Map.Map (ObjectId.ObjectId, AttackTarget.AttackTarget) [CombatRestriction.Company] -> Map.Map ObjectId.ObjectId AttackTarget.AttackTarget -> GameState.GameState -> Bool
attackDeclarationAllowed limits alone declaration gs =
  aloneAllows alone declaration
    && Foldable.all (\(seats, n) -> withinLimit (Just n) (declaredAt seats declaration gs)) (Map.toList (CombatRestriction.whole limits))
    && Foldable.all (\(key, n) -> withinLimit (Just n) (declaredAgainst key declaration)) (Map.toList (CombatRestriction.perTarget limits))

-- CR 802.3a's first sentence through CR 508.5a: how many of a declaration's
-- creatures are announced at one of `seats` -- the count an unscoped bound is
-- judged against, every seat when ungated. Unlike `declaredAgainst`, an attack on
-- a seat's planeswalker or battle counts there: the bound is on the whole
-- declaration, and only its gate is read per creature, at CR 508.5's defending
-- player.
declaredAt :: Set.Set PlayerId.PlayerId -> Map.Map ObjectId.ObjectId AttackTarget.AttackTarget -> GameState.GameState -> Int
declaredAt seats declaration gs = Foldable.length (filter (\target -> countsAt seats target gs) (Map.elems declaration))

-- Whether an announcement at `target` counts against a bound over `seats`.
countsAt :: Set.Set PlayerId.PlayerId -> AttackTarget.AttackTarget -> GameState.GameState -> Bool
countsAt seats target gs = Maybe.maybe False (\x -> Set.member x seats) (targetDefender target gs)

-- CR 802.3a: how many of a declaration's creatures are attacking `key` -- the
-- count a scoped bound is judged against. Crawlspace; Tomik, Orzhov Lawmage.
--
-- The announcements aimed at a seat's PLANESWALKERS, and at the battles it
-- protects, are not among that seat's: rule 802.3a says "creatures attacking that
-- player", and Crawlspace's own ruling spells that out -- "your opponents can
-- still attack planeswalkers you control with any number of creatures each
-- combat". So this is CombatRestriction.attacked and not a targetDefender
-- reading, which is the opposite of what barredAnnouncements' gated half does.
declaredAgainst :: CombatRestriction.Attacked -> Map.Map ObjectId.ObjectId AttackTarget.AttackTarget -> Int
declaredAgainst key = Foldable.length . filter ((== key) . CombatRestriction.attacked) . Map.elems

-- CR 508.1c / CR 509.1b read through Silent Arbiter: is a declaration of this
-- SIZE one the bound in force allows? "No more than one" is `<=`, so the empty
-- declaration is within every bound and declining to attack stays legal.
withinLimit :: Maybe Natural.Type.Natural -> Int -> Bool
withinLimit limit size = case limit of
  Nothing -> True
  Just n -> toInteger size <= toInteger n

-- CR 508.1d's two halves, computed together because neither is usable alone: the
-- requirement instances in force, and a declaration obeying the maximum number of
-- them that could be obeyed without disobeying any restriction. blockCeiling
-- answers CR 509.1c's twin question, but not the same way: the argument below
-- turns on the attacking restrictions all being set-shaped, and CR 509.1b's are
-- not, so that side is a bounded search rather than a flow.
--
-- A DECLARATION here is CR 508.1a's set and CR 508.1b's announcement together --
-- Map ObjectId AttackTarget, the shape Combat.attackers itself takes -- because
-- CR 508.1d's requirements name both axes: Alluring Siren's "attacks you if able"
-- is obeyed by attacking that player and not by attacking their planeswalker.
-- Nothing else in the maximization changed with that widening; a requirement that
-- names no object mints a pair per target and is obeyed by any announcement.
--
-- ONE SEARCH, and it is a FLOW. Every declaration CR 508.1a and CR 508.1b let
-- the active player write down used to be enumerated here -- O((1 + targets) ^
-- candidates), which no board past a couple of dozen creatures finished; see
-- #714. It is a maximum-weight assignment instead (heaviestBySize, successive
-- shortest paths), polynomial in candidates and targets, and it answers exactly
-- the same question, because TWO properties hold of parun's attacking rules
-- together:
--
--   1. attackDeclarationAllowed reads the declaration as a family of cardinality
--      caps plus one exception at size one (aloneAllows): CR 802.3a's
--      whole-declaration bounds over its per-seat ones, a whole bound counting
--      the announcements at the seats its gate fails (every seat when ungated,
--      CR 508.5a) and each scoped one's the announcements naming what it counts
--      the attackers of (CombatRestriction.attacked). Those
--      caps become a flow network's capacities once a count per class of
--      announcements is fixed, and heaviestBySize ranges over the counts the
--      whole bounds allow. It never asks
--      WHICH creatures beyond the size-one exception -- only how many, and at
--      which seat. What a restriction like Okk's or Errantry's demands is the one
--      exception, and is pinned rather than flowed (`accompany` below).
--   2. attackRequirementsMet's PAIR half is a sum of non-negative weights over
--      independent (creature, target) pairs: Requirement.pairs is keyed by the
--      pair, so no pair requirement spans two creatures. Its GROUP half is not,
--      and is answered by pinning a witness announcement per group and running
--      the search once per system of witnesses (`pinnings` below) -- exact, at a
--      factor per DISTINCT group in force.
--
-- What restricts which target ONE creature may be announced against -- an attack
-- cost (CR 508.1d) or CR 508.1c's aimed-at restriction -- is a fact about that
-- creature and that target alone, so it removes an arc (`announceable`) rather
-- than adding a constraint. A seat-scoped bound (CR 802.3a, Crawlspace) couples
-- two creatures' announcements, which is why each creature's announcement is
-- chosen by the search and not ahead of it: with three creatures required to
-- attack, bob's Crawlspace and carol also defending, two attack bob and the third
-- is re-aimed at carol.
--
-- Either failing silently invalidates this: a restriction naming WHICH
-- creatures may attack together, a pair requirement keyed by something other
-- than a pair, an arity that is neither one-per-subject nor one-over-all, a
-- bound scoped to anything but one announcement or a set of announcements, or
-- an attack cost read off the
-- whole declaration. attackDeclarationAllowed and AttackRequirement.instances
-- both carry a comment saying so, because -Werror cannot.
--
-- The search ranges over the announcements that can be made FREELY, which is CR
-- 508.1d's cost clause: a player is never required to pay to attack. A
-- declaration that does pay is judged against a wider search (`paid`, at
-- attackCeilingGiven). The clause is
-- applied per (creature, target) PAIR rather than per creature, which is what CR
-- 508.1b's announcement makes of it -- a Ghostly Prison taxes attacking its
-- controller and not attacking a planeswalker they control, so a requirement to
-- attack the PLAYER is excused while a requirement to attack the planeswalker
-- stands.
attackCeiling :: [ObjectId.ObjectId] -> GameState.GameState -> (Requirement.Instances (ObjectId.ObjectId, AttackTarget.AttackTarget), Map.Map ObjectId.ObjectId AttackTarget.AttackTarget)
attackCeiling candidates gs =
  attackCeilingGiven (CombatRestriction.attackLimit gs) (aloneAnnouncements candidates gs) (barredAnnouncements candidates gs) candidates gs Map.empty

-- CR 508.1c through CR 802.3a: every ANNOUNCEMENT no legal declaration may
-- contain -- each (creature, attack target) pair some restriction in force
-- forbids. Hoisted beside the bound and the attacks-alone set, and built from the
-- same two lists the declaration is drawn from (declarableTargets and
-- Defender.defendingPlayers).
--
-- TWO restrictions land here and they key on an announcement DIFFERENTLY, which
-- is why one set is built from two (plus `outOfReach`, a target-bound
-- permission's complement, and `astray`, a restriction on the attacking player):
--
--   * The AIMED-AT one (Blazing Archon, "creatures can't attack you"; Vow of
--     Flight, "can't attack you or planeswalkers you control") names WHICH of CR
--     506.3's things on that player's side are barred, so the announcement's
--     defending player is not enough on its own -- Game.attackTargetKind is the other
--     half of the key. Blazing Archon writes OfPlayer alone, which is why a
--     planeswalker its controller controls stays attackable under it, and what
--     tells that restriction from a blanket "can't attack". A stored one
--     naming a permanents filter (Jace, Multiverse Architect's "Jaces you
--     control") is keyed by the permanent instead
--     (CombatRestriction.cantAttackPermanent).
--   * The GATED one (Armored Galleon, "can't attack unless defending player
--     controls an Island") names the DEFENDING PLAYER of the announcement and
--     nothing more, which CR 508.5 and CR 802.2a read off the planeswalker's
--     controller or the battle's protector as readily as off the seat attacked
--     directly. So it bars every kind at that seat at once.
--
-- Both halves go through targetDefender, which is CR 508.5's reading, and
-- Game.attackTargetKind is exhaustive over CR 506.3's three things, so a fourth of
-- them fails to compile.
--
-- targetDefender answering Nothing is an announcement naming no defending player
-- at all, which CR 508.1b's candidate list cannot produce: the gate has nobody to
-- be about, so nothing is forbidden.
barredAnnouncements :: [ObjectId.ObjectId] -> GameState.GameState -> Set.Set (ObjectId.ObjectId, AttackTarget.AttackTarget)
barredAnnouncements candidates gs =
  let defenders = Defender.defendingPlayers gs
      aimed = CombatRestriction.cantAttackPlayer candidates defenders gs
      gated = CombatRestriction.cantAttackDefender candidates defenders gs
      aimedAt oid target = Maybe.maybe False (\d -> Set.member (oid, d, Game.attackTargetKind target) aimed) (targetDefender target gs)
      gatedAt oid target = Maybe.maybe False (\d -> Set.member (oid, d) gated) (targetDefender target gs)
      -- CR 508.1b-c: an announcement naming a permanent that can't be attacked
      -- is barred for every creature (The Aetherspark).
      targets = declarableTargets gs
      permanentOf target = case target of
        AttackTarget.OfPlayer {} -> Nothing
        AttackTarget.OfPlaneswalker oid -> Just oid
        AttackTarget.OfBattle oid -> Just oid
      unattackable =
        CombatRestriction.cantBeAttacked
          ( do
              target <- targets
              Just oid <- [permanentOf target]
              Just d <- [targetDefender target gs]
              pure (oid, d)
          )
          gs
      unattackableAt target = Maybe.maybe False (\x -> Set.member x unattackable) (permanentOf target)
      -- CR 508.1c: an announcement naming a permanent a stored restriction
      -- bars by a filter (Jace, Multiverse Architect's "Jaces you control").
      aimedPermanents =
        CombatRestriction.cantAttackPermanent
          candidates
          ( do
              target <- targets
              Just oid <- [permanentOf target]
              Just d <- [targetDefender target gs]
              pure (oid, d, Game.attackTargetKind target)
          )
          gs
      aimedPermanentAt oid target = Maybe.maybe False (\p -> Set.member (oid, p) aimedPermanents) (permanentOf target)
      -- CR 302.6 / 702.3b through CR 508.1b: a creature canAttackGiven admitted
      -- on a waiver bound to what it attacks (Frenzied Saddlebrute's "your
      -- opponents and planeswalkers your opponents control") is barred from
      -- every other announcement, for each rule it needs lifted.
      waived = RulePermission.waivers candidates gs
      outOfReach oid target =
        Foldable.any
          ( \((holder, waiver), granted) -> case granted of
              Just reach | holder == oid -> needs oid waiver && Maybe.maybe True (\d -> not (Set.member (d, Game.attackTargetKind target) reach)) (targetDefender target gs)
              _ -> False
          )
          (Map.toList waived)
      needs oid waiver = case waiver of
        RuleWaiver.AttackSickness -> not (Maybe.maybe False (\pid -> Summoning.settledOrHasty pid oid gs) (Projection.controllerOf oid gs))
        RuleWaiver.Defender -> Projection.hasKeyword Keyword.Defender oid gs
        RuleWaiver.ActivationSickness -> False
        RuleWaiver.CleanupDamage -> False
        RuleWaiver.FlyingEvasion -> False
        RuleWaiver.ShadowEvasion {} -> False
        RuleWaiver.LandwalkEvasion {} -> False
        RuleWaiver.UntappedBlocker -> False
        RuleWaiver.BlockLimit {} -> False
        RuleWaiver.AttackTap -> False
        RuleWaiver.CounterLoss -> False
      -- CR 801.3 / 809.3c under CR 805.10a: a defending player only a
      -- teammate of the creature's controller may attack.
      beyondController oid target = not (withinControllerReach oid gs target)
      -- CR 508.1c: the creature's controller may attack only one player and that
      -- player's planeswalkers (Teyo, Geometric Tactician), so no battle
      -- (docs/decisions/whether-teyo-leaves-battles-open-to-attack.md). Here
      -- and not in attackableBy, so everyone else still defends (CR 802.2), and
      -- a creature entering attacking is unaffected (CR 508.4c).
      soleAttackable = Map.fromSet (\pid -> PlayerEffect.soleAttackable pid gs) (Set.fromList (Maybe.mapMaybe (\oid -> Projection.controllerOf oid gs) candidates))
      awayFrom target sole = case target of
        AttackTarget.OfBattle _ -> True
        _ -> sole /= targetDefender target gs
      astray oid target = Foldable.any (awayFrom target) (foldMap (\pid -> Map.findWithDefault [] pid soleAttackable) (Projection.controllerOf oid gs))
   in Set.fromList
        ( do
            oid <- candidates
            target <- targets
            Monad.guard (aimedAt oid target || aimedPermanentAt oid target || gatedAt oid target || unattackableAt target || outOfReach oid target || beyondController oid target || astray oid target)
            pure (oid, target)
        )

-- attackCeiling against the restrictions the caller already gathered: each caller
-- also asks attackDeclarationAllowed of the player's own declaration, and the two
-- must be judging the same board.
--
-- `paid` is the announcements a declaration being judged makes: for a creature
-- it has attacking at a cost, every announcement costing no more is searched too
-- (docs/decisions/a-paid-attack-tax-buys-every-attack-costing-no-more.md),
-- among the declarations whose whole cost can be paid (CR 118.3). One that
-- can't be paid itself is illegal whatever it obeys, so it is held to every
-- other. Map.empty, or announcements costing nothing, is the maximum with
-- nothing paid.
--
-- `paid` comes last so that a caller judging many declarations of one board
-- binds the rest once and shares the tolls, the instances and that maximum.
attackCeilingGiven :: CombatRestriction.AttackLimits -> Map.Map (ObjectId.ObjectId, AttackTarget.AttackTarget) [CombatRestriction.Company] -> Set.Set (ObjectId.ObjectId, AttackTarget.AttackTarget) -> [ObjectId.ObjectId] -> GameState.GameState -> Map.Map ObjectId.ObjectId AttackTarget.AttackTarget -> (Requirement.Instances (ObjectId.ObjectId, AttackTarget.AttackTarget), Map.Map ObjectId.ObjectId AttackTarget.AttackTarget)
attackCeilingGiven limits alone barred candidates gs =
  let targets = declarableTargets gs
      tollOf = attackTolls candidates gs
      required = AttackRequirement.instances candidates targets gs
      kin = attackKin alone barred candidates required tollOf gs
      affordable = attackPayable kin gs
      -- `search` is the most of some requirements over the declarations `freely`
      -- admits; `best` settles its witness, given how to score one and how to
      -- search again with announcements forbidden.
      under freely best =
        let -- A declaration a conditional requirement leaves quiet obeys as many of
            -- its requirements as the best declaration `freely` admits could
            -- (docs/decisions/a-quiet-wars-toll-obeys-what-an-attack-could.md), so a
            -- creature kept home by an unpaid cost or a restriction requires nothing. Settled
            -- once here, with the true `freely`, so couldAttack's narrowed searches
            -- score against the same credits; Requirement.boosted weighs past them.
            achievable these =
              let only = Requirement.MkInstances {Requirement.pairs = these, Requirement.groups = Map.empty, Requirement.counted = Map.empty, Requirement.conditional = Map.empty}
               in attackRequirementsMet only (search ceilingPlain only)
            search searching these = best (attackRequirementsMet these) (\forbidden -> snd (searching (\oid target -> freely oid target && Set.notMember (oid, target) forbidden) these limits alone barred candidates gs))
            credited = Requirement.settled achievable required
         in (credited, search ceilingUnder credited)
      unpaid = under (\oid target -> Foldable.null (tollOf oid target)) (\_ search -> search Set.empty)
      paying paid =
        let owed = Map.filter (not . Foldable.null) (Map.mapWithKey tollOf paid)
            -- Only a declaration obeying more than `paid` is looked for.
            best score search
              | affordable paid = mostAffordable affordable tollOf targets (closedAnnouncements barred) (kinBy (\oid -> tollTraits (Map.findWithDefault [] oid owed)) kin) score search paid
              | otherwise = search Set.empty
         in if Map.null owed
              then unpaid
              else under (\oid target -> let toll = tollOf oid target in Foldable.null toll || Maybe.maybe False (tollWithin toll) (Map.lookup oid owed)) best
   in if Requirement.vacuous required then const unpaid else paying

-- CR 118.3: `least`, or a payable declaration scoring more than it and as much as
-- any payable one, where `search` answers the most without some announcements,
-- payable or not. Payability only falls as announcements are added, so a payable
-- declaration omits something of the unpayable witness's smallest unpayable
-- part: the announcement, and the same creature's others costing as much, each
-- of which taps it too. Each branch omits one and holds those before it, so one
-- holding too much to pay for ends.
-- Of declarations alike by `kin` (attackKin) only the first is looked at
-- (forbiddenAlike), so what grows is how many kinds of creature must stay home
-- to pay, and not how many creatures. Exponential at worst in that.
mostAffordable :: (Map.Map ObjectId.ObjectId AttackTarget.AttackTarget -> Bool) -> (ObjectId.ObjectId -> AttackTarget.AttackTarget -> [(ObjectId.ObjectId, Cost.Type.Cost Keyword.Keyword)]) -> [AttackTarget.AttackTarget] -> ((ObjectId.ObjectId, AttackTarget.AttackTarget) -> Bool) -> [[ObjectId.ObjectId]] -> (Map.Map ObjectId.ObjectId AttackTarget.AttackTarget -> Natural.Type.Natural) -> (Set.Set (ObjectId.ObjectId, AttackTarget.AttackTarget) -> Map.Map ObjectId.ObjectId AttackTarget.AttackTarget) -> Map.Map ObjectId.ObjectId AttackTarget.AttackTarget -> Map.Map ObjectId.ObjectId AttackTarget.AttackTarget
mostAffordable affordable tollOf targets closed kin score search least =
  let unpayablePart declaration = Foldable.foldl' (\held oid -> let fewer = Map.delete oid held in if affordable fewer then held else fewer) declaration (Map.keys declaration)
      noCheaper (oid, target) = Set.fromList (fmap ((,) oid) (filter (tollCovers (tollOf oid target) . tollOf oid) targets))
      go best held given =
        let forbidden = forbiddenAlike kin targets closed given
            witness = search forbidden
            part = Map.toList (unpayablePart witness)
            branch acc (n, announcement) =
              let holding = Map.union held (Map.fromList (take n part))
               in if affordable holding then go acc holding (Set.union (noCheaper announcement) forbidden) else acc
         in if Foldable.any (\announcement -> Set.isSubsetOf (noCheaper announcement) forbidden) (Map.toList held) || score witness <= score best
              then best
              else if affordable witness then witness else Foldable.foldl' branch best (zip [0 ..] part)
   in go least Map.empty Set.empty

-- CR 508.1h: AttackCost.costsOn of every announcement these creatures could
-- make, measured once for a caller asking about many declarations of one board.
-- It is asked of the ANNOUNCEMENT, which is the question that rule's cards ask.
attackTolls :: [ObjectId.ObjectId] -> GameState.GameState -> ObjectId.ObjectId -> AttackTarget.AttackTarget -> [(ObjectId.ObjectId, Cost.Type.Cost Keyword.Keyword)]
attackTolls candidates gs =
  let tolls = Map.fromList (fmap (\(oid, target) -> ((oid, target), AttackCost.costsOn oid target gs)) ((,) <$> candidates <*> declarableTargets gs))
   in \oid target -> Map.findWithDefault [] (oid, target) tolls

-- The candidates in groups a search for a declaration need not tell apart, each
-- in `candidates`' order: any two of one can trade places in a declaration, and
-- it breaks no more restrictions (CR 508.1c), obeys as many requirements (CR
-- 508.1d), and can be paid for exactly when it could before (CR 118.3).
-- So they agree on every restriction, requirement and toll that names either
-- (`traits`), and on what a payment loses with either tapped
-- (TapRole.tapRoles).
attackKin :: Map.Map (ObjectId.ObjectId, AttackTarget.AttackTarget) [CombatRestriction.Company] -> Set.Set (ObjectId.ObjectId, AttackTarget.AttackTarget) -> [ObjectId.ObjectId] -> Requirement.Instances (ObjectId.ObjectId, AttackTarget.AttackTarget) -> (ObjectId.ObjectId -> AttackTarget.AttackTarget -> [(ObjectId.ObjectId, Cost.Type.Cost Keyword.Keyword)]) -> GameState.GameState -> [[ObjectId.ObjectId]]
attackKin alone barred candidates required tollOf gs =
  let targets = declarableTargets gs
      -- Only a toll asking for something besides mana takes a permanent.
      taking = do
        oid <- candidates
        target <- targets
        (source, cost) <- tollOf oid target
        Monad.guard (not (Foldable.null (Cost.Type.components cost)))
        pid <- Maybe.maybeToList (Projection.controllerOf oid gs)
        pure (pid, source, cost)
      roleOf = TapRole.tapRoles candidates (ListUtils.nubOrd taking) gs (attackersTapped (Set.fromList candidates) gs)
      companies = Foldable.concat (Map.elems alone)
      demanding = Set.map fst (Map.keysSet alone)
      aimed oid target =
        let announcement = (oid, target)
         in ( attackTargetAllowed barred oid target,
              tollTraits (tollOf oid target),
              Map.findWithDefault 0 announcement (Requirement.pairs required),
              fmap (Set.member announcement) (Map.keys (Requirement.groups required)),
              fmap (\(triggers, (_, these)) -> (Set.member announcement triggers, Map.findWithDefault 0 announcement these)) (Map.toList (Requirement.conditional required))
            )
      traits oid =
        ( Projection.controllerOf oid gs,
          Monad.guard (Set.member oid demanding) *> Just oid,
          fmap (Set.member oid . CombatRestriction.creatures) companies,
          fmap (aimed oid) targets,
          roleOf oid
        )
   in kinBy traits [candidates]

-- attackAffordable, measured once for each way `kin`'s groups could be shared out
-- among the announcements, on the first declaration sharing them out so.
attackPayable :: [[ObjectId.ObjectId]] -> GameState.GameState -> Map.Map ObjectId.ObjectId AttackTarget.AttackTarget -> Bool
attackPayable kin gs =
  let targets = declarableTargets gs
      width = Foldable.length targets
      shares members counts = case counts of
        [] -> []
        (target, n) : rest -> let (these, others) = List.splitAt n members in fmap (flip (,) target) these <> shares others rest
      first groups counts = case groups of
        [] -> []
        members : rest -> let (own, others) = List.splitAt width counts in shares members (zip targets own) <> first rest others
      measured = remembered (Foldable.concatMap (\members -> fmap (const (Foldable.length members)) targets) kin) (\counts -> attackAffordable (Map.fromList (first kin counts)) gs)
      countsOf declaration = do
        members <- kin
        let made = Maybe.mapMaybe (\oid -> Map.lookup oid declaration) members
        fmap (\target -> Foldable.length (filter (== target) made)) targets
   in measured . countsOf

-- `answer`, each question asked at most once: a question is one count for each
-- of `most`, from none up to that many.
remembered :: [Int] -> ([Int] -> answer) -> [Int] -> answer
remembered most answer = case most of
  [] -> let only = answer [] in const only
  n : rest ->
    let branches = fmap (\k -> remembered rest (answer . (:) k)) [0 .. n]
     in \counts -> case counts of
          k : others | branch : _ <- List.drop k branches -> branch others
          _ -> answer counts

-- Each group divided by what `trait` answers of its members, in order.
kinBy :: (Eq trait) => (ObjectId.ObjectId -> trait) -> [[ObjectId.ObjectId]] -> [[ObjectId.ObjectId]]
kinBy trait =
  let place groups (key, oid) = case List.break ((==) key . fst) groups of
        (before, (_, members) : after) -> before <> ((key, members <> [oid]) : after)
        (_, []) -> groups <> [(key, [oid])]
   in Foldable.concatMap (fmap snd . Foldable.foldl' place [] . fmap (\oid -> (trait oid, oid)))

-- What of a toll a payment and tollWithin can tell from another: its size where
-- it asks for mana alone, and otherwise all of it.
tollTraits :: [(ObjectId.ObjectId, Cost.Type.Cost Keyword.Keyword)] -> (Bool, Maybe (Natural.Type.Natural, Map.Map (Either ManaSymbol.ManaSymbol (ObjectId.ObjectId, CostComponent.CostComponent Keyword.Keyword)) Natural.Type.Natural), [(ObjectId.ObjectId, Cost.Type.Cost Keyword.Keyword)])
tollTraits toll = (Foldable.null toll, tollSize toll, if tollOnlyMana toll then [] else toll)

-- Is this announcement one no declaration makes whatever it costs?
closedAnnouncements :: Set.Set (ObjectId.ObjectId, AttackTarget.AttackTarget) -> (ObjectId.ObjectId, AttackTarget.AttackTarget) -> Bool
closedAnnouncements barred (oid, target) = not (attackTargetAllowed barred oid target)

-- `forbidden`, and what a search may forbid beside it once it looks at only one
-- of the declarations `kin`'s members trade places in: the one whose
-- announcements, a creature left home counting as the last, never fall along a
-- group. So where one member can make none of the first few announcements, no
-- later one makes them either.
forbiddenAlike :: [[ObjectId.ObjectId]] -> [AttackTarget.AttackTarget] -> ((ObjectId.ObjectId, AttackTarget.AttackTarget) -> Bool) -> Set.Set (ObjectId.ObjectId, AttackTarget.AttackTarget) -> Set.Set (ObjectId.ObjectId, AttackTarget.AttackTarget)
forbiddenAlike kin targets closed forbidden =
  let past floor_ members = case members of
        [] -> []
        oid : rest ->
          let gone = List.takeWhile (\target -> Foldable.elem target floor_ || Set.member (oid, target) forbidden || closed (oid, target)) targets
           in fmap ((,) oid) gone <> past gone rest
   in Set.union forbidden (Set.fromList (Foldable.concatMap (past []) kin))

-- CR 508.1f-j / 118.3: whether a declaration's whole cost can be paid, each
-- attacking player paying for the creatures they control.
attackAffordable :: Map.Map ObjectId.ObjectId AttackTarget.AttackTarget -> GameState.GameState -> Bool
attackAffordable declaration gs =
  let after = attackersTapped (Map.keysSet declaration) gs
      payers = Set.fromList (Maybe.mapMaybe (\oid -> Projection.controllerOf oid gs) (Map.keys declaration))
      owes p = AttackCost.totalCost (Map.filterWithKey (\oid _ -> Projection.controllerOf oid gs == Just p) declaration) after
   in Foldable.all (\p -> tollPayable p (owes p) after) payers

-- CR 508.1f: the board a declaration of these creatures is paid for on, each
-- tapped, and declared for a toll that asks (Hollow Warrior).
attackersTapped :: Set.Set ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
attackersTapped declared gs =
  let waived = RulePermission.waivers (Set.toList declared) gs
      tapped = Set.filter (\oid -> not (attacksUntapped waived oid gs)) declared
   in gs
        { GameState.objects = Foldable.foldl' (flip (Map.adjust (\o -> o {Object.tapped = TapState.Tapped}))) (GameState.objects gs) tapped,
          GameState.turn =
            (GameState.turn gs)
              { TurnRegisters.combat = (TurnRegisters.combat (GameState.turn gs)) {Combat.declaredAttackers = Set.union declared (Combat.declaredAttackers (TurnRegisters.combat (GameState.turn gs)))}
              }
        }

-- Does a toll ask for mana and nothing besides, so nothing of which other
-- creatures are declared?
tollOnlyMana :: [(ObjectId.ObjectId, Cost.Type.Cost Keyword.Keyword)] -> Bool
tollOnlyMana = Foldable.all (Foldable.null . Cost.Type.components . snd)

-- CR 508.1d: whether paying `dearer` covers `cheaper`, a free attack covered by
-- any.
tollCovers :: [(ObjectId.ObjectId, Cost.Type.Cost Keyword.Keyword)] -> [(ObjectId.ObjectId, Cost.Type.Cost Keyword.Keyword)] -> Bool
tollCovers cheaper dearer = Foldable.null cheaper || cheaper == dearer || tollWithin cheaper dearer

-- CR 508.1d / 509.1c: whether paying `dearer` would have paid `cheaper` too, both
-- totalled (CR 508.1h, 509.1d): no more generic mana, no more of any other
-- symbol, and no component besides. Nothing owed pays for nothing, so a creature
-- attacking for free is not required to pay even {0}.
tollWithin :: [(ObjectId.ObjectId, Cost.Type.Cost Keyword.Keyword)] -> [(ObjectId.ObjectId, Cost.Type.Cost Keyword.Keyword)] -> Bool
tollWithin cheaper dearer = case (tollSize cheaper, tollSize dearer) of
  (Just (n, these), Just (m, those)) -> not (Foldable.null dearer) && n <= m && Map.isSubmapOfBy (<=) these those
  _ -> False

-- A toll's generic mana and how many of each other part it has, a component
-- keyed with the permanent stating it, which its "this" can name. Nothing where
-- some part is unpayable (CR 118.6).
tollSize :: [(ObjectId.ObjectId, Cost.Type.Cost Keyword.Keyword)] -> Maybe (Natural.Type.Natural, Map.Map (Either ManaSymbol.ManaSymbol (ObjectId.ObjectId, CostComponent.CostComponent Keyword.Keyword)) Natural.Type.Natural)
tollSize charges = do
  costs <- traverse (Cost.Type.mana . snd) charges
  let symbols = Foldable.concatMap ManaCost.unwrap costs
      generic symbol = case symbol of
        ManaSymbol.Generic n -> Just n
        _ -> Nothing
      others = fmap Left (filter (Maybe.isNothing . generic) symbols) <> Foldable.concatMap (\(tag, cost) -> fmap (Right . (,) tag) (Cost.Type.components cost)) charges
  pure (Foldable.sum (Maybe.mapMaybe generic symbols), Map.fromListWith (+) (fmap (\part -> (part, 1)) others))

-- attackCeilingGiven's search over the announcements `freely` admits and the
-- requirement instances given, so couldAttack can ask it with costs left to
-- its own check and a requirement of its own added.
--
-- CR 508.1d's requirements conditioned on the declaration (War's Toll,
-- Requirement.conditional) are not monotone, so the search runs once per
-- subset of their trigger sets left QUIET: those trigger atoms barred and their
-- entries credited as settled, every other entry's pairs searched as pairs.
-- Exact: the optimal declaration is one of the branch leaving quiet exactly the
-- trigger sets it avoids, scoring its own count there; no branch scores a
-- declaration above its own count, an entry's credit being the most of its
-- pairs any free declaration obeys; and each branch's witness is legal and
-- re-scored by Requirement.met.
-- The cost is a factor of two per DISTINCT trigger set. All quiet is tried
-- first, so a tie keeps the declaration attacking least.
ceilingUnder :: (ObjectId.ObjectId -> AttackTarget.AttackTarget -> Bool) -> Requirement.Instances (ObjectId.ObjectId, AttackTarget.AttackTarget) -> CombatRestriction.AttackLimits -> Map.Map (ObjectId.ObjectId, AttackTarget.AttackTarget) [CombatRestriction.Company] -> Set.Set (ObjectId.ObjectId, AttackTarget.AttackTarget) -> [ObjectId.ObjectId] -> GameState.GameState -> (Requirement.Instances (ObjectId.ObjectId, AttackTarget.AttackTarget), Map.Map ObjectId.ObjectId AttackTarget.AttackTarget)
ceilingUnder freely required limits alone barred candidates gs =
  case Map.keys (Requirement.conditional required) of
    [] -> ceilingPlain freely required limits alone barred candidates gs
    triggers ->
      let branch quiet = snd (ceilingPlain freely (Requirement.resolved (Set.fromList quiet) required) limits alone (Set.unions (barred : quiet)) candidates gs)
          scored = fmap (\quiet -> let witness = branch quiet in (Requirement.met required (Set.fromList (Map.toList witness)), witness)) (reverse (List.subsequences triggers))
          better best next = if fst next > fst best then next else best
       in case scored of
            [] -> ceilingPlain freely required limits alone barred candidates gs
            first : rest -> (required, snd (Foldable.foldl' better first rest))

-- ceilingUnder with no requirement conditioned on the declaration.
ceilingPlain :: (ObjectId.ObjectId -> AttackTarget.AttackTarget -> Bool) -> Requirement.Instances (ObjectId.ObjectId, AttackTarget.AttackTarget) -> CombatRestriction.AttackLimits -> Map.Map (ObjectId.ObjectId, AttackTarget.AttackTarget) [CombatRestriction.Company] -> Set.Set (ObjectId.ObjectId, AttackTarget.AttackTarget) -> [ObjectId.ObjectId] -> GameState.GameState -> (Requirement.Instances (ObjectId.ObjectId, AttackTarget.AttackTarget), Map.Map ObjectId.ObjectId AttackTarget.AttackTarget)
ceilingPlain freely required limits alone barred candidates gs =
  let targets = declarableTargets gs
      -- CR 802.3a's unscoped bounds as the announcements each counts, read once
      -- here rather than per `ceilingOver` call.
      wholeBounds = fmap (\(seats, n) -> (Set.fromList (filter (\target -> countsAt seats target gs) targets), n)) (Map.toList (CombatRestriction.whole limits))
      weights = Requirement.pairs required
      -- CR 508.1c beside CR 508.1d's cost clause: an announcement a restriction
      -- forbids is in no legal declaration, so it is off this list for the same
      -- reason a taxed one is -- and a creature left with no announcement at all
      -- drops out of `eligible` below, which is how "can't attack you" reaches a
      -- board where that player is the only thing to attack.
      announceable oid = filter (\target -> freely oid target && attackTargetAllowed barred oid target) targets
      -- ONE creature's freely announceable targets and how many instances each
      -- obeys, in CR 508.1b's list order. Empty when the creature has no free
      -- announcement at all, which is a creature the cost clause keeps out of
      -- every declaration.
      --
      -- The MAXIMIZATION over these is proved, not just the result: CR 802.2's
      -- several defending players make declarableTargets a concatenation in APNAP
      -- order, so a requirement naming the SECOND defending player weights a
      -- target the first announceable one is not.
      -- data/scenarios/combat-cost/cr-508-1d-galactus-attacks-the-opponent-with-the-most-life.json is that board -- Galactus under "attacks an
      -- opponent with the most life among your opponents", with the leader seated
      -- after the other opponent.
      optionsFor oid = fmap (\target -> (target, Map.findWithDefault 0 (oid, target) weights)) (announceable oid)
      -- CR 508.1a's candidates that a declaration may actually contain, in that
      -- rule's order, each carrying its weighted announcements.
      eligible = filter (not . Foldable.null . snd) (fmap (\oid -> (oid, optionsFor oid)) candidates)
      weightOf entry = snd (snd entry)
      -- CR 508.1c / CR 506.5: the company each announcement demands
      -- (`aloneAllows`), and which of them are HARD. An announcement each of
      -- whose demands is one of every OTHER creature the search can declare is
      -- broken by the declaration's size alone -- CR 506.5's plain "alone",
      -- `ceilingOver`'s size-one exception. Any other asks WHICH creatures attack
      -- beside it (Okk, Orcish Conscripts, Errantry), which no flow capacity says,
      -- so the scan never makes it: it is reached only by pinning it together
      -- with its company (`accompany`), with what it refuses off the scan
      -- (`refusedBy`).
      eligibleIds = Set.fromList (fmap fst eligible)
      needs announcement = Map.findWithDefault [] announcement alone
      hard announcement = not (Foldable.all (CombatRestriction.companyBySize (Set.delete (fst announcement) eligibleIds)) (needs announcement))
      -- `eligible` with every hard announcement struck off, which is what the
      -- scan ranges over; a creature left with none drops out.
      softEligible = filter (not . Foldable.null . snd) (fmap (\(oid, options) -> (oid, filter (\(target, _) -> not (hard (oid, target))) options)) eligible)
      -- CR 508.1d's maximum over every legal declaration that contains all of
      -- `taken` at its announcements and any subset of `rest` at any of theirs,
      -- or Nothing when the restrictions admit none at all.
      --
      -- Sizes rather than subsets: by property 1 above the only thing legality
      -- asks of the creatures added is how MANY, and at which seat, so
      -- heaviestBySize's answer at every size is every legal score but size
      -- one's.
      ceilingOver taken rest =
        let held = Foldable.length taken
            got = Foldable.sum (fmap weightOf taken)
            -- The room `taken` leaves under each bound, negative when it is
            -- already over one; an unscoped bound's over the announcements it
            -- counts.
            groupRooms = fmap (\(members, n) -> (members, toInteger n - toInteger (Foldable.length (filter (\(_, (target, _)) -> Set.member target members) taken)))) wholeBounds
            spent =
              Map.fromListWith
                (+)
                ( do
                    (_, (target, _)) <- taken
                    pure (CombatRestriction.attacked target, 1 :: Integer)
                )
            targetRooms = Map.mapWithKey (\key n -> toInteger n - Map.findWithDefault 0 key spent) (CombatRestriction.perTarget limits)
            -- CR 802.3a: the room an announcement counts against, Nothing where
            -- no scoped bound counts it (`declaredAgainst` has the rule and
            -- Crawlspace's ruling).
            roomAt target = Map.lookup (CombatRestriction.attacked target) targetRooms
            overfull = Foldable.any ((< 0) . snd) groupRooms || Foldable.any (< 0) targetRooms
            gains = heaviestBySize groupRooms roomAt (fmap snd rest)
            sized = fmap (\(_, gain) -> got + gain) (filter (\(more, _) -> held + more /= 1) (zip [0 :: Int ..] gains))
            -- CR 506.5's exception, the one size `sized` skips: a declaration of
            -- exactly one creature is illegal when that creature can't attack
            -- alone, so size one is answered over the creatures the restriction
            -- leaves rather than over the heaviest. Either the prefix already IS
            -- that one creature, or the prefix is empty and the one is drawn from
            -- `rest` at an announcement both bounds have room for; any other
            -- prefix cannot reach size one at all. Both go through ONE `alone`
            -- test, so no arm of it can go untested.
            fits target = Foldable.all (\(members, room) -> room > 0 || not (Set.member target members)) groupRooms && Maybe.maybe True (> 0) (roomAt target)
            solo
              | held == 1 = fmap (\(oid, (target, weight)) -> ((oid, target), weight)) taken
              | held == 0 =
                  ( do
                      (oid, options) <- rest
                      (target, weight) <- options
                      Monad.guard (fits target)
                      pure ((oid, target), weight)
                  )
              | otherwise = []
            singled = case fmap snd (filter (\(announcement, _) -> Foldable.all (CombatRestriction.companyHolds (== fst announcement)) (needs announcement)) solo) of
              [] -> []
              ws -> [Foldable.maximum ws]
         in if overfull
              then Nothing
              else case sized <> singled of
                [] -> Nothing
                scores -> Just (Foldable.maximum scores)
      -- CR 508.1d's GROUP requirements, one witness announcement pinned per
      -- group -- the half the flow above cannot answer, since a group is
      -- worth its weight once however many creatures attack and so is not a sum
      -- over independent pairs.
      --
      -- Every system of witnesses is enumerated: for each group, either no
      -- witness (that group goes unobeyed) or one announcement from it, pinned
      -- into the declaration. The maximum over the systems IS CR 508.1d's
      -- maximum -- the optimal declaration's own witnesses are one of the
      -- systems, and every system's score is attained by a declaration -- so the
      -- flow stays exact on the pairs while the groups are settled
      -- exhaustively. The cost is a factor per DISTINCT group in force, which is
      -- why Requirement.gather keys the groups by their pair set rather than
      -- emitting one per permanent.
      pinnings =
        Set.toList
          ( Foldable.foldl'
              ( \acc (group, _) ->
                  acc
                    <> Set.fromList
                      ( do
                          pinned <- Set.toList acc
                          (oid, target) <- Set.toList group
                          Monad.guard (Foldable.elem target (announceable oid))
                          Monad.guard (Maybe.maybe True (== target) (Map.lookup oid pinned))
                          pure (Map.insert oid target pinned)
                      )
              )
              (Set.singleton Map.empty)
              (Map.toList (Requirement.groups required))
          )
      -- CR 508.1c's HARD announcements, pinned the same way: each creature
      -- that has one is either kept off all of them or pinned at one, and every
      -- pinned hard announcement is then given company, one pinned creature per
      -- set it still lacks, until none lacks any (`accompany`). Exact for the
      -- groups' reason: the optimal declaration pins its own hard announcements
      -- and draws every companion from itself, so one branch is a subset of it
      -- and the scan completes it; and every branch's declarations are legal,
      -- the scan never making a hard announcement. The cost is a factor per
      -- creature with a hard announcement and per announcement of each companion
      -- it demands, paid only when some restriction wants particular company.
      hardOptions oid = filter (\target -> hard (oid, target)) (announceable oid)
      choose acc oid =
        acc <> do
          pinned <- acc
          Monad.guard (Map.notMember oid pinned)
          target <- hardOptions oid
          pure (Map.insert oid target pinned)
      unmet pinned = do
        announcement <- Map.toList pinned
        Monad.guard (hard announcement)
        company <- needs announcement
        Monad.guard (CombatRestriction.companyLacking (\x -> Map.member x pinned) company)
        pure company
      accompany pinned = case unmet pinned of
        [] -> [pinned]
        company : _ ->
          Foldable.concat
            ( do
                other <- Set.toList (CombatRestriction.creatures company)
                Monad.guard (Map.notMember other pinned)
                target <- announceable other
                pure (accompany (Map.insert other target pinned))
            )
      systems = Set.toList (Set.fromList (Foldable.concatMap accompany (Foldable.foldl' choose pinnings (filter (not . Foldable.null . hardOptions) (Set.toList eligibleIds)))))
      -- What a system of witnesses obeys, and the two halves of `ceilingOver`'s
      -- arguments it fixes: the pinned creatures are held at THEIR announcement
      -- rather than at their best one, and are off the list the scan ranges over.
      obeyedBy pinned = Requirement.groupsMet required (Set.fromList (Map.toList pinned))
      pinnedEntries pinned = fmap (\(oid, target) -> (oid, (target, Map.findWithDefault 0 (oid, target) weights))) (Map.toList pinned)
      refusedBy pinned = Set.unions (fmap CombatRestriction.companyRefused (Foldable.concatMap needs (Map.toList pinned)))
      scanRest pinned = filter (\entry -> Map.notMember (fst entry) pinned && Set.notMember (fst entry) (refusedBy pinned)) softEligible
      scoreOf pinned
        | Foldable.any (\x -> Map.member x pinned) (Set.toList (refusedBy pinned)) = Nothing
        | otherwise = fmap (obeyedBy pinned +) (ceilingOver (pinnedEntries pinned) (scanRest pinned))
      -- The empty system always scores: it pins nothing, and `sized` admits the
      -- empty declaration, which disobeys no restriction (CR 508.1c only ever
      -- forbids attacking). So the maximum is at worst zero and the answer is
      -- total without a partial function.
      maximumMet = Foldable.maximum (0 : Maybe.mapMaybe scoreOf systems)
      -- CR 508.1d fixes the NUMBER and not the declaration, so the witness is
      -- parun's own choice, and the choice is the least one in CR 508.1a's
      -- candidate order counting "does not attack" as least and then CR 508.1b's
      -- announcements in list order: walk the candidates once, leaving each one
      -- out whenever the rest can still reach the maximum, and otherwise
      -- announcing it at the earliest target from which they can. That is the
      -- declaration the enumeration this replaced returned, since its fold kept
      -- the first entry attaining the maximum and it emitted declarations in
      -- exactly that order. `target` is what the PAIRS still owe once the pinned
      -- witnesses have taken their groups' weight, so with no group in force it
      -- is the maximum itself.
      --
      -- The announcement order is a fence rather than a proof: two targets
      -- reaching the maximum make both declarations legal, and the choice
      -- between them is only ever read out of forcedAttackDeclaration, which
      -- attemptAttackDeclaration reaches only for an interpreter that repeats a
      -- rejected declaration.
      settle target taken rest = case rest of
        [] -> taken
        (oid, options) : more ->
          if ceilingOver taken more == Just target
            then settle target taken more
            else case filter (\option -> ceilingOver (taken <> [(oid, option)]) more == Just target) options of
              option : _ -> settle target (taken <> [(oid, option)]) more
              -- Unreachable while `target` is attained from `taken` and `rest`,
              -- which every call keeps true; leaving the creature out keeps the
              -- answer a declaration.
              [] -> settle target taken more
      -- The witness declaration keeps every pin of the first system attaining
      -- the maximum, so it obeys at least that system's groups, and settles the
      -- rest against what the pairs still owe. With no group in force the only
      -- system is the empty one and this is the walk over `eligible` it replaced.
      witness = case Maybe.mapMaybe (\pinned -> fmap ((,) pinned) (scoreOf pinned)) systems of
        [] -> []
        scored -> case filter (\pair -> snd pair == maximumMet) scored of
          [] -> []
          pinned : _ -> settle (maximumMet - obeyedBy (fst pinned)) (pinnedEntries (fst pinned)) (scanRest (fst pinned))
   in ( required,
        -- The board almost every game is played on, short-circuited: with no
        -- requirement in force every weight is zero, so the walk below leaves
        -- every candidate out and the answer is the empty declaration. Taken
        -- before `eligible` is forced, which is what keeps AttackCost.costsOn off
        -- the ordinary declare attackers step entirely.
        if Requirement.vacuous required
          then Map.empty
          else Map.fromList (fmap (\(oid, (target, _)) -> (oid, target)) witness)
      )

-- CR 508.1d's maximization under CR 802.3a's bounds: the heaviest assignment of
-- creatures to announcements at EVERY size, element k being the most weight
-- exactly k creatures can carry, ending at the largest size the bounds admit.
-- Each creature is its weighted announcements; each of `groups` bounds how many
-- are announced at one of its members, and `roomAt` how many may share one
-- announcement (Nothing for no bound).
--
-- Exact for ANY family of groups, crossing ones included -- two gated bounds
-- whose gates fail at overlapping seat sets (Synthetic Tidal Palisade beside
-- Synthetic Ridge Palisade). The announcements fall into CLASSES by which groups
-- hold them, and the groups bound only the number in each class: every
-- assignment has a count per class that the groups allow, and every assignment
-- under such counts obeys the groups. So the answer at each size is the best
-- over the class counts the groups allow -- the maximal ones suffice, a smaller
-- count admitting fewer assignments -- of one flow per count, capped there.
-- Parun.CombatSpec's CrossingAttackBounds group is the proof.
heaviestBySize :: (Ord target) => [(Set.Set target, Integer)] -> (target -> Maybe Integer) -> [[(target, Natural.Type.Natural)]] -> [Natural.Type.Natural]
heaviestBySize groups roomAt creatures =
  let present = Set.fromList (Foldable.concatMap (fmap fst) creatures)
      -- Each bound over the announcements some creature can make; one reaching
      -- none of them constrains nothing.
      bounds = zip [0 :: Int ..] (filter (not . Set.null . fst) (fmap (Bifunctor.bimap (Set.intersection present) (max 0)) groups))
      classOf target =
        Set.fromList
          ( do
              (index, (members, _)) <- bounds
              Monad.guard (Set.member target members)
              pure index
          )
      -- The classes some group holds, each with the most it can ever take.
      bounded = do
        sig <- Set.toList (Set.fromList (fmap classOf (Set.toList present)))
        Monad.guard (not (Set.null sig))
        pure
          ( sig,
            Foldable.minimum
              ( toInteger (Foldable.length creatures) : do
                  (index, (_, room)) <- bounds
                  Monad.guard (Set.member index sig)
                  pure room
              )
          )
      allows counts =
        Foldable.all
          ( \(index, (_, room)) ->
              Foldable.sum
                (fmap snd (filter (\(sig, _) -> Set.member index sig) counts))
                <= room
          )
          bounds
      countings = filter allows (traverse (\(sig, most) -> fmap ((,) sig) [0 .. most]) bounded)
      maximal counts = not (Foldable.any (\(sig, n) -> allows (fmap (\(other, m) -> (other, if other == sig then m + 1 else m)) counts) && Just (n + 1) <= lookup sig bounded) counts)
      pointwise xs ys = case (xs, ys) of
        ([], _) -> ys
        (_, []) -> xs
        (x : more, y : rest) -> max x y : pointwise more rest
   in Foldable.foldl' pointwise [] (fmap (\counts -> flowBySize classOf (Map.fromList counts) roomAt creatures) (filter maximal countings))

-- `heaviestBySize` under one count per class: a minimum-cost flow by successive
-- shortest paths, a start node to each creature, creature to each of its
-- announcements at the negated weight, announcement to its class under its room,
-- and class to the finish under its count (unbounded for a class no group
-- holds). Each augmenting path adds one creature, re-aiming any others along it,
-- and the flow of value k it leaves is the cheapest of that value, so the running
-- sums are the answer at each size. The initial network is acyclic and
-- successive shortest paths never makes a negative cycle, so Bellman-Ford is
-- sound throughout.
--
-- The backward arcs are a fence rather than a proof: dropping them keeps the
-- Combat subtree green, since Parun.CombatEffectSpec's Crawlspace board re-aims
-- its third creature at carol directly rather than along a path moving another.
flowBySize :: (Ord target, Ord klass) => (target -> klass) -> Map.Map klass Integer -> (target -> Maybe Integer) -> [[(target, Natural.Type.Natural)]] -> [Natural.Type.Natural]
flowBySize classOf counts roomAt creatures =
  let start = 0 :: Int
      finish = 1 :: Int
      creatureNodes = zip [2 :: Int ..] creatures
      present = Set.fromList (Foldable.concatMap (fmap fst) creatures)
      targetNodes = Map.fromList (zip (Set.toList present) [2 + Foldable.length creatures ..])
      classNodes = Map.fromList (zip (Set.toList (Set.map classOf present)) [2 + Foldable.length creatures + Map.size targetNodes ..])
      nodeCount = 2 + Foldable.length creatures + Map.size targetNodes + Map.size classNodes
      -- (from, to, capacity, cost), Nothing being no capacity bound.
      arcs =
        fmap (\(node, _) -> (start, node, Just 1, 0)) creatureNodes
          <> ( do
                 (node, options) <- creatureNodes
                 (target, weight) <- options
                 pure (node, Map.findWithDefault finish target targetNodes, Just 1, negate (toInteger weight))
             )
          <> fmap (\(target, node) -> (node, Map.findWithDefault finish (classOf target) classNodes, roomAt target, 0)) (Map.toList targetNodes)
          <> fmap (\(klass, node) -> (node, finish, Map.lookup klass counts, 0)) (Map.toList classNodes)
      indexed = zip [0 :: Int ..] arcs
      -- The residual network under `flows`: each arc forward while it has
      -- capacity left, and backward while it carries flow, each tagged with the
      -- arc it moves and which way.
      residual flows = do
        (index, (from, to, capacity, cost)) <- indexed
        let carried = Map.findWithDefault 0 index flows
        ( do
            Monad.guard (Maybe.maybe True (> carried) capacity)
            [(from, to, cost, (index, 1 :: Integer))]
          )
          <> (Monad.guard (carried > 0) *> [(to, from, negate cost, (index, -1))])
      -- Bellman-Ford from the start, each node's distance and the residual arc
      -- it was last improved through.
      shortest flows =
        let edges = residual flows
            relax state (from, to, cost, step) = case Map.lookup from (fst state) of
              Nothing -> state
              Just here ->
                if Maybe.maybe True (> here + cost) (Map.lookup to (fst state))
                  then Bifunctor.bimap (Map.insert to (here + cost)) (Map.insert to (from, step)) state
                  else state
            rounds n state =
              let next = Foldable.foldl' relax state edges
               in if n <= (0 :: Int) || next == state then next else rounds (n - 1) next
         in rounds nodeCount (Map.singleton start 0, Map.empty)
      -- The arcs from the start to `node` along the improvements, fuelled so a
      -- walk that never reaches the start stops rather than looping.
      pathTo via fuel node
        | node == start = Just []
        | fuel <= (0 :: Int) = Nothing
        | otherwise = do
            (from, step) <- Map.lookup node via
            steps <- pathTo via (fuel - 1) from
            pure (step : steps)
      augment flows = do
        let (distances, via) = shortest flows
        cost <- Map.lookup finish distances
        steps <- pathTo via nodeCount finish
        pure (negate cost, Foldable.foldl' (\acc (index, delta) -> Map.insertWith (+) index delta acc) flows steps)
      run flows total =
        Integer.toNaturalSaturating total : case augment flows of
          Nothing -> []
          Just (gain, more) -> run more (total + gain)
   in run Map.empty 0

-- CR 508.1b's announcement list for the combat in progress, empty when no
-- defending player has been chosen -- which is a combat no creature may attack
-- in, so no requirement can be instantiated and none can be disobeyed.
--
-- CR 102.1 / 506.3c / 508.4a: a defending player who has left the game since
-- the beginning of combat step designated them is not one to announce. The
-- designation itself keeps them: a battle they protect stays attacked by what
-- already attacks it (CR 704.5x), which stillAttackedBattle reads through it. The
-- departure scenarios "a player who leaves during beginning of combat cannot be
-- attacked" and "a player who left is not offered to tokens entering
-- attacking" prove it.
declarableTargets :: GameState.GameState -> [AttackTarget.AttackTarget]
declarableTargets gs =
  let playing = Game.stillPlaying gs
   in Foldable.concatMap (\defender -> NonEmpty.toList (attackTargets defender gs)) (filter (\x -> Foldable.elem x playing) (Defender.defendingPlayers gs))

-- How many of `required` this declaration obeys (CR 508.1d): a requirement
-- instance is obeyed exactly when the declaration attacks with its creature AND
-- announces its target for that creature; a GROUP instance is obeyed by any one
-- of its announcements. Summing multiplicities rather than counting keys,
-- because CR 508.1d counts REQUIREMENTS: two naming one pair are both obeyed by
-- making that announcement.
attackRequirementsMet :: Requirement.Instances (ObjectId.ObjectId, AttackTarget.AttackTarget) -> Map.Map ObjectId.ObjectId AttackTarget.AttackTarget -> Natural.Type.Natural
attackRequirementsMet required declaration =
  Requirement.met required (Set.fromList (Map.toList declaration))

-- CR 508.1d asked of a declaration that has already passed CR 508.1a and CR
-- 508.1c: does it obey at least as many requirements as the maximum? Split out so
-- declareAttackers can ask it against a ceiling it computed once, and so the two
-- cannot drift.
obeysAttackRequirements :: (Requirement.Instances (ObjectId.ObjectId, AttackTarget.AttackTarget), Map.Map ObjectId.ObjectId AttackTarget.AttackTarget) -> Map.Map ObjectId.ObjectId AttackTarget.AttackTarget -> Bool
obeysAttackRequirements (required, best) chosen =
  attackRequirementsMet required chosen >= attackRequirementsMet required best

-- CR 508.1d over a declaration it rejects: the creatures among `declarable` it
-- leaves home that a requirement on that creature alone says attack -- a
-- `pairs` instance, or a conditional entry's once the declaration triggers it.
-- A group requirement names no one creature, so names none. What the CR 734.1
-- note on the rewind names (Undoing.IllegalDeclaration);
-- Parun.CombatCostSpec's DeclarationRetry cases are the proof.
attackersLeftHome :: Set.Set ObjectId.ObjectId -> (Requirement.Instances (ObjectId.ObjectId, AttackTarget.AttackTarget), Map.Map ObjectId.ObjectId AttackTarget.AttackTarget) -> Map.Map ObjectId.ObjectId AttackTarget.AttackTarget -> Set.Set ObjectId.ObjectId
attackersLeftHome declarable bound proposal
  | obeysAttackRequirements bound proposal = Set.empty
  | otherwise =
      let required = fst bound
          declared = Set.fromList (Map.toList proposal)
          triggered = do
            (triggers, (_, these)) <- Map.toList (Requirement.conditional required)
            Monad.guard (not (Set.disjoint triggers declared))
            pure these
          named = Set.map fst (Map.keysSet (Map.unions (Requirement.pairs required : triggered)))
       in Set.filter (\oid -> Map.notMember oid proposal && Set.member oid declarable) named

-- CR 508.1d before a declaration is made: the creatures a requirement on that
-- creature alone names (attackersLeftHome's reading) that EVERY declaration
-- obeying the maximum attacks with, so leaving one home is illegal whatever
-- else is declared. A creature some maximal declaration leaves home is not
-- named: which of those to make is the player's choice. Asked first of the free
-- declarations without it, then whether adding it betters every other
-- (attackCompelled, no requirement conditioned on the declaration in force),
-- then of attackExists.
-- Parun.WebQuestionSpec's Berserkers of Blood Ridge and Mogg Flunkies warnings
-- are the proof.
attackersRequired :: PlayerId.PlayerId -> GameState.GameState -> Set.Set ObjectId.ObjectId
attackersRequired pid gs =
  let (candidates, barred) = attackCandidates pid gs
      alone = aloneAnnouncements candidates gs
      limits = CombatRestriction.attackLimit gs
      boundOf = attackCeilingGiven limits alone barred candidates gs
      (required, best) = boundOf Map.empty
      targets = declarableTargets gs
      tollOf = attackTolls candidates gs
      kin = attackKin alone barred candidates required tollOf gs
      affordable = attackPayable kin gs
      named = Set.map fst (Map.keysSet (Map.unions (Requirement.pairs required : fmap snd (Map.elems (Requirement.conditional required)))))
      freeWithout oid = snd (ceilingUnder (\o target -> o /= oid && Foldable.null (tollOf o target)) required limits alone barred candidates gs)
      others oid = Map.fromList (Maybe.mapMaybe (\o -> let open = filter (attackTargetAllowed barred o) targets in if o == oid || Foldable.null open then Nothing else Just (o, open)) candidates)
      compelled oid = Map.null (Requirement.conditional required) && Foldable.any (attackCompelled tollOf limits alone barred candidates (others oid) gs) (filter ((==) oid . fst) (Map.keys (Requirement.pairs required)))
      staysHome oid =
        attackRequirementsMet required (freeWithout oid) >= attackRequirementsMet required best
          || not (compelled oid) && Map.findWithDefault False oid missable
      -- One answer for creatures alike.
      missable = Map.fromList (Foldable.concatMap (\group -> foldMap (\oid -> let found = attackExists kin affordable limits alone barred candidates boundOf [] (Set.fromList (fmap ((,) oid) targets)) gs in fmap (flip (,) found) group) (take 1 group)) kin)
   in Set.filter (not . staysHome) (Set.intersection named (Set.fromList candidates))

-- CR 508.1d: whether any payable declaration of creatures at the announcements
-- `open` lists is bettered by adding this required one, which is free, counted
-- by no bound, and leaves the rest payable: they are even at the dearest
-- announcement each may make, or tapping it takes away nothing they are paid
-- with.
attackCompelled :: (ObjectId.ObjectId -> AttackTarget.AttackTarget -> [(ObjectId.ObjectId, Cost.Type.Cost Keyword.Keyword)]) -> CombatRestriction.AttackLimits -> Map.Map (ObjectId.ObjectId, AttackTarget.AttackTarget) [CombatRestriction.Company] -> Set.Set (ObjectId.ObjectId, AttackTarget.AttackTarget) -> [ObjectId.ObjectId] -> Map.Map ObjectId.ObjectId [AttackTarget.AttackTarget] -> GameState.GameState -> (ObjectId.ObjectId, AttackTarget.AttackTarget) -> Bool
attackCompelled tollOf limits alone barred candidates open gs (oid, target) =
  let dearest o these =
        let priced = fmap (\t -> (t, tollOf o t)) these
         in fmap fst (Foldable.find (\(_, toll) -> Foldable.all (\(_, other) -> tollCovers other toll) priced) priced)
   in Map.notMember oid open
        && Map.null alone
        && Foldable.elem oid candidates
        && attackTargetAllowed barred oid target
        && Foldable.all (\(seats, _) -> not (countsAt seats target gs)) (Map.toList (CombatRestriction.whole limits))
        && Map.notMember (CombatRestriction.attacked target) (CombatRestriction.perTarget limits)
        && Foldable.null (tollOf oid target)
        && ( Maybe.maybe False (\rest -> attackAffordable (Map.insert oid target rest) gs) (Map.traverseWithKey dearest open)
               || Foldable.all (\(o, these) -> Foldable.all (tollOnlyMana . tollOf o) these) (Map.toList open)
                 && Foldable.all (\p -> Cost.sameMana p gs (attackersTapped (Set.singleton oid) gs)) (ListUtils.nubOrd (Maybe.mapMaybe (\o -> Projection.controllerOf o gs) (Map.keys open)))
           )

-- CR 508.1: is this declaration one the active player may make? All three checks
-- the rules ask for, in the order they ask them: CR 508.1a's chosen-from set, CR
-- 508.1c's restrictions, then CR 508.1d's requirements.
--
-- CR 508.1c's PER-CREATURE restrictions are not a separate conjunct: being a
-- candidate IS obeying every restriction of that shape (canAttack). CR 508.1d is a
-- MAXIMIZATION rather than a check, and is what makes declaring no attackers at
-- all illegal under a Curse of the Nightly Hunt.
--
-- The creature list is CR 508.1b's announcement when the rule calls for none:
-- every creature attacks the defending player, which is the announcement parun
-- makes without asking on a board with no planeswalker and no battle. A
-- declaration that names its targets goes through legalAttackDeclarationAs.
legalAttackDeclaration :: PlayerId.PlayerId -> [ObjectId.ObjectId] -> GameState.GameState -> Bool
legalAttackDeclaration pid chosen gs = case declarableTargets gs of
  -- No defending player: CR 508.1b has nothing to announce, so no creature can
  -- attack and only the empty declaration is a declaration at all. Its
  -- requirements are empty too, every instance being minted against a target.
  [] -> Foldable.null chosen
  target : _ -> legalAttackDeclarationAs pid (fmap (\oid -> (oid, target)) chosen) gs

-- legalAttackDeclaration with CR 508.1b's announcement spelled out, which is the
-- form a board with a planeswalker or a battle on it needs.
legalAttackDeclarationAs :: PlayerId.PlayerId -> [(ObjectId.ObjectId, AttackTarget.AttackTarget)] -> GameState.GameState -> Bool
legalAttackDeclarationAs pid chosen gs = legalAttackDeclarationGiven (legalAttackers pid gs) (Map.fromList chosen) gs

legalAttackDeclarationGiven :: [ObjectId.ObjectId] -> Map.Map ObjectId.ObjectId AttackTarget.AttackTarget -> GameState.GameState -> Bool
legalAttackDeclarationGiven candidates chosen gs =
  -- Both gathered ONCE and shared with the ceiling: the restriction check and the
  -- maximization have to be judging one board.
  let alone = aloneAnnouncements candidates gs
      limits = CombatRestriction.attackLimit gs
      barred = barredAnnouncements candidates gs
   in Foldable.all (\oid -> Foldable.elem oid candidates) (Map.keys chosen)
        -- CR 508.1b: an announcement outside the list is not a declaration at all.
        -- Vacuous on the empty declaration, which is what keeps declining legal in
        -- a combat with no defending player.
        && Foldable.all (\target -> Foldable.elem target (declarableTargets gs)) (Map.elems chosen)
        -- CR 508.1c's aimed-at restriction, asked of the ANNOUNCEMENTS rather
        -- than of the candidate list: this is the conjunct that makes a creature
        -- with no legal announcement undeclarable, since every target it could
        -- have been given fails here.
        && Foldable.all (uncurry (attackTargetAllowed barred)) (Map.toList chosen)
        && attackProposalAllowedGiven limits alone (attackCeilingGiven limits alone barred candidates gs) chosen gs

-- A declaration that is always legal: one attaining CR 508.1d's maximum, which
-- with no requirement in force is the empty one (declining to attack). CR 508.1's
-- preamble asks for a fresh declaration instead, so this is reached only when an
-- interpreter REPEATS a declaration that was already rewound. It obeys CR
-- 508.1c as well as CR 508.1d, attackCeiling's search having ranged over the legal
-- declarations only. Ordered by `candidates` rather than by Map.toList, so it
-- comes back in the order the player was offered its creatures.
forcedAttackDeclaration :: (Requirement.Instances (ObjectId.ObjectId, AttackTarget.AttackTarget), Map.Map ObjectId.ObjectId AttackTarget.AttackTarget) -> [ObjectId.ObjectId] -> [(ObjectId.ObjectId, AttackTarget.AttackTarget)]
forcedAttackDeclaration (_, best) =
  Maybe.mapMaybe (\oid -> fmap ((,) oid) (Map.lookup oid best))

-- CR 509.1a: a blocking creature must be untapped, unless a waiver lifts that,
-- and controlled by the defending player. Plus CR 509.1b's PER-CREATURE
-- restrictions, which are the last conjunct, on canAttackGiven's terms and for
-- its reason.
--
-- Only the per-creature ones. CR 509.1b's restrictions are mostly PAIRWISE
-- (flying, fear), which live in pairAllowed, and CR 702.111b's menace is
-- SET-SHAPED, which lives in blockDeclarationAllowed. Summoning sickness is NOT a
-- blocking restriction: CR 302.6 says nothing about blocking.
--
-- canBlockGiven/legalBlockersGiven are canAttackGiven's pair, hoisted for the
-- same reason and with the same snapshot argument.
canBlock :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
canBlock pid oid gs = canBlockGiven (Snapshot.onDemand gs) (CombatRestriction.cantBlock (Just pid) [oid] gs) (RulePermission.waivers [oid] gs) pid oid gs

canBlockGiven :: Snapshot.Snapshot -> Set.Set ObjectId.ObjectId -> Map.Map (ObjectId.ObjectId, RuleWaiver.RuleWaiver) a -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
canBlockGiven (Snapshot.MkSnapshot {Snapshot.projected = pcs, Snapshot.grants = grants}) restricted waived pid oid gs = case Game.lookupObject oid gs of
  Nothing -> False
  Just obj ->
    Projection.controllerOfGiven grants oid gs == Just pid
      -- Battlefield MEMBERSHIP, for canAttackGiven's reason above.
      && Set.member oid (GameState.battlefield gs)
      -- `waived` lets a tapped one block as though it were untapped (Masako the
      -- Humorless); it lifts this conjunct alone, and the creature stays tapped.
      && (Object.tapped obj == TapState.Untapped || Map.member (oid, RuleWaiver.UntappedBlocker) waived)
      && isCreatureObjectGiven pcs oid gs
      -- CR 509.1a's "they can't also be battles", the blocking twin of the
      -- conjunct in canAttackGiven and separate from the creature test for the
      -- same reason.
      && not (Projection.isBattleGiven pcs oid gs)
      -- CR 509.1b: every per-creature blocking restriction in force -- printed
      -- (Pacifism), minted by rule 702 from a keyword (unleash, CR 702.98a), or
      -- stored by the resolution that said it (Zirda, the Dawnwaker).
      && not (Set.member oid restricted)

legalBlockers :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
legalBlockers pid gs = legalBlockersGiven (Snapshot.whole gs) pid gs

-- The restriction and waiver walks are taken HERE rather than handed in:
-- nothing but this filter reads them, where the grant list and the projection
-- are shared with the whole blocking search.
legalBlockersGiven :: Snapshot.Snapshot -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
legalBlockersGiven board pid gs =
  let controlled = Projection.controlsGiven (Snapshot.grants board) pid gs
      -- CR 509.1a's defending player is `pid`, the one declaring blocks, so a
      -- CR 508.5 gate about them is read at that seat. Unobserved by any board;
      -- CombatRestriction.cantBlock says why.
      restricted = CombatRestriction.cantBlock (Just pid) controlled gs
      waived = RulePermission.waivers controlled gs
   in filter (\oid -> canBlockGiven board restricted waived pid oid gs) controlled

-- CR 702.9b: a creature with flying can't be blocked except by creatures with
-- flying and/or reach (CR 702.17b).
--
-- Note the asymmetry, easy to get backwards: 702.9b's second sentence says a
-- creature with flying CAN block a creature with or without flying, so flying
-- restricts being blocked, never blocking. The question is asked of the ATTACKER
-- first, and only then of the blocker.
evasionAllowsGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Bool
evasionAllowsGiven pcs blocker attacker gs =
  not (Projection.hasKeywordGiven pcs Keyword.Flying attacker gs)
    || Projection.hasKeywordGiven pcs Keyword.Flying blocker gs
    || Projection.hasKeywordGiven pcs Keyword.Reach blocker gs

-- CR 702.36b: a creature with fear can't be blocked except by artifact creatures
-- and/or black creatures.
--
-- evasionAllowsGiven's asymmetry. Both halves of the exception read the
-- PROJECTION: a
-- creature made black by a CR 613 layer-5 effect blocks legally, and a devoid
-- creature with a black mana cost does not.
fearAllowsGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Bool
fearAllowsGiven pcs blocker attacker gs =
  not (Projection.hasKeywordGiven pcs Keyword.Fear attacker gs)
    || Set.member CardType.Artifact (Projection.cardTypesGiven pcs blocker gs)
    || Set.member Color.Black (Projection.colorsGiven pcs blocker gs)

-- CR 702.13b: a creature with intimidate can't be blocked except by artifact
-- creatures and/or creatures that SHARE A COLOR WITH IT.
--
-- Fear's shape with the colour half generalised to an OVERLAP, since 702.13b
-- compares the two creatures where 702.36b names a fixed colour. Both sides
-- projected, for fearAllowsGiven's reason; evasionAllowsGiven's asymmetry; membership
-- and never a count (CR 702.13c).
--
-- The overlap test is what gets a COLOURLESS attacker right: CR 105.2c says a
-- colourless object has no color, so such an intimidator shares a colour with
-- nobody and only artifact creatures may block it.
intimidateAllowsGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Bool
intimidateAllowsGiven pcs blocker attacker gs =
  not (Projection.hasKeywordGiven pcs Keyword.Intimidate attacker gs)
    || Set.member CardType.Artifact (Projection.cardTypesGiven pcs blocker gs)
    || not
      ( Set.disjoint
          (Projection.colorsGiven pcs blocker gs)
          (Projection.colorsGiven pcs attacker gs)
      )

-- CR 702.28b: a creature with shadow can't be blocked by creatures without
-- shadow, and a creature without shadow can't be blocked by creatures with
-- shadow.
--
-- The ONE evasion gate that is not evasionAllowsGiven's asymmetry: 702.28b's second
-- sentence restricts BLOCKING, so the two sentences together are exactly "the two
-- agree", written as an equality that cannot drift into stating only one of them.
-- A separate conjunct in pairAllowedGiven rather than folded into
-- evasionAllowsGiven, since CR 509.1b checks EVERY restriction in force.
-- Membership and never a count (CR 702.28c).
--
-- `pretended` is the sides whose shadow permissions read otherwise for the pair
-- asking (shadowWaived). Attacker reads it as lacking shadow, so a permitted
-- blocker that has shadow itself blocks nothing, whatever else permits it
-- (Aether Web's ruling, 2006-09-25; the aether-web-on-heartwood-dryad-*
-- scenarios). Blocker reads the blocker as having it, and only against an
-- attacker with shadow, so it bars nothing (Heartwood Dryad).
shadowAllowsGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> Set.Set BlockRole.BlockRole -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Bool
shadowAllowsGiven pcs pretended blocker attacker gs =
  let shadowed = Projection.hasKeywordGiven pcs Keyword.Shadow attacker gs && not (Set.member BlockRole.Attacker pretended)
   in shadowed == Projection.hasKeywordGiven pcs Keyword.Shadow blocker gs
        || (shadowed && Set.member BlockRole.Blocker pretended)

-- The side a RuleWaiver.ShadowEvasion names, RulePermission.blockWaivedBy's
-- selector: a wildcard, since it asks about one constructor.
shadowWaived :: RuleWaiver.RuleWaiver -> Maybe BlockRole.BlockRole
shadowWaived waiver = case waiver of
  RuleWaiver.ShadowEvasion role -> Just role
  _ -> Nothing

-- CR 702.31b: a creature with horsemanship can't be blocked by creatures without
-- horsemanship.
--
-- Shadow's first sentence without shadow's second, the omission being the rule's
-- own: 702.31b's second sentence permits blocking either way. So this is
-- evasionAllowsGiven's asymmetry, and shadow's equality would be wrong here, barring a
-- horseman from blocking a groundling -- the falsifier in Parun.CombatSpec.
-- Membership and never a count (CR 702.31c).
horsemanshipAllowsGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Bool
horsemanshipAllowsGiven pcs blocker attacker gs =
  not (Projection.hasKeywordGiven pcs Keyword.Horsemanship attacker gs)
    || Projection.hasKeywordGiven pcs Keyword.Horsemanship blocker gs

-- CR 702.118b: a creature with skulk can't be blocked by creatures with GREATER
-- POWER.
--
-- evasionAllowsGiven's asymmetry; membership and never a count (CR 702.118c).
--
-- Both powers come off the PROJECTION (CR 613.4c layer 7c), read at declaration
-- time; nothing re-checks them, and CR 509.1h keeps the attacker blocked whatever
-- happens to the blocker later.
skulkAllowsGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Bool
skulkAllowsGiven pcs blocker attacker gs =
  not (Projection.hasKeywordGiven pcs Keyword.Skulk attacker gs)
    || case (Projection.powerGiven pcs blocker gs, Projection.powerGiven pcs attacker gs) of
      (Just b, Just a) -> b <= a
      -- Unreachable: CR 208.5 leaves every creature with a power, and both
      -- arguments are creatures by the time pairAllowedGiven asks. Permissive,
      -- since a restriction that cannot be evaluated forbids nothing.
      _ -> True

-- CR 702.14c: a creature with landwalk can't be blocked as long as the defending
-- player controls at least one land matching the specified criterion.
--
-- The BLOCKER is not an argument, which is CR 702.14d stated in the type: landwalk
-- abilities don't cancel one another, so a player who controls a snow Forest AND a
-- creature with snow forestwalk still may not block a snow-forestwalker.
--
-- evasionAllowsGiven's asymmetry; membership over the keyword map and never its counts
-- (CR 702.14e). The MAP rather than hasKeywordGiven, because CR 702.14a's [type]
-- rides the constructor, so there is no single Keyword value to ask about. All
-- four of CR 702.14c's clauses, the keyword carrying a Filter. `waived` is what
-- permissions lift for the pair asking (landwalkWaived): Nothing every landwalk
-- (Street Savvy), Just a criterion every kind of that one (Gosta Dirk's
-- islandwalk; Keyword.landwalkIsKindOf), so an attacker's other landwalk still
-- counts.
landwalkAllowsGiven :: Snapshot.Snapshot -> Set.Set (Maybe (Filter.Type.Filter Keyword.Keyword)) -> ObjectId.ObjectId -> GameState.GameState -> Bool
landwalkAllowsGiven (Snapshot.MkSnapshot {Snapshot.projected = pcs, Snapshot.grants = grants}) waived attacker gs =
  let -- A wildcard rather than an exhaustive case: this asks about ONE named
      -- constructor rather than classifying every keyword.
      landCriterionOf keyword = case keyword of
        Keyword.Landwalk criterion | not (Foldable.any (maybe True (\named -> Keyword.Engine.landwalkIsKindOf named criterion)) waived) -> Just criterion
        _ -> Nothing
      walked = Maybe.mapMaybe landCriterionOf (Map.keys (Projection.keywordsGiven pcs attacker gs))
      -- CR 508.5, in Parun.Engine.Defender: landwalk is an ability of an attacking
      -- creature referring to a defending player, so the player is read off the
      -- ATTACK and not off the blocker's controller -- CR 310.9d breaks the two
      -- apart once a battle is attacked. Nothing means the object is not attacking
      -- at all; an attacker whose battle has left still reads CR 506.2's defending
      -- player, which Parun.BattleSpec's departed-Siege trio proves.
      defendingPlayer = Defender.playerOfAttacker Projection.viewWithLastKnownAnywhere attacker gs
      -- CR 702.14c's lands of the defending player. Lazy, and load-bearing: this
      -- walks the whole battlefield, and `any` below never forces it for an
      -- attacker without landwalk.
      defendersLands = foldMap (\pid -> Projection.controlsGiven grants pid gs) defendingPlayer
      -- CR 109.5's "you" for the criterion is the ATTACKER's controller and the
      -- source is the attacker, the pairing every keyword-borne Filter takes.
      -- Hoisted, since it does not vary per candidate.
      context = Projection.sourceContext gs (Projection.controllerOfGiven grants attacker gs) attacker
      -- The land-ness is asked HERE and never by the criterion: every clause of CR
      -- 702.14c reads "at least one LAND". Load-bearing where the criterion names
      -- no land type at all -- Vectis Gloves' artifact landwalk, Dryad
      -- Sophisticate's nonbasic landwalk -- and redundant where it names one,
      -- since CR 205.3d is enforced at the grant (Parun.Engine.Projection).
      -- ONE projection per candidate: Filter.cardTypes is the very set
      -- Projection.cardTypesGiven would rebuild.
      matchesCriterion criterion oid =
        let view = Projection.viewOfObjectGiven pcs grants oid gs
         in Set.member CardType.Land (Filter.cardTypes view) && Filter.matches context view criterion
   in not (Foldable.any (\criterion -> Foldable.any (matchesCriterion criterion) defendersLands) walked)

-- The landwalk a RuleWaiver.LandwalkEvasion names, RulePermission.blockWaivedBy's
-- selector: a wildcard, since it asks about one constructor.
landwalkWaived :: RuleWaiver.RuleWaiver -> Maybe (Maybe (Filter.Type.Filter Keyword.Keyword))
landwalkWaived waiver = case waiver of
  RuleWaiver.LandwalkEvasion criterion -> Just criterion
  _ -> Nothing

-- CR 509.1b's restrictions on HOW MANY creatures block one attacker, both
-- directions: CR 702.111b's menace, which can't be blocked except by two or
-- more creatures, and a card's "can't be blocked by more than N creatures"
-- (Charging Rhino) or "except by N or more" (Phyrexian Colossus), whose bounds
-- `most` carries keyed by attacker.
--
-- The blocking side's SET-SHAPED restriction, aloneAllows' twin, and the reason
-- this takes the whole declaration where its siblings above take a pair.
--
-- "EXCEPT BY two or more", not "must be blocked by two or more": an attacker
-- nobody blocked is not blocked at all, which is why this folds over the attackers
-- the declaration MENTIONS rather than over every attacker in combat.
--
-- evasionAllowsGiven's asymmetry, so a creature with menace blocking alone is legal.
-- Membership rather than a per-keyword count (CR 702.111c), so a creature with two
-- instances still needs two blockers rather than four.
blockerCountsAllowedGiven :: Map.Map ObjectId.ObjectId CombatRestriction.Counted -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId) -> GameState.GameState -> Bool
blockerCountsAllowedGiven most pcs declaration gs =
  let -- blocker -> attackers inverted into attacker -> its blockers. One
      -- blocker declared against two attackers counts once for each of them and
      -- never twice: CR 702.111b counts CREATURES blocking, not blocks.
      blockersBy = Map.fromListWith Set.union (do (blocker, attackers) <- Map.toList declaration; attacker <- Set.toList attackers; pure (attacker, Set.singleton blocker))
      -- The count first, so a comfortably blocked attacker never pays for a
      -- keyword read inside bestBlockDeclaration's search.
      allowed (attacker, blocking) =
        CombatRestriction.admits (Map.findWithDefault mempty attacker most) blocking
          && (Set.size blocking >= 2 || not (Projection.hasKeywordGiven pcs Keyword.Menace attacker gs))
   in Foldable.all allowed (Map.toList blockersBy)

-- CR 509.1b asked of ONE (blocker, attacker) pair: may this creature block that
-- one at all? This is also what CR 509.1c's requirements mean by "able to block"
-- (Lure), which is why it is a named function.
--
-- A conjunction of independent checks, because CR 509.1b says different evasion
-- abilities are cumulative: an attacker with flying AND shadow admits only
-- blockers that answer both. Every restriction asked here is at most pairwise;
-- menace (CR 702.111b) constrains the SET blocking one attacker, so it is asked in
-- blockDeclarationAllowed.
pairAllowed :: [ObjectId.ObjectId] -> [ObjectId.ObjectId] -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Bool
pairAllowed candidates attackers blocker attacker gs =
  let reaching = RulePermission.blockWaived RuleWaiver.FlyingEvasion candidates attackers gs
      unshadowed = RulePermission.blockWaivedBy shadowWaived candidates attackers gs
      unwalked = RulePermission.blockWaivedBy landwalkWaived candidates attackers gs
   in pairAllowedGiven (Snapshot.onDemand gs) (CombatRestriction.barredBlocks reaching candidates attackers gs, reaching, unshadowed, unwalked) candidates attackers blocker attacker gs

-- pairAllowed against a pre-projected board: this is asked once per (blocker,
-- attacker) PAIR, so each evasion read would otherwise be a fresh gather in a
-- doubly nested loop. An EMPTY pcs is a cache miss the projection recovers
-- from, but an empty grant list is a wrong answer.
--
-- `barred` is CR 509.1b's PAIRWISE restrictions, stated on either side of the
-- pair, decided for every pair by CombatRestriction.barredBlocks. An EMPTY
-- set is a board stating no such restriction rather than a cache miss.
-- `reaching` is the pairs a permission lets block as though the blocker had
-- reach (CR 702.9b; RulePermission.blockWaived), on the same terms; `barred`
-- already reads such a pair's blocker with reach (CR 609.4). `unshadowed` is,
-- per pair, shadowAllowsGiven's sides. `unwalked` is, per pair, the landwalks a
-- permission lets it block as though the attacker lacked (CR 702.14c;
-- landwalkAllowsGiven).
pairAllowedGiven :: Snapshot.Snapshot -> (Set.Set (ObjectId.ObjectId, ObjectId.ObjectId), Set.Set (ObjectId.ObjectId, ObjectId.ObjectId), Map.Map (ObjectId.ObjectId, ObjectId.ObjectId) (Set.Set BlockRole.BlockRole), Map.Map (ObjectId.ObjectId, ObjectId.ObjectId) (Set.Set (Maybe (Filter.Type.Filter Keyword.Keyword)))) -> [ObjectId.ObjectId] -> [ObjectId.ObjectId] -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Bool
pairAllowedGiven board@(Snapshot.MkSnapshot {Snapshot.projected = pcs}) (barred, reaching, unshadowed, unwalked) candidates attackers blocker attacker gs =
  -- CR 509.1a: the blocker must be one this player could block with at all, and
  -- the attacker must actually be attacking.
  Foldable.elem blocker candidates
    && Foldable.elem attacker attackers
    && (evasionAllowsGiven pcs blocker attacker gs || Set.member (blocker, attacker) reaching)
    && fearAllowsGiven pcs blocker attacker gs
    && intimidateAllowsGiven pcs blocker attacker gs
    && shadowAllowsGiven pcs (Map.findWithDefault Set.empty (blocker, attacker) unshadowed) blocker attacker gs
    && horsemanshipAllowsGiven pcs blocker attacker gs
    && skulkAllowsGiven pcs blocker attacker gs
    && landwalkAllowsGiven board (Map.findWithDefault Set.empty (blocker, attacker) unwalked) attacker gs
    && not (Set.member (blocker, attacker) barred)

-- CR 509.1b: the defending player checks each creature for RESTRICTIONS, and if
-- any are disobeyed the DECLARATION is illegal.
--
-- The unit of legality is the whole declaration, not the pair: menace (CR 702.111b)
-- constrains the SET blocking an attacker, which no per-pair predicate can express.
--
-- All three shapes of restriction are asked here, one conjunct each: pairAllowed
-- over the pairs, blockerCountsAllowedGiven over the creatures blocking each
-- attacker, and the bound over the declaration's SIZE. CR 509.1a's per-creature
-- ARITY is a fourth conjunct -- not a restriction, but a fact about the
-- declaration. This is also
-- the seam bestBlockDeclaration's search judges each leaf through, and it takes
-- a projected board and a hoisted `limit` because it is asked once per leaf.
blockDeclarationAllowed :: CombatRestriction.Counted -> Map.Map ObjectId.ObjectId CombatRestriction.Counted -> Map.Map ObjectId.ObjectId [CombatRestriction.Company] -> (ObjectId.ObjectId -> Maybe Natural.Type.Natural) -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> (ObjectId.ObjectId -> ObjectId.ObjectId -> Bool) -> Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId) -> GameState.GameState -> Bool
blockDeclarationAllowed limit most alone arity pcs able declaration gs =
  let blocks blocker = maybe False (not . Set.null) (Map.lookup blocker declaration)
   in -- CR 509.1b restriction-checks every creature against every creature it is
      -- declared against: a blocker may block a flier and a non-flier only if it could
      -- block each alone.
      Foldable.all (\(blocker, attackers) -> Foldable.all (able blocker) (Set.toList attackers)) (Map.toList declaration)
        -- withinLimit and not a bare comparison, so Palace Guard's unbounded arity is
        -- the same Nothing Silent Arbiter's absent bound already is.
        && Foldable.all (\(blocker, attackers) -> withinLimit (arity blocker) (Set.size attackers)) (Map.toList declaration)
        && blockerCountsAllowedGiven most pcs declaration gs
        -- Silent Arbiter's second sentence counts BLOCKING CREATURES, so an entry
        -- naming two attackers is still one creature. Empty entries are dropped.
        && CombatRestriction.admits limit (Map.keysSet (Map.filter (not . Set.null) declaration))
        -- CR 506.5: a creature that can't block without company (Mogg Flunkies,
        -- Okk, Orcish Conscripts) blocks only where each demand on it holds -- the
        -- set-shaped restriction aloneAllows is on the attacking side.
        && Foldable.all (\(blocker, demands) -> not (blocks blocker) || Foldable.all (CombatRestriction.companyHolds blocks) demands) (Map.toList alone)

-- How many of `requirements` this declaration obeys (CR 509.1c): a requirement
-- instance is obeyed exactly when the declaration has its blocker blocking its
-- attacker, or -- for a GROUP -- has some blocker blocking some attacker the
-- group names. Summing multiplicities rather than counting keys, because CR
-- 509.1c counts REQUIREMENTS and BlockRequirement.instances is a multiset.
requirementsMet :: Requirement.Instances (ObjectId.ObjectId, ObjectId.ObjectId) -> Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId) -> Natural.Type.Natural
requirementsMet requirements declaration = Requirement.met requirements (declaredPairs declaration)

-- A block declaration read as the atoms CR 509.1c counts requirements over: one
-- (blocker, attacker) pair per block it declares.
declaredPairs :: Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId) -> Set.Set (ObjectId.ObjectId, ObjectId.ObjectId)
declaredPairs declaration =
  Set.fromList
    ( do
        (blocker, attackers) <- Map.toList declaration
        attacker <- Set.toList attackers
        pure (blocker, attacker)
    )

-- CR 509.1c's maximization: a declaration obeying the most of `requirements`
-- that any declaration CR 509.1a lets the defending player write down obeys
-- without disobeying a restriction, the FIRST such in lexicographic order
-- (candidates in order, each blocking nothing before blocking something).
--
-- A bounded depth-first search rather than an enumeration. Each blocker's
-- options are the subsets, up to its arity, of the attackers it is REQUIRED to
-- block -- by a pair requirement or as a member of a GROUP -- plus the attackers
-- with menace that some blocker is required to block (CR 702.111b: the extra
-- blocker is what makes the required block legal). A
-- block of any other attacker adds no requirement obeyed and can be dropped
-- from a legal declaration without making it illegal -- dropping every block of
-- an unwanted menace attacker together, and a counted group names every
-- able block of its attacker, so none of its blocks is dropped. So the answer
-- lies in this smaller space, and the drop only moves a declaration earlier, so the first maximum is
-- unchanged. A partial declaration is abandoned once what it has obeyed plus
-- the most its remaining blockers could obey -- the largest values that fit
-- under CR 509.1b's blocker limit -- cannot exceed the best found, which is the
-- same "strictly better" test the fold applies, so no leaf that could replace
-- the best is skipped. Lure over N blockers visits O(N^2) nodes where the
-- enumeration built (attackers + 1)^N declarations.
--
-- Nothing caps it and nothing samples it: a cap would answer CR 509.1c's
-- maximum with a number that is not the maximum. The worst case is still
-- exponential -- an unbounded arity against wanted menace attackers -- but it
-- is now the worst case rather than every case.
--
-- `payable` is a further test of each leaf: declarableBlockers' CR 509.1f
-- payment and CR 509.1c legality, and the ceiling's budget. Dropping a block
-- never adds to CR 509.1d's total, so the drop argument keeps a payable leaf
-- payable.
--
-- `least` is a number of requirements a caller has no use for a declaration
-- without bettering: Map.empty comes back where none does.
bestBlockDeclaration :: Natural.Type.Natural -> Requirement.Instances (ObjectId.ObjectId, ObjectId.ObjectId) -> CombatRestriction.Counted -> Map.Map ObjectId.ObjectId CombatRestriction.Counted -> Map.Map ObjectId.ObjectId [CombatRestriction.Company] -> (ObjectId.ObjectId -> Maybe Natural.Type.Natural) -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> (ObjectId.ObjectId -> ObjectId.ObjectId -> Bool) -> (Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId) -> Bool) -> [ObjectId.ObjectId] -> [ObjectId.ObjectId] -> GameState.GameState -> Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId)
bestBlockDeclaration least requirements limit most alone arity pcs able payable candidates attackers gs =
  let weights = Requirement.pairs requirements
      -- Every pair some requirement names, a GROUP's members included: a block
      -- of one of those is what obeys the group, so the same options walk
      -- reaches it.
      named = Map.keys weights <> Foldable.concatMap Set.toList (Map.keys (Requirement.groups requirements) <> fmap snd (Map.keys (Requirement.counted requirements)))
      requiredOf = Map.fromListWith Set.union (fmap (Bifunctor.second Set.singleton) named)
      wanted = Set.fromList (fmap snd named)
      -- Phyrexian Colossus' "three or more" and Tromokratis' floor over the
      -- defending player's creatures are the same extra-blocker reason.
      menaced = Set.filter (\attacker -> maybe False CombatRestriction.wantsCompany (Map.lookup attacker most) || Projection.hasKeywordGiven pcs Keyword.Menace attacker gs) wanted
      -- Every attacker it is able to block, once some creature can't block
      -- without company (CR 506.5), or the whole block wants company (a
      -- declaration-wide "two or more"): the drop argument above fails there,
      -- since the block dropped may be the company a required block needs. The
      -- declaration-wide half is a regression fence: no file in data/cards/
      -- writes a floor without `attackers`.
      relevant blocker
        | not (Map.null alone) || CombatRestriction.wantsCompany limit = filter (able blocker) attackers
        | otherwise =
            let required = Map.findWithDefault Set.empty blocker requiredOf
             in filter (\attacker -> able blocker attacker && (Set.member attacker required || Set.member attacker menaced)) attackers
      valueOf blocker chosen = Foldable.sum (fmap (\attacker -> Map.findWithDefault 0 (blocker, attacker) weights) (Set.toList chosen))
      -- Blockers with some option beyond blocking nothing, with their options
      -- in choicesUpTo's order and the most each could obey alone.
      movers =
        filter
          (\(_, options, _) -> not (Foldable.null (drop 1 options)))
          ( fmap
              ( \blocker ->
                  let options = choicesUpTo (arity blocker) (relevant blocker)
                   in (blocker, options, Foldable.maximum (fmap (valueOf blocker) options))
              )
              candidates
          )
      -- Whether `attacker` already has as many blockers as its CR 509.1b
      -- per-attacker bound allows.
      full declaration attacker = case Map.lookup attacker most >>= CombatRestriction.most . CombatRestriction.everyBlocker of
        Nothing -> False
        Just n -> not (withinLimit (Just n) (Foldable.length (filter (Set.member attacker) (Map.elems declaration)) + 1))
      -- How many more blockers may block under `limit`.
      room used = case CombatRestriction.most (CombatRestriction.everyBlocker limit) of
        Nothing -> Nothing
        Just l -> Just (if l <= used then 0 else l - used)
      -- The most a completion of this node could obey. Every group not yet
      -- obeyed is counted in whole, which over-estimates rather than
      -- under-estimates -- a group is worth its weight once -- so the prune
      -- still skips no leaf that could replace the best. A counted group
      -- is added in whole until no further block could make it obeyed, since
      -- blocks are only ever added below this node.
      ceilingOf declaration met used remaining obeyed =
        let values = List.sortBy (flip compare) (fmap (\(_, _, v) -> v) remaining)
         in met
              + Foldable.sum (maybe values (\k -> take (Natural.toIntSaturating k) values) (room used))
              + Requirement.unobeyed requirements obeyed
              + Requirement.countedLive requirements (declaredPairs declaration)
      -- `met` tracks the monotone halves as blocks are pinned; the counted
      -- groups are scored at the leaf, where no further block can change one.
      -- The leaf is compared on its SCORE rather than on its ceiling, which
      -- still counts the groups it left unobeyed: no block of Gorm the Great would
      -- tie with two (the Gorm the Great scenarios).
      go best declaration met used remaining obeyed =
        if ceilingOf declaration met used remaining obeyed <= snd best
          then best
          else case remaining of
            [] ->
              let score = met + Requirement.countedMet requirements (declaredPairs declaration)
               in if score > snd best && blockDeclarationAllowed limit most alone arity pcs able declaration gs && payable declaration
                    then (declaration, score)
                    else best
            (blocker, options, _) : rest ->
              let try acc chosen
                    | Set.null chosen = go acc declaration met used rest obeyed
                    | room used == Just 0 = acc
                    -- A per-attacker bound already met stays exceeded at every
                    -- leaf below, so the branch is cut here.
                    | Foldable.any (full declaration) (Set.toList chosen) = acc
                    | otherwise =
                        -- A REGRESSION FENCE rather than a proved line: with
                        -- every group weighing one, neutralizing this gain
                        -- leaves the Combat subtree green, because `ceilingOf`
                        -- counts the same group in `unobeyed` for exactly as
                        -- long and the bound stays admissible. It is still the
                        -- score CR 509.1c asks for, and a board carrying a
                        -- group of weight two would read it.
                        let gained = Requirement.covering requirements obeyed (fmap (\attacker -> (blocker, attacker)) (Set.toList chosen))
                         in go
                              acc
                              (Map.insert blocker chosen declaration)
                              (met + valueOf blocker chosen + Foldable.sum (fmap snd gained))
                              (used + 1)
                              rest
                              (obeyed <> Set.fromList (fmap fst gained))
               in Foldable.foldl' try best options
   in fst (go (Map.empty, least) Map.empty 0 0 movers Set.empty)

-- Every subset of `attackers` of size at most `n`, the empty one first, or every
-- subset at all when `n` is Nothing. Declining to block is always among them,
-- which is the seed blockCeiling's fold relies on.
choicesUpTo :: Maybe Natural.Type.Natural -> [ObjectId.ObjectId] -> [Set.Set ObjectId.ObjectId]
choicesUpTo n attackers =
  let extend acc attacker =
        acc <> fmap (Set.insert attacker) (filter (\chosen -> withinLimit n (Set.size chosen + 1)) acc)
   in Foldable.foldl' extend [Set.empty] attackers

-- CR 509.1c's two halves, computed together because neither is usable alone: the
-- requirement instances in force, and a declaration obeying the maximum number of
-- them that could be obeyed without disobeying any restriction.
--
-- Map.empty when no requirement is in force, WITHOUT searching anything: the
-- maximum is zero and every declaration obeys zero, and the empty declaration is
-- within every bound. The attacking side is a flow rather than a search;
-- CR 509.1b's pairwise restrictions are why that argument does not carry over
-- here, so this side is bestBlockDeclaration's bounded search.
--
-- The search's Map.empty seed is always legal under restrictions alone, which is
-- what makes the answer total. blockCeilingGiven is the half legalBlockDeclaration
-- reaches, so the two share one grant walk and one whole-board projection.
--
-- The enumeration ranges over the blocks made FREELY, which is CR 509.1c's cost
-- clause: a player is never required to pay to block, so `best` is drawn from
-- the untaxed (blocker, attacker) pairs while `requirements` stays every instance
-- in force. attackCeilingGiven applies the same clause in the same place, and the
-- placement is the whole of the rule -- a taxed block is still legal, it is only
-- never one the defending player must reach for.
--
-- `paid` is the declaration being judged, attackCeilingGiven's: a blocker it has
-- blocking at a cost may make any block costing no more. Map.empty is the
-- maximum with nothing paid, and blockCeilingGiven shares one board's work
-- between declarations as that does.
blockCeiling :: Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId) -> PlayerId.PlayerId -> GameState.GameState -> (Requirement.Instances (ObjectId.ObjectId, ObjectId.ObjectId), Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId))
blockCeiling paid pid gs = blockCeilingGiven (Snapshot.whole gs) pid gs paid

blockCeilingGiven :: Snapshot.Snapshot -> PlayerId.PlayerId -> GameState.GameState -> Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId) -> (Requirement.Instances (ObjectId.ObjectId, ObjectId.ObjectId), Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId))
blockCeilingGiven board pid gs =
  let (candidates, attackers, pairwise, (limit, most, alone)) = blockScopeGiven board pid gs
      able blocker attacker = pairAllowedGiven board pairwise candidates attackers blocker attacker gs
      arity = blockArityGiven candidates gs
      -- CR 509.1 / Camouflage: each pile's creature able to block the attacker
      -- the pile was assigned to does so, read as one requirement per pair
      -- (docs/decisions/camouflages-piles-are-block-requirements.md).
      piled :: Map.Map (ObjectId.ObjectId, ObjectId.ObjectId) Natural.Type.Natural
      piled = case Combat.pileBlocks (TurnRegisters.combat (GameState.turn gs)) of
        Nothing -> Map.empty
        Just piles ->
          Map.fromList
            ( do
                (blocker, assigned) <- Map.toList piles
                attacker <- Set.toList assigned
                Monad.guard (able blocker attacker)
                pure ((blocker, attacker), 1)
            )
      printed = BlockRequirement.instances able candidates attackers gs
      requirements = printed {Requirement.pairs = Map.unionWith (+) piled (Requirement.pairs printed)}
      -- CR 509.1c's cost clause is a filter on the PAIRS the search may
      -- declare, never on the requirements: a block that costs something is
      -- never one the defending player must make, while the same creature's
      -- free blocks stay required (Hipparion).
      tolls = Map.fromList (fmap (\(blocker, attacker) -> ((blocker, attacker), BlockCost.costsOn blocker (Set.singleton attacker) gs)) ((,) <$> candidates <*> attackers))
      tollOf blocker blocked = case Set.toList blocked of
        [attacker] | Just toll <- Map.lookup (blocker, attacker) tolls -> toll
        _ -> BlockCost.costsOn blocker blocked gs
      search least freely budgeted = bestBlockDeclaration least requirements limit most alone arity (Snapshot.projected board) (\blocker attacker -> able blocker attacker && freely blocker (Set.singleton attacker)) budgeted candidates attackers gs
      unpaid = search 0 (\blocker blocked -> Foldable.null (tollOf blocker blocked)) (const True)
      -- What `paid` pays for each blocker is a budget over all it blocks (CR
      -- 509.1d), so the whole block is asked again at the leaf. The Palace
      -- Guard scenario with two Awesome Presences proves it.
      paying paid =
        let owed = Map.filter (not . Foldable.null) (Map.mapWithKey tollOf (Map.filter (not . Set.null) paid))
            within blocker blocked =
              let toll = tollOf blocker blocked
               in Foldable.null toll || Maybe.maybe False (tollWithin toll) (Map.lookup blocker owed)
            -- CR 118.3: nor is a block that can't be paid for one that could be
            -- made, attackCeilingGiven's reading.
            payable = if blockTollsPayable pid paid gs then \declaration -> blockTollsPayable pid declaration gs else const True
         in if Map.null owed then unpaid else search (requirementsMet requirements paid) within (\declaration -> Foldable.all (uncurry within) (Map.toList declaration) && payable declaration)
   in if Requirement.vacuous requirements then const (requirements, Map.empty) else (,) requirements . paying

-- CR 509.1c: whether `declaration` obeys as many requirements as any costing its
-- blockers no more, given blockCeilingGiven's answer for its board.
obeysBlockRequirements :: (Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId) -> (Requirement.Instances (ObjectId.ObjectId, ObjectId.ObjectId), Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId))) -> Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId) -> Bool
obeysBlockRequirements boundOf declaration =
  let (requirements, best) = boundOf declaration
   in requirementsMet requirements declaration >= requirementsMet requirements best

-- CR 509.1a-c: the candidates some legal declaration contains, in
-- blockScopeGiven's order -- the creatures CR 509.1's prompt offers, and with
-- none of them the only legal declaration is the empty one. couldAttack's
-- twin.
--
-- Each comes with the attackers it may block, in `attackers`' order: the pairs
-- CR 509.1b's pairwise restrictions allow and whose CR 509.1d cost alone its
-- controller can pay.
-- A sound filter, not a witness: menace, "can't block alone" and CR 509.1c's
-- requirements judge the whole declaration, so legalBlockDeclaration still does.
--
-- CR 509.1's preamble makes a declaration whose CR 509.1f payment can't be
-- made illegal, so a witness counts only when its CR 509.1d total is payable
-- (blockTollsPayable). A pair whose share alone its controller can't pay is
-- in none, and is dropped first. The ceiling's declaration is drawn from free
-- pairs, so it and it plus one affordable pair owe only that pair's share.
--
-- A candidate blocking in the ceiling's declaration is in one. Otherwise each
-- pair it may block is first added to that declaration, which obeys no fewer
-- requirements, so is legal when it breaks no restriction; failing that, the
-- pair is put to bestBlockDeclaration as a requirement heavier than every
-- other together, which reaches that weight plus CR 509.1c's maximum exactly
-- when a payable declaration containing the pair attains the maximum too
-- (menace, Mogg Flunkies, Archangel of Tithes).
declarableBlockers :: PlayerId.PlayerId -> GameState.GameState -> [(ObjectId.ObjectId, [ObjectId.ObjectId])]
declarableBlockers pid gs =
  let board = Snapshot.whole gs
      pcs = Snapshot.projected board
      (candidates, attackers, pairwise, (limit, most, alone)) = blockScopeGiven board pid gs
      able blocker attacker = pairAllowedGiven board pairwise candidates attackers blocker attacker gs
      arity = blockArityGiven candidates gs
      boundOf = blockCeilingGiven board pid gs
      (requirements, best) = boundOf Map.empty
      obeyed = requirementsMet requirements best
      obeys = obeysBlockRequirements boundOf
      payable declaration = blockTollsPayable pid declaration gs
      blocking blocker = maybe False (not . Set.null) (Map.lookup blocker best)
      -- The requirements are asked again, since a block added can un-obey an
      -- exactly-one group (Nacatl War-Pride). A regression fence: no board
      -- built yet leaves the creature in no other legal declaration.
      added blocker attacker =
        let declaration = Map.insert blocker (Set.singleton attacker) best
         in blockDeclarationAllowed limit most alone arity pcs able declaration gs && obeys declaration
      reached blocker attacker =
        let (heavier, boosted) = Requirement.boosted [(blocker, attacker)] requirements
            witness = bestBlockDeclaration (Natural.minusSaturating (heavier + obeyed) 1) boosted limit most alone arity pcs able (\declaration -> payable declaration && obeys declaration) candidates attackers gs
         in requirementsMet boosted witness >= heavier + obeyed
      affordable blocker attacker = payable (Map.singleton blocker (Set.singleton attacker))
      pairs blocker = filter (\attacker -> able blocker attacker && affordable blocker attacker) attackers
      declarable (blocker, blockable) = blocking blocker || Foldable.any (added blocker) blockable || Foldable.any (reached blocker) blockable
   in filter declarable (fmap (\blocker -> (blocker, pairs blocker)) candidates)

-- CR 509.1d: the total cost to block of `pid`'s side's declaration, one toll
-- per defending player over the creatures they control.
blockTolls :: PlayerId.PlayerId -> Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId) -> GameState.GameState -> [(PlayerId.PlayerId, [(ObjectId.ObjectId, Cost.Type.Cost Keyword.Keyword)])]
blockTolls pid declaration gs =
  fmap (\p -> (p, BlockCost.totalCost (Map.filterWithKey (\oid _ -> blockerOf pid oid gs == p) declaration) gs)) (sideOf pid gs)

-- CR 509.1f: can each defending player pay their share of blockTolls, the
-- blockers declared for a toll that asks (Hollow Warrior)?
blockTollsPayable :: PlayerId.PlayerId -> Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId) -> GameState.GameState -> Bool
blockTollsPayable pid declaration gs =
  let declared = recordDeclaredBlockers (Map.keysSet (Map.filter (not . Set.null) declaration)) gs
   in Foldable.all (\(payer, charges) -> tollPayable payer charges declared) (blockTolls pid declaration gs)

-- CR 509.1c over a declaration it rejects: the creatures among `declarable` it
-- leaves blocking nothing that a requirement on that creature alone says block
-- -- a `pairs` instance (Lure), or a group whose pairs share one blocker
-- (Razorgrass Screen). A group several creatures could obey ("must be blocked if
-- able") names no one creature, so names none. attackersLeftHome's twin, and
-- what the CR 734.1 note on the rewind names; Parun.CombatCostSpec's
-- DeclarationRetry cases are the proof.
blockersLeftOut :: Set.Set ObjectId.ObjectId -> (Requirement.Instances (ObjectId.ObjectId, ObjectId.ObjectId), Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId)) -> Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId) -> Set.Set ObjectId.ObjectId
blockersLeftOut declarable (required, best) chosen
  | requirementsMet required chosen >= requirementsMet required best = Set.empty
  | otherwise =
      let named = blockersNamed required
          blocking blocker = maybe False (not . Set.null) (Map.lookup blocker chosen)
       in Set.filter (\blocker -> not (blocking blocker) && Set.member blocker declarable) named

-- CR 509.1c before a declaration is made: the creatures a requirement on that
-- creature alone names (blockersLeftOut's reading) that block in EVERY
-- declaration obeying the maximum, so leaving one out is illegal whatever else
-- is declared. attackersRequired's twin: asked first of the free declarations
-- without it, then whether adding a free block it must make betters every other
-- (`compelled`: no bound or restriction reads it and no toll asks who blocks),
-- then of the payable legal ones, each obeying as many as the free maximum or
-- more.
-- Parun.WebQuestionSpec's Razorgrass Screen and Prized Unicorn warnings are the
-- proof.
blockersRequired :: PlayerId.PlayerId -> GameState.GameState -> Set.Set ObjectId.ObjectId
blockersRequired pid gs =
  let board = Snapshot.whole gs
      (candidates, attackers, pairwise, (limit, most, alone)) = blockScopeGiven board pid gs
      able blocker attacker = pairAllowedGiven board pairwise candidates attackers blocker attacker gs
      arity = blockArityGiven candidates gs
      boundOf = blockCeilingGiven board pid gs
      (requirements, best) = boundOf Map.empty
      attained = requirementsMet requirements best
      attains declaration = requirementsMet requirements declaration >= attained
      without least freely payable blocker = bestBlockDeclaration least requirements limit most alone arity (Snapshot.projected board) (\b a -> b /= blocker && able b a && freely b a) payable candidates attackers gs
      free b a = Foldable.null (Map.findWithDefault [] (b, a) tolls)
      legal declaration = blockTollsPayable pid declaration gs && obeysBlockRequirements boundOf declaration
      tolls = Map.fromList (fmap (\(b, a) -> ((b, a), BlockCost.costsOn b (Set.singleton a) gs)) ((,) <$> candidates <*> attackers))
      unread =
        Map.null (Requirement.counted requirements)
          && Map.null alone
          && limit == mempty
          && Foldable.all tollOnlyMana tolls
      -- A requirement on this creature alone that blocking `attacker` obeys.
      obeyedBy blocker attacker =
        Map.member (blocker, attacker) (Requirement.pairs requirements)
          || Foldable.any (\group -> Set.member (blocker, attacker) group && Foldable.all ((==) blocker . fst) group) (Map.keys (Requirement.groups requirements))
      compelled blocker =
        unread
          && Foldable.any
            (\attacker -> able blocker attacker && obeyedBy blocker attacker && Foldable.null (Map.findWithDefault [] (blocker, attacker) tolls) && Map.notMember attacker most && not (Projection.hasKeyword Keyword.Menace attacker gs))
            attackers
      staysOut blocker =
        attains (without 0 free (const True) blocker)
          || not (compelled blocker)
            && attains (without (Natural.minusSaturating attained 1) (\_ _ -> True) legal blocker)
   in Set.filter (not . staysOut) (Set.intersection (blockersNamed requirements) (Set.fromList candidates))

-- The blockers a requirement on that creature alone says block: a `pairs`
-- instance (Lure), or a group whose pairs share one blocker (Razorgrass
-- Screen). A group several creatures could obey names none.
blockersNamed :: Requirement.Instances (ObjectId.ObjectId, ObjectId.ObjectId) -> Set.Set ObjectId.ObjectId
blockersNamed required =
  let alone group = case Set.toList (Set.map fst group) of
        [blocker] -> Set.singleton blocker
        _ -> Set.empty
   in Set.unions (Set.map fst (Map.keysSet (Requirement.pairs required)) : fmap alone (Map.keys (Requirement.groups required) <> fmap snd (Map.keys (Requirement.counted required))))

-- CR 509.1: is this declaration one the defending player may make? Both checks
-- the rule asks for, in the order it asks them: CR 509.1b's restrictions, then CR
-- 509.1c's requirements -- a MAXIMIZATION rather than a check, which is what makes
-- declaring no blockers at all illegal while a Lure is on the battlefield.
--
-- CR 509.1c's cost clause rides the ceiling rather than this function: a
-- declaration that costs mana is one the maximization never demands, and is held
-- to what its cost could have bought. CR 509.1d-509.1f's determination and payment are declareBlockers'.
legalBlockDeclaration :: PlayerId.PlayerId -> Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId) -> GameState.GameState -> Bool
legalBlockDeclaration pid declaration gs =
  let board = Snapshot.whole gs
      -- pairAllowedGiven refuses a pair whose attacker is not on `attackers`,
      -- which is CR 802.4a's restriction.
      (candidates, attackers, pairwise, (limit, most, alone)) = blockScopeGiven board pid gs
      able blocker attacker = pairAllowedGiven board pairwise candidates attackers blocker attacker gs
      arity = blockArityGiven candidates gs
   in blockDeclarationAllowed limit most alone arity (Snapshot.projected board) able declaration gs
        && obeysBlockRequirements (blockCeilingGiven board pid gs) declaration

-- The pairs of this declaration CR 509.1b's pairwise restrictions forbid, or
-- CR 509.1a's own conditions do: blockDeclarationAllowed's first conjunct, kept
-- apart so a refusal can name the attacker.
forbiddenBlocks :: PlayerId.PlayerId -> Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId) -> GameState.GameState -> [(ObjectId.ObjectId, ObjectId.ObjectId)]
forbiddenBlocks pid declaration gs =
  let board = Snapshot.whole gs
      (candidates, attackers, pairwise, _) = blockScopeGiven board pid gs
   in filter (\(blocker, attacker) -> not (pairAllowedGiven board pairwise candidates attackers blocker attacker gs)) (Set.toList (declaredPairs declaration))

-- CR 509.1 / 805.10d: what a block declaration by `pid`'s side is judged over --
-- its candidate blockers, the attackers they may block, CR 509.1b's barred pairs
-- with CR 702.9b's and CR 702.28b's waived ones, and its bounds, on the whole declaration and
-- per attacker. One defending player's own under CR 802.4a / 802.4b, judged
-- ignoring any creature attacking anyone else; under the shared team turns
-- option the defending team's one combined block, whose creatures may block a
-- creature attacking any of its players.
--
-- Each player's bound is read at their own seat, the defending player CR 509.1a
-- names, and the tightest among them binds the whole block, except that a bound on
-- one player counts only their own creatures (playerBlockLimit); a pairwise gate is
-- read at the attacker's defending player instead (`barredBlocks`), and a
-- per-attacker bound at the seat that attacker is attacking.
-- One walk for the whole search: CR 509.1b's pairwise restrictions are decided
-- once here and read by every pair the caller judges.
blockScopeGiven :: Snapshot.Snapshot -> PlayerId.PlayerId -> GameState.GameState -> ([ObjectId.ObjectId], [ObjectId.ObjectId], (Set.Set (ObjectId.ObjectId, ObjectId.ObjectId), Set.Set (ObjectId.ObjectId, ObjectId.ObjectId), Map.Map (ObjectId.ObjectId, ObjectId.ObjectId) (Set.Set BlockRole.BlockRole), Map.Map (ObjectId.ObjectId, ObjectId.ObjectId) (Set.Set (Maybe (Filter.Type.Filter Keyword.Keyword)))), (CombatRestriction.Counted, Map.Map ObjectId.ObjectId CombatRestriction.Counted, Map.Map ObjectId.ObjectId [CombatRestriction.Company]))
blockScopeGiven board pid gs =
  let side = sideOf pid gs
      attackers = Foldable.concatMap (\x -> attackersOn x gs) side
      seats = fmap (\p -> (p, legalBlockersGiven board p gs)) side
      -- CR 509.1 / Camouflage: a creature blocks only an attacker one of its
      -- piles was assigned to (Combat.pileBlocks).
      unpiled = case Combat.pileBlocks (TurnRegisters.combat (GameState.turn gs)) of
        Nothing -> Set.empty
        Just piles ->
          Set.fromList
            ( do
                blocker <- Foldable.concatMap snd seats
                attacker <- attackers
                Monad.guard (not (Set.member attacker (Map.findWithDefault Set.empty blocker piles)))
                pure (blocker, attacker)
            )
      barred = Set.union unpiled (CombatRestriction.barredBlocks reaching candidates attackers gs)
      limit =
        foldMap (\p -> CombatRestriction.blockLimit (Just p) gs) side
          <> foldMap (\(p, theirs) -> CombatRestriction.playerBlockLimit (if side == [p] then Nothing else Just (Set.fromList theirs)) p gs) seats
      most = Map.unionsWith (<>) (fmap (\p -> CombatRestriction.blockedLimits (Just p) (attackersOn p gs) gs) side)
      candidates = Foldable.concatMap snd seats
      -- CR 506.5 read at each blocker's own seat, `limit`'s reading, with the
      -- company drawn from the whole side's block.
      alone = Map.unionsWith (<>) (fmap (\(p, theirs) -> CombatRestriction.cantBlockAlone (Just p) theirs candidates gs) seats)
      reaching = RulePermission.blockWaived RuleWaiver.FlyingEvasion candidates attackers gs
      unshadowed = RulePermission.blockWaivedBy shadowWaived candidates attackers gs
      unwalked = RulePermission.blockWaivedBy landwalkWaived candidates attackers gs
   in (candidates, attackers, (barred, reaching, unshadowed, unwalked), (limit, most, alone))

-- CR 509.1a: how many attacking creatures each of `candidates` may be declared
-- blocking -- the rule's one, plus whatever Parun.Engine.BlockPermission adds, and
-- Nothing for a card's "any number of creatures" (Palace Guard).
blockArityGiven :: [ObjectId.ObjectId] -> GameState.GameState -> ObjectId.ObjectId -> Maybe Natural.Type.Natural
blockArityGiven candidates gs =
  let extra = BlockPermission.additionalBlocks candidates gs
   in \blocker -> fmap (1 +) (Map.findWithDefault (Just 0) blocker extra)

-- A declaration that is always legal: one attaining CR 509.1c's maximum, which
-- with no requirement in force is the empty one (declining to block). CR 509.1's
-- preamble asks for a fresh declaration instead, so this is reached only when an
-- interpreter REPEATS a declaration that was already rewound.
forcedBlockDeclaration :: PlayerId.PlayerId -> GameState.GameState -> Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId)
forcedBlockDeclaration pid gs = snd (blockCeiling Map.empty pid gs)

-- Who is CURRENTLY blocking this attacker -- not whether it is blocked. The two
-- come apart, so a reader that wants blocked-ness asks isBlocked rather than
-- testing this for emptiness.
blockersOf :: ObjectId.ObjectId -> GameState.GameState -> Set.Set ObjectId.ObjectId
blockersOf oid gs = Map.findWithDefault Set.empty oid (Combat.blockers (TurnRegisters.combat (GameState.turn gs)))

-- CR 509.1h: an attacking creature with one or more blockers declared for it
-- becomes blocked, and remains blocked even if all of them are removed from
-- combat.
--
-- So blocked-ness is a STATUS conferred once, and the map's KEY is that status.
-- The SET behind it is CR 510.1c's separate question of who is currently blocking,
-- and it can empty out while the key stays -- a regenerated blocker (CR 701.19a)
-- is deleted from it. Testing the set for emptiness instead let a creature blocked
-- by a regenerated Drudge Skeletons become unblocked.
isBlocked :: ObjectId.ObjectId -> GameState.GameState -> Bool
isBlocked oid gs = Map.member oid (Combat.blockers (TurnRegisters.combat (GameState.turn gs)))

-- Combat.blockedBy's write, beside every write that adds a creature to an
-- attacker's blockers (CR 509.1h). A union, so handing it the whole new
-- `blockers` map is the same as handing it the arrivals.
noteBlockedBy :: Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId) -> Combat.Combat -> Combat.Combat
noteBlockedBy added c = c {Combat.blockedBy = Map.unionWith Set.union (Map.filter (not . Set.null) added) (Combat.blockedBy c)}

-- CR 509.1h's escape clause performed: an effect SAYS an attacking creature
-- becomes blocked (Effect.BecomesBlocked, Curtain of Light). An EMPTY set behind
-- the key, which is the rule rather than a placeholder: a creature blocked this
-- way is blocked by nothing, so CR 510.1c gives it no combat damage to assign and
-- nothing to take.
--
-- Two guards, both CR 509.1h's own words: only an ATTACKING creature has the
-- status to change, and one already blocked is untouched (CR 509.3c). Both are
-- regression fences -- neutralizing either leaves the suite green.
--
-- The event is declareBlockers' AttackerBlocked, CR 509.3c firing the same trigger
-- on the effect as on the declaration. NOT BecameBlocking: no creature became a
-- blocking creature here, and rule 509.3d's last sentence says so in as many
-- words ("It won't trigger if the creature becomes blocked by an effect rather
-- than a creature").
becomeBlocked :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
becomeBlocked oid gs =
  -- CR 702.22i: the whole band becomes blocked, as one event group (CR 603.2c).
  -- data/scenarios/card-trigger/neyith-of-the-dire-hunt-draws-once-for-a-band-an-effect-blocks.json
  -- proves it.
  Event.simultaneouslyPure (\g -> Foldable.foldl' (flip becomeBlockedAlone) g (oid : Set.toList (Game.bandmatesOf oid (TurnRegisters.combat (GameState.turn gs))))) gs

-- becomeBlocked for one creature, its band aside.
becomeBlockedAlone :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
becomeBlockedAlone oid gs =
  let c = TurnRegisters.combat (GameState.turn gs)
   in if not (Map.member oid (Combat.attackers c)) || isBlocked oid gs
        then gs
        else
          let blocked =
                gs
                  { GameState.turn =
                      (GameState.turn gs)
                        { TurnRegisters.combat = c {Combat.blockers = Map.insert oid Set.empty (Combat.blockers c)}
                        }
                  }
           in -- The status is conferred either way: with no defending player
              -- there is nobody for a CR 509.3c trigger to bind, and CR 509.1h
              -- still says the creature is blocked.
              case Defender.playerOfAttackerOrFirst Projection.viewWithLastKnownAnywhere oid gs of
                Nothing -> blocked
                -- Blocked by NO creature, which is this road's whole point:
                -- CR 509.3e's count triggers ask how many creatures block it,
                -- and the answer here is none.
                Just defending -> Event.recordEvent (GameEvent.AttackerBlocked (AttackerBlocked.MkAttackerBlocked oid defending Set.empty)) blocked

-- CR 509.3a's and CR 509.3b's THIRD road onto the blocking side, the one neither
-- CR 509.1a's declaration nor CR 509.4's entry covers: an effect makes creatures
-- already on the battlefield, and already in combat, block the other of two
-- attacking creatures (General Jarkeld).
--
-- The GATE is CR 509.1b asked of the reassignment, in General Jarkeld's printed
-- words -- "if each of those creatures could be blocked by all creatures that
-- the other is blocked by" -- and it is all or nothing: the "if" governs the
-- whole sentence, so a pair that fails it moves nobody. pairAllowed is the same
-- predicate CR 509.1b's own check asks per pair, and per pair is what the
-- printed words ask: "all creatures that the other is blocked by", one creature
-- at a time. Rule 509.1b's SET-shaped restrictions (menace, CR 702.111b;
-- Charging Rhino) are asked too, over each target's blockers after the switch
-- (docs/decisions/what-a-creature-an-effect-makes-block-may-block.md).
--
-- The DEPARTED attacker keeps its key, which is CR 509.1h: a creature remains
-- blocked even when every creature blocking it is gone, and CR 510.1c then
-- leaves it nothing to assign. Deleting the key would make it unblocked and
-- send its damage at the player.
--
-- BecameBlocking under BlockProducer.ByEffect is the whole record on the
-- blocking side, carrying the attacker's blockers after the switch beside the
-- ones before it: CR 509.3e's forms read the crossing off that pair.
-- No GameEvent.BlocksDeclared beside it, and that is CR 509.3a's own guard
-- rather than a shortfall: "only if it wasn't a blocking creature at that time",
-- and every creature this moves was blocking one of the pair.
--
-- data/scenarios/combat-cost/cr-509-3a-the-pride-guardian-moved-onto-the-other-attacker-does-not-block-again.json is the proof.
--
-- CR 702.22h spreads each arrival across its new attacker's band, outside the
-- gate: the printed words ask CR 509.1b of the two targets only. A blocker
-- leaving one member stays on that member's bandmates, since nothing removes it.
-- data/scenarios/combat-cost/cr-702-22h-a-blocker-switched-onto-a-band-blocks-every-member.json
-- is the proof.
switchBlockers :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
switchBlockers first second gs =
  let c = TurnRegisters.combat (GameState.turn gs)
      onFirst = blockersOf first gs
      onSecond = blockersOf second gs
      candidates = Set.toList (Set.union onFirst onSecond)
      -- canBlock is the blocker's own half, exchangeBlocks' reading:
      -- data/scenarios/combat-cost/cr-509-1b-a-blocker-that-can-t-block-any-more-is-not-switched.json
      -- proves it.
      couldBlock blocker attacker =
        maybe False (\pid -> canBlock pid blocker gs) (Projection.controllerOf blocker gs)
          && pairAllowed candidates [first, second] blocker attacker gs
      board = Snapshot.whole gs
      most =
        Map.unionsWith
          (<>)
          ( do
              attacker <- [first, second]
              Just defending <- [Defender.playerOfAttacker Projection.viewWithLastKnownAnywhere attacker gs]
              pure (CombatRestriction.blockedLimits (Just defending) [attacker] gs)
          )
      -- blocker -> attackers over the two targets after the switch, the shape
      -- blockerCountsAllowedGiven counts.
      after =
        Map.fromListWith
          Set.union
          ( do
              a <- [first, second]
              b <- Set.toList (Map.findWithDefault Set.empty a switchedOnly)
              pure (b, Set.singleton a)
          )
      allowed =
        Foldable.all (\b -> couldBlock b first) (Set.toList onSecond)
          && Foldable.all (\b -> couldBlock b second) (Set.toList onFirst)
          && blockerCountsAllowedGiven most (Snapshot.projected board) after gs
      -- "each creature that's blocking exactly one of those attacking
      -- creatures": one blocking BOTH is blocking the other already and stays
      -- where it is, which is also CR 509.3b's "only if it wasn't already
      -- blocking that attacking creature at that time".
      fromFirst = Set.difference onFirst onSecond
      fromSecond = Set.difference onSecond onFirst
      -- Written back rather than adjusted, so an attacker with no entry at all
      -- gains one when it receives a blocker; and left alone where it neither
      -- had a key nor takes one, since the KEY is CR 509.1h's status.
      assign oid new m = if Set.null new && not (Map.member oid m) then m else Map.insert oid new m
      switchedOnly =
        assign
          first
          (Set.union (Set.intersection onFirst onSecond) fromSecond)
          (assign second (Set.union (Set.intersection onFirst onSecond) fromFirst) (Combat.blockers c))
      direct = fmap (\b -> (b, second)) (Set.toList fromFirst) <> fmap (\b -> (b, first)) (Set.toList fromSecond)
      -- CR 702.22h, less a bandmate the blocker already blocks (CR 509.3b).
      spread =
        do
          (b, attacker) <- direct
          mate <- Set.toList (Game.bandmatesOf attacker c)
          Monad.guard (not (Set.member b (blockersOf mate gs)))
          pure (b, mate)
      arrivals = direct <> spread
      moved = Foldable.foldl' (\m (b, attacker) -> Map.insertWith Set.union attacker (Set.singleton b) m) switchedOnly spread
   in if first == second
        || not (Map.member first (Combat.attackers c))
        || not (Map.member second (Combat.attackers c))
        || not allowed
        || Foldable.null arrivals
        then gs
        else
          let switched =
                gs
                  { GameState.turn =
                      (GameState.turn gs)
                        { TurnRegisters.combat = noteBlockedBy moved (c {Combat.blockers = moved})
                        }
                  }
              -- CR 509.3c's "only if the attacking creature was an unblocked
              -- creature at that time". A REGRESSION FENCE rather than proved
              -- behaviour: General Jarkeld targets blocked attacking creatures,
              -- so on every board the pool can build both of the pair are
              -- already blocked and this records nothing.
              becameBlocked = filter (\oid -> not (isBlocked oid gs)) (ListUtils.nubOrd (fmap snd arrivals))
              blocked h oid = case Defender.playerOfAttacker Projection.viewWithLastKnownAnywhere oid gs of
                Nothing -> h
                Just defending -> Event.recordEvent (GameEvent.AttackerBlocked (AttackerBlocked.MkAttackerBlocked oid defending (Map.findWithDefault Set.empty oid moved))) h
           in -- CR 608.2f: one action, so every arrival reads the board as it
              -- stood BEFORE the switch -- the same reason declareBlockers reads
              -- its flag and its set off the pre-declaration state.
              Foldable.foldl' blocked (recordEffectBlocks gs moved arrivals switched) becameBlocked

-- CR 509.3a's effect road, the one that makes a creature block ANEW: two
-- blocking creatures are removed from combat, and then each blocks all the
-- creatures the other was blocking (Sorrow's Path). Having left combat first,
-- neither is a blocking creature when it blocks again, so rule 509.3a's "only
-- if it wasn't a blocking creature at that time" is met and both of CR 509.1i's
-- grouped events are recorded -- which is how rule 509.3e's blocker-side forms
-- see a creature that now blocks a different number, or a different quality,
-- of attackers. the Jarkeld scenarios in data/scenarios/combat-cost are the proof.
--
-- The GATE is the printed "if each of those creatures could block all creatures
-- that the other is blocking", all or nothing: CR 509.1b's pairwise
-- restrictions (pairAllowed), the creature's CR 509.1a arity, and canBlock's
-- per-creature questions: CR 509.1a's "must be untapped" and CR 509.1b's
-- restrictions on the creature itself (Blind-Spot Giant), which CR 506.4a
-- leaves standing in combat once they bite. Only attackers
-- still attacking count, so one whose attackers have all left combat hands the
-- other nothing and it is removed from combat to block nothing. CR 509.1b's
-- set-shaped restrictions (blockerCountsAllowedGiven) are not asked: an
-- exchange leaves every attacker's blocker count as it was.
--
-- The attackers keep their keys throughout, which is CR 509.1h: they never
-- stopped being blocked, so no GameEvent.AttackerBlocked is recorded.
exchangeBlocks :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
exchangeBlocks first second gs =
  let c = TurnRegisters.combat (GameState.turn gs)
      attacking = Map.keys (Combat.attackers c)
      blocking blocker = Set.fromList (filter (\attacker -> Set.member blocker (blockersOf attacker gs)) attacking)
      onFirst = blocking first
      onSecond = blocking second
      arity = blockArityGiven [first, second] gs
      couldBlock blocker attackers =
        Set.null attackers
          || ( maybe False (\pid -> canBlock pid blocker gs) (Projection.controllerOf blocker gs)
                 && withinLimit (arity blocker) (Set.size attackers)
                 && Foldable.all (\attacker -> pairAllowed [first, second] attacking blocker attacker gs) (Set.toList attackers)
             )
      -- The one fold, so a target Sorrow's Path admits is one this gate does.
      isBlocker oid = Game.isBlocking oid gs
      removed = Game.removeFromCombat second (Game.removeFromCombat first gs)
      pairs = fmap (\attacker -> (first, attacker)) (Set.toList onSecond) <> fmap (\attacker -> (second, attacker)) (Set.toList onFirst)
      add m (blocker, attacker) = Map.insertWith Set.union attacker (Set.singleton blocker) m
      rc = TurnRegisters.combat (GameState.turn removed)
      moved = Foldable.foldl' add (Combat.blockers rc) pairs
      controllerOf oid = Projection.controllerOf oid gs
      joined = Map.union (Map.fromList (Maybe.mapMaybe (\(b, _) -> fmap (\p -> (b, p)) (controllerOf b)) pairs)) (Combat.joinedUnder rc)
      exchanged =
        removed
          { GameState.turn =
              (GameState.turn removed)
                { TurnRegisters.combat = noteBlockedBy moved (rc {Combat.blockers = moved, Combat.joinedUnder = joined})
                }
          }
      blocks h (blocker, attackers) =
        if Set.null attackers
          then h
          else Event.recordEvent (GameEvent.BlocksDeclared (BlocksDeclared.MkBlocksDeclared blocker attackers)) h
   in if first == second
        || not (isBlocker first)
        || not (isBlocker second)
        || not (couldBlock first onSecond && couldBlock second onFirst)
        then gs
        else -- CR 608.2f: one action, so every pair reads the board as it
        -- stood BEFORE the exchange, for switchBlockers' reason, and the two
        -- creatures block as one event group
        -- (docs/decisions/whether-tide-of-war-triggers-again-when-an-effect-makes-creatures-block.md).
          Event.simultaneouslyPure (\g -> Foldable.foldl' blocks (recordEffectBlocks gs moved pairs g) [(first, onSecond), (second, onFirst)]) exchanged

-- CR 509.3b / 509.3d: the BecameBlocking each (blocker, attacker) pair an
-- effect's block makes records, under BlockProducer.ByEffect, read against the
-- board as it stood before the block (`before`) and the attackers' blockers
-- after it (`after`). switchBlockers, exchangeBlocks and blockAttacker share it.
recordEffectBlocks :: GameState.GameState -> Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId) -> [(ObjectId.ObjectId, ObjectId.ObjectId)] -> GameState.GameState -> GameState.GameState
recordEffectBlocks before after pairs gs =
  let record h (blocker, attacker) =
        recordBecameBlocking
          (BecameBlocking.MkBecameBlocking blocker attacker (BlockProducer.ByEffect (Map.findWithDefault Set.empty attacker after)) (isBlocked attacker before) (blockersOf attacker before))
          blocker
          attacker
          h
   in Foldable.foldl' record gs pairs

-- CR 509.3f: records a BecameBlocking, stamping the blocker and the attacker as
-- they stand on the board it is recorded on. Both are on the battlefield on
-- every road, so the snapshots always exist; AttackerDeclared's posture skips
-- the event where one would not.
recordBecameBlocking :: (ObjectSnapshot.ObjectSnapshot -> ObjectSnapshot.ObjectSnapshot -> BecameBlocking.BecameBlocking) -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
recordBecameBlocking build blocker attacker gs =
  maybe gs (\event -> Event.recordEvent event gs) (becameBlocking build blocker attacker gs)

-- recordBecameBlocking's event, unrecorded.
becameBlocking :: (ObjectSnapshot.ObjectSnapshot -> ObjectSnapshot.ObjectSnapshot -> BecameBlocking.BecameBlocking) -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Maybe GameEvent.GameEvent
becameBlocking build blocker attacker gs =
  GameEvent.BecameBlocking <$> (build <$> Projection.objectSnapshot blocker gs <*> Projection.objectSnapshot attacker gs)

-- CR 506.4 with CR 509.1h's unblocking (False Orders): remove the creature from
-- combat, and each attacker it was blocking that had become blocked by only it
-- this combat (Combat.blockedBy) becomes unblocked, losing its key. "This
-- combat" includes blockers since gone (Balduvian Warlord's 2006-07-15 ruling).
--
-- No GameEvent.AttackerUnblocked: that ruling keeps "attacks and isn't blocked"
-- from triggering (CR 509.3g), and the event is the declaration's alone.
removeUnblocking :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
removeUnblocking oid gs =
  let c = TurnRegisters.combat (GameState.turn gs)
      sole attacker current = Set.member oid current && Map.lookup attacker (Combat.blockedBy c) == Just (Set.singleton oid)
      freed = Map.keys (Map.filterWithKey sole (Combat.blockers c))
      removed = Game.removeFromCombat oid gs
      rc = TurnRegisters.combat (GameState.turn removed)
   in removed
        { GameState.turn =
            (GameState.turn removed)
              { TurnRegisters.combat = rc {Combat.blockers = Foldable.foldl' (flip Map.delete) (Combat.blockers rc) freed}
              }
        }

-- CR 509.3a's effect road for ONE creature (False Orders): it blocks an
-- attacking creature `chooser` picks. The candidates are the attackers it could
-- block (docs/decisions/what-a-creature-an-effect-makes-block-may-block.md):
-- canBlock and pairAllowed, Sorrow's Path's gate, plus the per-attacker counts
-- of blockerCountsAllowedGiven, over attackers attacking its controller, a
-- planeswalker they control or a battle they protect (CR 509.1a), less any it
-- already blocks (CR 509.3b). Through Game.chooseAmong, so elided at one
-- candidate and a no-op at none.
--
-- Its events are exchangeBlocks': BecameBlocking per pair, BlocksDeclared when
-- it was not a blocking creature (CR 509.3a), and AttackerBlocked for an
-- attacker that was unblocked (CR 509.3c, Balduvian Warlord's 2006-07-15
-- ruling). CR 702.22h spreads the block across the attacker's band. One block,
-- so one event group (CR 603.2c):
-- data/scenarios/card-trigger/neyith-of-the-dire-hunt-draws-once-for-a-band-a-creature-is-made-to-block.json
-- proves it.
blockAttacker :: PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
blockAttacker chooser oid = do
  gs <- State.get
  let c = TurnRegisters.combat (GameState.turn gs)
      attacking = Map.keys (Combat.attackers c)
      targetsOf attacker = filter (\a -> not (Set.member oid (blockersOf a gs))) (attacker : Set.toList (Game.bandmatesOf attacker c))
      board = Snapshot.whole gs
      -- CR 509.1b's set-shaped restrictions on each attacker it would block,
      -- over that attacker's blockers once it joins them (menace, Charging
      -- Rhino): blockerCountsAllowedGiven, keyed blocker -> attackers.
      countsAllowed most attacker =
        let joined =
              Map.fromListWith
                Set.union
                ( do
                    a <- targetsOf attacker
                    b <- oid : Set.toList (blockersOf a gs)
                    pure (b, Set.singleton a)
                )
         in blockerCountsAllowedGiven most (Snapshot.projected board) joined gs
      blockable controller most attacker =
        not (Set.member oid (blockersOf attacker gs))
          && Defender.playerOfAttacker Projection.viewWithLastKnownAnywhere attacker gs == Just controller
          && pairAllowed [oid] attacking oid attacker gs
          && countsAllowed most attacker
  case Projection.controllerOf oid gs of
    Just controller
      | canBlock controller oid gs -> do
          let (_, _, _, (_, most, _)) = blockScopeGiven board controller gs
          mAttacker <- Game.chooseAmong (\decider who pool -> Prompt.ChoosePermanent decider who oid pool Seq.empty Nothing) chooser (filter (blockable controller most) attacking)
          Foldable.for_ mAttacker $ \attacker -> do
            let targets = targetsOf attacker
                pairs = fmap (\a -> (oid, a)) targets
                moved = Foldable.foldl' (\m a -> Map.insertWith Set.union a (Set.singleton oid) m) (Combat.blockers c) targets
                wasBlocking = Game.isBlocking oid gs || Set.member oid (Combat.blockingNothing c)
                blocked =
                  gs
                    { GameState.turn =
                        (GameState.turn gs)
                          { TurnRegisters.combat =
                              noteBlockedBy
                                moved
                                c
                                  { Combat.blockers = moved,
                                    Combat.blockingNothing = Set.delete oid (Combat.blockingNothing c),
                                    Combat.joinedUnder = Map.insert oid controller (Combat.joinedUnder c)
                                  }
                          }
                    }
                declared h = if wasBlocking then h else Event.recordEvent (GameEvent.BlocksDeclared (BlocksDeclared.MkBlocksDeclared oid (Set.fromList targets))) h
                becameBlocked h a =
                  if isBlocked a gs
                    then h
                    else case Defender.playerOfAttacker Projection.viewWithLastKnownAnywhere a gs of
                      Nothing -> h
                      Just defending -> Event.recordEvent (GameEvent.AttackerBlocked (AttackerBlocked.MkAttackerBlocked a defending (Map.findWithDefault Set.empty a moved))) h
            State.put (Event.simultaneouslyPure (\g -> Foldable.foldl' becameBlocked (declared (recordEffectBlocks gs moved pairs g)) targets) blocked)
    _ -> pure ()

-- Every creature currently IN combat: the attackers, plus every blocking
-- creature, Combat.blockingNothing's included (CR 509.1g). Not the keys of
-- Combat.joinedUnder, which can outlive the record it was taken for.
-- data/scenarios/combat/cr-510-4-white-knight-blocking-nothing-still-makes-a-first-strike-step.json
-- proves that inclusion.
combatants :: Combat.Combat -> Set.Set ObjectId.ObjectId
combatants c = Set.unions [Map.keysSet (Combat.attackers c), Combat.blockingNothing c, Set.unions (Map.elems (Combat.blockers c))]

-- CR 506.4's two clauses whose trigger is DERIVED state -- a combatant's
-- controller changing, and an attacking or blocking creature stopping being a
-- creature -- which is why this is a sampler and not a hook. settleForPriority
-- runs it at every priority grant (CR 117.5), and Resolve.Common.observeAction after
-- each action, before the board its events left is filed (CR 603.10).
--
-- It only ever REMOVES, which is what makes the sampling sound: putting a creature
-- BACK would invent a CR 506.4 the rules do not have.
--
-- Battlefield-scoped, so this stays these two clauses: an object that has LEFT the
-- battlefield is a separate clause of CR 506.4, in Parun.Engine.Departure and
-- Parun.Engine.Damage. Creatures only, which is what `combatants` gathers -- CR
-- 506.4d falls out of that split (data/scenarios/planeswalker-combat/cr-506-4d-*
-- is the proof), and the phases-out clause is Parun.Engine.Phasing.phaseOut's. CR
-- 506.4e, an attacked permanent that is both a planeswalker and a battle, is about
-- the ATTACKED object and so belongs to noteAttackingNothing below rather than to
-- this creature-scoped fold.
--
-- The becomes-a-battle clause IS here, and it is sampled like the other two: a
-- combatant that IS a battle became one, since CR 508.1a and CR 509.1a keep a
-- battle out of both declarations and CR 506.3f out of both
-- put-onto-the-battlefield roads.
--
-- The ATTACKED planeswalker or battle is noteAttackingNothing's, below, run on
-- the state this fold leaves behind.
--
-- The gather is NOT shared with Sba.performStateBasedActions' earlier one: a
-- state-based action can change the board between the two.
removeChanged :: GameState.GameState -> GameState.GameState
removeChanged gs =
  let c = TurnRegisters.combat (GameState.turn gs)
      inCombat = combatants c
      grants = Projection.controlGrants gs
      cands = Projection.gather gs
      controlChanged oid = case Map.lookup oid (Combat.joinedUnder c) of
        Nothing -> False
        Just who -> Projection.controllerOfGiven grants oid gs /= Just who
      stoppedBeingCreature oid = not (Projection.isCreatureFrom cands oid gs)
      -- CR 506.4's becomes-a-battle clause, against the same gather.
      becameBattle oid = Projection.isBattleFrom cands oid gs
      onBattlefield oid = Set.member oid (GameState.battlefield gs)
      changed oid = controlChanged oid || stoppedBeingCreature oid || becameBattle oid
      leaving = filter (\oid -> onBattlefield oid && changed oid) (Set.toList inCombat)
   in if Set.null inCombat
        then gs
        else noteAttackingNothing (Foldable.foldl' (flip Game.removeFromCombat) gs leaving)

-- CR 506.4's clauses about the ATTACKED planeswalker or battle, recorded rather
-- than re-derived -- Parun.Types.Combat's attackingNothing field is the record and
-- says why.
--
-- The condition is targetStillAttacked itself, so the sample and the live read
-- cannot disagree: what the record adds is that the answer
-- STICKS. Rule 506.4 lists events, so a controller who changes and changes back
-- inside one combat leaves the permanent removed, and every derivation from the
-- current board puts it back (Parun.CombatEffectSpec's two-Graft pair is the
-- board).
--
-- Only ever adds, for removeChanged's own reason: taking an id back out would
-- invent a CR 506.4 the rules do not have. A creature put onto the battlefield
-- attacking that same planeswalker (CR 508.4) needs no such removal -- the record
-- is keyed by the ATTACKER, so the arriving creature is simply not in it, and CR
-- 506.4c leaves the earlier attacker attacking nothing all the same.
noteAttackingNothing :: GameState.GameState -> GameState.GameState
noteAttackingNothing gs =
  let c = TurnRegisters.combat (GameState.turn gs)
      -- CR 506.4's controller clause, asked against the seat recorded as this
      -- creature joined combat rather than against Defender.defendingPlayers.
      -- The two differ at three seats and only there: with several defending
      -- players (CR 802.2) a planeswalker passed from one of them to another is
      -- still controlled by A defending player, which is all stillAttacked's
      -- candidate lists can see, while rule 506.4 asks whether its controller
      -- CHANGED.
      seatMoved attacker pw = case Map.lookup attacker (Combat.attackedUnder c) of
        Nothing -> False
        Just seat -> Projection.controllerOf pw gs /= Just seat
      -- CR 506.4's controller clause for a BATTLE, which stillAttackedBattle
      -- cannot answer: the rule names the controller and the protector
      -- separately, and only the protector moves a battle off the candidate
      -- lists. Read against the seat recorded as this creature joined combat,
      -- for seatMoved's reason above.
      battleSeatMoved attacker battle = case Map.lookup attacker (Combat.attackedControlledBy c) of
        Nothing -> False
        Just seat -> Projection.controllerOf battle gs /= Just seat
      -- CR 506.4's PROTECTOR clause, read against the protector recorded as this
      -- creature joined combat (attackedUnder, CR 310.9d's seat). The candidate
      -- lists stillAttackedBattle asks cannot see it whenever the new protector is
      -- a defending player too, which CR 802.2 makes the usual case. A
      -- planeswalker announcement of a battle reads attackedProtectedBy instead,
      -- its attackedUnder seat being the controller; proved by
      -- data/scenarios/planeswalker-combat's "a Siege whose protector changes"
      -- pair.
      protectorMoved record attacker battle = case Map.lookup attacker (record c) of
        Nothing -> False
        Just seat -> Battle.protectorOf battle gs /= Just seat
      -- CR 506.4e's second sentence for a PLANESWALKER announcement: one that
      -- was a battle too while this creature attacked it (attackedControlledBy
      -- holds an entry only then) and has stopped being one is removed unless
      -- its protector controls it. CR 310.9g keeps the protector to compare;
      -- one with no protector is removed
      -- (docs/synthetic-readings/whether-an-attacked-planeswalker-that-stops-being-an-unprotected-battle-is-removed-from-combat.md).
      walkerUnprotected attacker pw =
        Map.member attacker (Combat.attackedControlledBy c)
          && not (Battle.isBattle (Projection.project pw gs))
          && Battle.protectorOf pw gs /= Projection.controllerOf pw gs
      removed attacker target = case target of
        -- CR 800.4e, not CR 506.4: a departed player is still being attacked, and
        -- Damage.combatRecipient is where the damage goes missing.
        AttackTarget.OfPlayer _ -> False
        AttackTarget.OfPlaneswalker pw -> not (targetStillAttacked target gs) || seatMoved attacker pw || protectorMoved Combat.attackedProtectedBy attacker pw || walkerUnprotected attacker pw
        AttackTarget.OfBattle battle -> not (targetStillAttacked target gs) || battleSeatMoved attacker battle || protectorMoved Combat.attackedUnder attacker battle
      gone = Set.union (Map.keysSet (Map.filterWithKey removed (Combat.attackers c))) (Combat.attackingNothing c)
      -- CR 506.4e's second sentence asks whether the planeswalker was a battle
      -- at any time while attacked, so one that became a battle after its
      -- attacker joined combat gets walkerUnprotected's entry here, the first
      -- time it is seen as one. Proved by data/scenarios/planeswalker-combat's
      -- cr-506-4e-whole-cards-a-siege-that-becomes-a-battle-only-after-the-attack.
      becameBattle attacker target = case target of
        AttackTarget.OfPlaneswalker _ | Set.notMember attacker gone -> attackedBattleController target gs
        _ -> Nothing
      -- protectorMoved's entry for a planeswalker announcement, the first time
      -- its permanent is seen as a battle with a protector, and written nowhere
      -- else: CR 117.5 samples before anything can move a protector.
      becameProtected attacker target = case target of
        AttackTarget.OfPlaneswalker pw
          | Set.notMember attacker gone, Battle.isBattle (Projection.project pw gs) -> Battle.protectorOf pw gs
        _ -> Nothing
   in gs
        { GameState.turn =
            (GameState.turn gs)
              { TurnRegisters.combat =
                  c
                    { Combat.attackingNothing = gone,
                      Combat.attackedControlledBy =
                        Map.union (Combat.attackedControlledBy c) (Map.mapMaybeWithKey becameBattle (Combat.attackers c)),
                      Combat.attackedProtectedBy =
                        Map.union (Combat.attackedProtectedBy c) (Map.mapMaybeWithKey becameProtected (Combat.attackers c))
                    }
              }
        }

-- CR 703.4h: immediately after the beginning of combat step begins, who is
-- defending this combat phase is settled. Under CR 802.2 nothing is chosen and
-- every one of the attacking player's opponents is a defending player; otherwise
-- CR 507.1 has the active player choose one of them. The turn-based action does
-- not use the stack (CR 507.1), which is why this is a plain Game () and not an
-- ability. It runs before any trigger by construction: Engine.runStep calls
-- runTurnBasedActions before priorityLoop.
--
-- CR 803.1a and CR 803.1b take the CR 507.1 branch and never reach its prompt:
-- attackableOpponents has already cut the candidates to one seat, so the choice
-- is made or there is none to make.
--
-- CR 703.4h's own condition is what makes one function of the two: the rule asks
-- for a choice only "in which the active player's opponents don't all
-- automatically become defending players", which is exactly the negation of CR
-- 802.2. A two-player game takes the CR 802.2 branch on the default settings and
-- the CR 507.1 branch otherwise, and the two agree there: CR 506.2's nonactive
-- player is the one candidate, so no prompt is issued either way.
--
-- No candidates leaves the field empty, which declareAttackers reads through
-- Defender.defendingPlayers as no attack being possible. That is CR 803.1a's
-- and CR 803.1b's own second sentence -- the adjacent seat is empty and the
-- nearest opponent in that direction is more than one seat away -- CR 801.3's
-- with no opponent in range, and CR 809.3c's and CR 811.4's with no opponent
-- seated next to the attacker.
--
-- An answer outside the candidate list is a broken interpreter, not a game state,
-- and degrades to the first candidate -- the same value Replay.defaultAnswer gives
-- this prompt. The two must agree, since neither path can observe the other.
designateDefenders :: Game.Type.Game ()
designateDefenders = do
  gs <- State.get
  let pid = TurnRegisters.activePlayer (GameState.turn gs)
  -- CR 800.4h: on a turn whose active player has left (CR 800.4j) the choice is
  -- not skipped -- the next player in turn order makes it. The CANDIDATES are
  -- untouched by that: CR 507.1 offers the attacking player's opponents whoever
  -- is asked, and the attacking player is the active seat (CR 506.2). Nothing is
  -- chosen when no seat is left to choose, which CR 104.2a has already ended the
  -- game before.
  --
  -- Engine.runTurnBasedActions calls this WITHOUT its own membership test, so
  -- this is the only site that decides who is asked; a direct caller -- a spec,
  -- or a second combat phase spliced by an effect -- gets the same answer.
  Foldable.for_ (Game.ruleChooser gs pid) $ \chooser -> do
    let settings = MatchScope.settings (GameState.match gs)
        attackable = attackableOpponents gs
    -- CR 802.2 / 811.4: every opponent in range is a defending player (CR
    -- 801.2 keeps the rest out), the ones no creature may attack included --
    -- filed apart from the rest, and even when nobody can be attacked at all.
    -- Parun.Engine.Defender.designatedPlayers reads them.
    let barred = filter (\x -> Foldable.notElem x attackable) (opponentsInRange gs)
    Monad.when (GameSettings.attackOption settings == Just AttackOption.MultiplePlayers && not (GameSettings.sharedTeamTurns settings)) $
      State.modify'
        ( \g ->
            g
              { GameState.turn =
                  (GameState.turn g)
                    { TurnRegisters.combat = (TurnRegisters.combat (GameState.turn g)) {Combat.barred = barred}
                    }
              }
        )
    case NonEmpty.nonEmpty attackable of
      Nothing -> pure ()
      Just candidates -> do
        chosen <-
          -- CR 805.10a: under the shared team turns option the nonactive team
          -- is the defending team, every one of its players defending.
          if GameSettings.attackOption settings == Just AttackOption.MultiplePlayers || GameSettings.sharedTeamTurns settings
            then -- CR 802.2: the action is taken and asks nothing. The whole
            -- candidate list is the answer, already in CR 802.4's APNAP order.
              pure (NonEmpty.toList candidates)
            else -- CR 724.1 on top of CR 800.4h: the reassigned seat is who the
            -- rule asks, and a player controlling THEM answers for them.
              Maybe.maybeToList <$> Game.chooseAmong Prompt.ChooseDefender chooser (NonEmpty.toList candidates)
        State.modify' $ \g ->
          g
            { GameState.turn =
                (GameState.turn g)
                  { TurnRegisters.combat = (TurnRegisters.combat (GameState.turn g)) {Combat.defenders = chosen}
                  }
            }

-- CR 508.1b's announcement for ONE creature, and CR 508.4's choice for one
-- creature put onto the battlefield attacking -- the same question, so one
-- function and one prompt (Prompt.ChooseAttackTarget says why).
--
-- Not prompted with one candidate, which is CR 508.1b's own condition: the rule
-- calls for an announcement only when the defending player controls a planeswalker
-- or battle, or the game allows attacking multiple players. An out-of-list answer
-- degrades to the first candidate, the defending player -- designateDefenders'
-- posture and Replay.defaultAnswer's value for this prompt.
announceAttackTarget :: PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty AttackTarget.AttackTarget -> Game.Type.Game AttackTarget.AttackTarget
announceAttackTarget pid oid options =
  Maybe.fromMaybe (NonEmpty.head options) <$> Game.chooseAmong (\decider who -> Prompt.ChooseAttackTarget decider who oid) pid (NonEmpty.toList options)

-- CR 508.1: the active player chooses which creatures attack (CR 508.1a), the
-- declaration is judged against CR 508.1c's restrictions and CR 508.1d's
-- requirements, and then they become tapped (CR 508.1f) and attacking (CR
-- 508.1k). The steps
-- run here are CR 508.1a-d and 508.1f-k, in the rule's own order, plus the event
-- CR 508.1m's triggers watch.
--
-- No creature in a legal declaration means no prompt: declining is then the
-- only legal answer (couldAttack).
--
-- CR 508.1's preamble costs this function its shape: a declaration the active
-- player cannot comply with is illegal and the game returns to the moment before
-- it, and the declaration is still owed -- so it is made again, which is
-- attemptAttackDeclaration's recursion.
declareAttackers :: ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> Game.Type.Game ()
declareAttackers perform pid = do
  gs <- State.get
  -- No defending player means no attack is possible: either the beginning of
  -- combat step's turn-based action has not run, or it ran on a turn with no
  -- active player (CR 800.4j), or it found no opponents. Never a place to
  -- recompute one.
  --
  -- ONE declaration over EVERY defending player, which is CR 802.3a's own
  -- shape: each creature chooses whom it attacks (CR 802.3, through
  -- declarableTargets), and the entire group of attacking creatures is still
  -- judged as a whole.
  Monad.unless (Foldable.null (Defender.defendingPlayers gs)) $ do
    -- CR 508.1a-d: who could be declared, recorded as the declaration begins,
    -- before anything it does changes the board.
    State.modify'
      ( \g ->
          g
            { GameState.turn =
                (GameState.turn g)
                  { TurnRegisters.couldAttackThisTurn = Set.union (couldAttack pid g) (TurnRegisters.couldAttackThisTurn (GameState.turn g))
                  }
            }
      )
    attemptAttackDeclaration perform pid Nothing False Set.empty

-- CR 508.1a / 805.10b: the creatures a declaration by `pid`'s side chooses
-- from, and CR 508.1c's aimed-at restriction as the set of barred
-- announcements. The restriction is gathered ONCE and over the WIDER list, so
-- the narrowing here and the ceiling read one set.
--
-- A creature every announcement of which is barred is in no legal declaration
-- at all, so it is off the list -- legalAttackers' posture for the
-- per-creature restrictions, one step later because the pair needs an
-- announcement to be about. legalAttackDeclarationGiven refuses the same
-- declaration through its announcement conjunct rather than through its
-- candidate test, so the two agree without sharing this filter.
attackCandidates :: PlayerId.PlayerId -> GameState.GameState -> ([ObjectId.ObjectId], Set.Set (ObjectId.ObjectId, AttackTarget.AttackTarget))
attackCandidates pid gs =
  let legal = Foldable.concatMap (\x -> legalAttackers x gs) (sideOf pid gs)
      barred = barredAnnouncements legal gs
   in (filter (\oid -> Foldable.any (attackTargetAllowed barred oid) (declarableTargets gs)) legal, barred)

-- CR 508.1d: the announcements no legal declaration contains because the same
-- creature could make another costing no more that obeys more requirements, and
-- the swap breaks no restriction whatever else is declared: no bound counts the
-- other target that did not count this one, and it demands no company. The
-- comparison attackCeilingGiven's `paid` makes over whole declarations, made
-- here for one creature so that the searches skip what it would refuse: added
-- to what is barred there, and not where CR 508.1b's options are listed. A
-- group this announcement obeys and the other does not counts against the swap.
-- The swap taps the same creatures and costs no more, so it is payable wherever
-- the declaration is (CR 118.3).
outbidAnnouncements :: [ObjectId.ObjectId] -> Set.Set (ObjectId.ObjectId, AttackTarget.AttackTarget) -> GameState.GameState -> Set.Set (ObjectId.ObjectId, AttackTarget.AttackTarget)
outbidAnnouncements candidates barred gs =
  let targets = declarableTargets gs
      required = AttackRequirement.instances candidates targets gs
      limits = CombatRestriction.attackLimit gs
      alone = aloneAnnouncements candidates gs
      weightOf announcement = Map.findWithDefault 0 announcement (Requirement.pairs required)
      roomier target other =
        Foldable.all (\(seats, _) -> countsAt seats target gs || not (countsAt seats other gs)) (Map.toList (CombatRestriction.whole limits))
          && (CombatRestriction.attacked other == CombatRestriction.attacked target || Map.notMember (CombatRestriction.attacked other) (CombatRestriction.perTarget limits))
      lost oid target other = Foldable.sum (Map.filterWithKey (\group _ -> Set.member (oid, target) group && Set.notMember (oid, other) group) (Requirement.groups required))
      outbids oid target other =
        weightOf (oid, other) > weightOf (oid, target) + lost oid target other
          && attackTargetAllowed barred oid other
          && Map.notMember (oid, other) alone
          && roomier target other
          && (let toll = AttackCost.costsOn oid other gs in Foldable.null toll || tollWithin toll (AttackCost.costsOn oid target gs))
   in if Map.null (Requirement.pairs required)
        then Set.empty
        else Set.fromList (filter (\(oid, target) -> Foldable.any (outbids oid target) targets) ((,) <$> candidates <*> targets))

-- CR 508.1c / 508.1d: whether attemptAttackDeclaration lets this declaration,
-- announcements included, stand, for a caller asking before it does.
attackProposalAllowed :: PlayerId.PlayerId -> Map.Map ObjectId.ObjectId AttackTarget.AttackTarget -> GameState.GameState -> Bool
attackProposalAllowed pid proposal gs =
  let (candidates, barred) = attackCandidates pid gs
      alone = aloneAnnouncements candidates gs
      limits = CombatRestriction.attackLimit gs
   in attackProposalAllowedGiven limits alone (attackCeilingGiven limits alone barred candidates gs) proposal gs

-- CR 508.1b-d: whether some announcement for exactly `chosen`, each one
-- `admits`, makes a declaration attackProposalAllowed lets stand, for a caller
-- judging the creatures, or some of their announcements, before CR 508.1b has
-- asked where each attacks. couldAttack's boost: a requirement on each of
-- `chosen`'s announcements heavier than every other together, over a search
-- confined to `chosen` and `admits`, makes the ceiling's witness hold every
-- chosen creature exactly when some such declaration exists. ProtocolSpec's
-- Jace Beleren and Alluring Siren cases are the proof.
--
-- That witness obeys the most, but one paying less is held to less
-- (attackCeilingGiven's `paid`), so where it falls short the announcements are split by
-- what they cost and each part asked again, one of a single cost per creature
-- being settled by its own witness. A witness obeying fewer than the maximum
-- with nothing paid settles its part, since that maximum binds every
-- declaration (ProtocolSpec's War's Toll case is the proof). Exponential at
-- worst, over the creatures some bound keeps outbidAnnouncements from settling
-- alone. attackCompelled names a creature no legal declaration leaves home,
-- asked first for the same reason.
-- ProtocolSpec's required creatures under a bound prove what it leaves alone.
attackCreaturesAllowed :: PlayerId.PlayerId -> (ObjectId.ObjectId -> AttackTarget.AttackTarget -> Bool) -> [ObjectId.ObjectId] -> GameState.GameState -> Bool
attackCreaturesAllowed pid admits chosen gs =
  let (candidates, forbidden) = attackCandidates pid gs
      barred = Set.union forbidden (outbidAnnouncements candidates forbidden gs)
      alone = aloneAnnouncements candidates gs
      limits = CombatRestriction.attackLimit gs
   in attackCreaturesAllowedGiven limits alone barred candidates (attackCeilingGiven limits alone barred candidates gs) admits chosen gs

attackCreaturesAllowedGiven :: CombatRestriction.AttackLimits -> Map.Map (ObjectId.ObjectId, AttackTarget.AttackTarget) [CombatRestriction.Company] -> Set.Set (ObjectId.ObjectId, AttackTarget.AttackTarget) -> [ObjectId.ObjectId] -> (Map.Map ObjectId.ObjectId AttackTarget.AttackTarget -> (Requirement.Instances (ObjectId.ObjectId, AttackTarget.AttackTarget), Map.Map ObjectId.ObjectId AttackTarget.AttackTarget)) -> (ObjectId.ObjectId -> AttackTarget.AttackTarget -> Bool) -> [ObjectId.ObjectId] -> GameState.GameState -> Bool
attackCreaturesAllowedGiven limits alone barred candidates boundOf admits chosen gs =
  let wanted = Set.fromList chosen
      targets = declarableTargets gs
      (_, boosted) = Requirement.boosted ((,) <$> Set.toList wanted <*> targets) required
      (required, best) = boundOf Map.empty
      tollOf = attackTolls candidates gs
      open = Map.fromSet (\oid -> filter (\target -> admits oid target && attackTargetAllowed barred oid target) targets) wanted
      reaches announcements =
        let (_, witness) = ceilingUnder (\oid target -> Foldable.elem target (Map.findWithDefault [] oid announcements)) boosted limits alone barred candidates gs
         in Map.keysSet witness == wanted
              && attackRequirementsMet required witness >= attackRequirementsMet required best
              && (attackProposalAllowedGiven limits alone boundOf witness gs || not (compelled announcements) && Foldable.any reaches (split announcements))
      -- `announcements` divided by the cost of the first creature with two.
      split announcements =
        Maybe.fromMaybe
          []
          ( Foldable.asum
              ( fmap
                  ( \(oid, these) ->
                      let priced = Map.fromListWith (flip (<>)) (fmap (\target -> let toll = tollOf oid target in ((Foldable.null toll, tollSize toll), [target])) these)
                       in if Map.size priced > 1 then Just (fmap (\part -> Map.insert oid part announcements) (Map.elems priced)) else Nothing
                  )
                  (Map.toList announcements)
              )
          )
      compelled announcements = Foldable.any (attackCompelled tollOf limits alone barred candidates announcements gs) (Map.keys (Requirement.pairs required))
   in reaches open

-- attackProposalAllowed against attackCeilingGiven's answer for its board.
attackProposalAllowedGiven :: CombatRestriction.AttackLimits -> Map.Map (ObjectId.ObjectId, AttackTarget.AttackTarget) [CombatRestriction.Company] -> (Map.Map ObjectId.ObjectId AttackTarget.AttackTarget -> (Requirement.Instances (ObjectId.ObjectId, AttackTarget.AttackTarget), Map.Map ObjectId.ObjectId AttackTarget.AttackTarget)) -> Map.Map ObjectId.ObjectId AttackTarget.AttackTarget -> GameState.GameState -> Bool
attackProposalAllowedGiven limits alone boundOf proposal gs =
  attackDeclarationAllowed limits alone proposal gs && obeysAttackRequirements (boundOf proposal) proposal

-- CR 508.1a-d: the candidates some legal declaration contains -- Season of the
-- Witch's ruling's "could have been declared as an attacker during that turn's
-- Declare Attackers Step", so over every such step of the turn.
--
-- CR 508.1's preamble makes a declaration whose CR 508.1j payment can't be made
-- illegal, so where some announcement is taxed a candidate also needs a legal
-- declaration containing it whose CR 508.1h total its payers can pay once CR
-- 508.1f has tapped its creatures (attackExists). Parun.ScenarioSpec's
-- cr-508-1d-season-of-the-witch-destroys-a-creature-whose-toll-only-a-mana-creature-left-home
-- and cr-508-1c-season-of-the-witch-destroys-a-creature-that-can-t-attack-alone-beside-its-cheaper
-- are the proof.
--
-- With no set-shaped restriction in force every candidate is in one: the
-- ceiling's declaration plus every candidate obeys no fewer requirements and
-- breaks no bound. Every candidate and not just the one, for a requirement
-- conditioned on the declaration (War's Toll): adding one creature can trigger
-- it, and adding all obeys it, its object never being narrowed
-- (Parun.Codec.AttackRequirement). Otherwise each candidate is put to ceilingUnder under a
-- requirement on it alone, heavier than every other together: the maximum
-- reaches that weight plus CR 508.1d's maximum exactly when a declaration
-- containing the candidate attains CR 508.1d's maximum too.
couldAttack :: PlayerId.PlayerId -> GameState.GameState -> Set.Set ObjectId.ObjectId
couldAttack pid gs =
  let (candidates, restricted) = attackCandidates pid gs
      barred = Set.union restricted (outbidAnnouncements candidates restricted gs)
      alone = aloneAnnouncements candidates gs
      limits = CombatRestriction.attackLimit gs
      boundOf = attackCeilingGiven limits alone barred candidates gs
      (required, best) = boundOf Map.empty
      most = Requirement.met required (Set.fromList (Map.toList best))
      targets = declarableTargets gs
      unbounded = Map.null alone && Map.null (CombatRestriction.whole limits) && Map.null (CombatRestriction.perTarget limits)
      declarable oid = Maybe.isJust (attackWitness limits alone barred candidates required most Set.empty 1 (fmap ((,) oid) targets) gs)
      taxed =
        Set.fromList
          ( do
              oid <- candidates
              target <- targets
              Monad.guard (not (Foldable.null (tollOf oid target)))
              pure (oid, target)
          )
      tollOf = attackTolls candidates gs
      kin = attackKin alone barred candidates required tollOf gs
      affordable = attackPayable kin gs
      payableAt oid target = attackExists kin affordable limits alone barred candidates boundOf [(oid, target)] Set.empty gs
      -- `best` is legal and free, so a creature in it needs no other witness, and
      -- creatures alike are in legal declarations together.
      -- The announcement obeying the most first: where another costs as much, only
      -- it is in a legal declaration, and the search for one ends sooner.
      payable group = Foldable.any (\oid -> Map.member oid best) group || Foldable.any payableOne (take 1 group)
      payableOne oid = Foldable.any (payableAt oid) (List.sortOn (\target -> Ord.Down (Requirement.met required (Set.singleton (oid, target)))) (filter (attackTargetAllowed barred oid) targets))
   in Set.fromList
        ( if Set.null taxed
            then if unbounded then candidates else filter declarable candidates
            else Foldable.concat (filter payable kin)
        )

-- The declaration ceilingUnder settles on, costs aside and none of `forbidden`
-- made, holding `needed` of `announcements` and obeying `most` of `required`
-- besides, if there is one.
attackWitness :: CombatRestriction.AttackLimits -> Map.Map (ObjectId.ObjectId, AttackTarget.AttackTarget) [CombatRestriction.Company] -> Set.Set (ObjectId.ObjectId, AttackTarget.AttackTarget) -> [ObjectId.ObjectId] -> Requirement.Instances (ObjectId.ObjectId, AttackTarget.AttackTarget) -> Natural.Type.Natural -> Set.Set (ObjectId.ObjectId, AttackTarget.AttackTarget) -> Natural.Type.Natural -> [(ObjectId.ObjectId, AttackTarget.AttackTarget)] -> GameState.GameState -> Maybe (Map.Map ObjectId.ObjectId AttackTarget.AttackTarget)
attackWitness limits alone barred candidates required most forbidden needed announcements gs =
  let (heavier, boosted) = Requirement.boosted announcements required
      (_, witness) = ceilingUnder (\oid target -> Set.notMember (oid, target) forbidden) boosted limits alone barred candidates gs
   in if attackRequirementsMet boosted witness >= needed * heavier + most then Just witness else Nothing

-- CR 508.1c-d / 508.1j: whether some legal declaration holding every
-- announcement in `held` and none in `banned` is payable. Payability only falls
-- as announcements are added, and what a declaration is held to only rises with
-- what it pays for (attackCeilingGiven's `paid`), so a declaration holding
-- attackWitness's is no more payable or legal than it: this tries the witness,
-- then partitions the other legal declarations by the first of its
-- announcements each omits.
-- Of declarations alike by `kin` (attackKin) only the first is looked at
-- (forbiddenAlike): Parun.CombatCostSpec's TaxedCrowd is the proof. Exponential
-- at worst in how many kinds of creature there are, on a board with many ways
-- to attain CR 508.1d's maximum and no payable one.
attackExists :: [[ObjectId.ObjectId]] -> (Map.Map ObjectId.ObjectId AttackTarget.AttackTarget -> Bool) -> CombatRestriction.AttackLimits -> Map.Map (ObjectId.ObjectId, AttackTarget.AttackTarget) [CombatRestriction.Company] -> Set.Set (ObjectId.ObjectId, AttackTarget.AttackTarget) -> [ObjectId.ObjectId] -> (Map.Map ObjectId.ObjectId AttackTarget.AttackTarget -> (Requirement.Instances (ObjectId.ObjectId, AttackTarget.AttackTarget), Map.Map ObjectId.ObjectId AttackTarget.AttackTarget)) -> [(ObjectId.ObjectId, AttackTarget.AttackTarget)] -> Set.Set (ObjectId.ObjectId, AttackTarget.AttackTarget) -> GameState.GameState -> Bool
attackExists kin affordable limits alone barred candidates boundOf held banned gs =
  let (required, best) = boundOf Map.empty
      most = attackRequirementsMet required best
      -- The unpaid maximum bounds every legal declaration, and is already known.
      legal declaration = attackRequirementsMet required declaration >= most && attackProposalAllowedGiven limits alone boundOf declaration gs
      targets = declarableTargets gs
      -- A creature the question names trades places with none.
      asked = Set.map fst (Set.union banned (Set.fromList held))
      trading = fmap (filter (\oid -> Set.notMember oid asked)) kin
      -- `forced` itself bounds every declaration holding it, so an unpayable
      -- one prunes the branch and a legal one is the answer.
      payableFrom forced given =
        let forcing = Map.fromList forced
            forbidden = forbiddenAlike trading targets (closedAnnouncements barred) given
         in not (Foldable.any (\announcement -> Set.member announcement forbidden) forced)
              && affordable forcing
              && ( legal forcing
                     || case attackWitness limits alone barred candidates required most forbidden (Natural.length forced) forced gs of
                       Nothing -> False
                       Just witness ->
                         (affordable witness && legal witness)
                           || let fresh = filter (\x -> Foldable.notElem x forced) (Map.toList witness)
                               in Foldable.any (\(n, announcement) -> payableFrom (forced <> take n fresh) (Set.insert announcement forbidden)) (zip [0 ..] fresh)
                 )
      -- Tried before any search: `held` beside the free declaration obeying the
      -- most.
      simplest = Map.union (Map.fromList held) (Map.filterWithKey (\oid target -> Set.notMember (oid, target) banned) best)
   in (affordable simplest && legal simplest) || payableFrom held banned

-- One attempt at CR 508.1's declaration, plus the preamble's retry. Two steps can
-- make the attempt fail: CR 508.1c/508.1d judge the declaration illegal, and CR
-- 508.1j's payment cannot be made. The preamble treats them the same way -- both
-- clauses end "the declaration ... is illegal" -- so one loop covers both, and the
-- rewind that CR 734.1 spells out is followed by a fresh declaration.
--
-- NOT CR 734.2, which is written for spells and abilities: it hands the redo to
-- the player who had priority, and a turn-based action has no priority holder. The
-- authority for asking again is CR 508.1's own preamble.
--
-- `rejected` is the set of declarations already rewound, and is what bounds the
-- recursion: a pure `Prompt r -> r` returns the identical answer, so a repeat is
-- not rewound a second time but degrades to forcedAttackDeclaration. Such an
-- interpreter therefore costs exactly one extra prompt and ends on the ceiling's
-- declaration. An interpreter that keeps proposing FRESH failing declarations
-- terminates on the finite set of declarations over `candidates`.
--
-- No creature in a legal declaration means no prompt: declining is then the
-- only legal answer (couldAttack).
--
-- `asked` is who chooses which part, settled by declarationParts at the first attempt and
-- carried through the retries so a rewind does not ask it again. `forced` is the
-- degradation below standing in for a declaration: forcedAttackDeclaration's,
-- unprompted.
attemptAttackDeclaration :: ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> Maybe [(PlayerId.PlayerId, [PlayerId.PlayerId])] -> Bool -> Set.Set (Map.Map ObjectId.ObjectId AttackTarget.AttackTarget) -> Game.Type.Game ()
attemptAttackDeclaration perform pid asked forced rejected = do
  gs <- State.get
  -- CR 805.10b: the active team has one combined attack, so the candidates are
  -- every attacking player's. `pid` is who declares it, the team's primary
  -- player (CR 805.2) on the engine's path.
  let side = sideOf pid gs
      -- CR 805.10a / 805.10c: the attacking player a creature is declared by is
      -- the one controlling it, which legalAttackers made one of `side`.
      attackerOf oid = Maybe.fromMaybe pid (Projection.controllerOf oid gs)
      (candidates, barred) = attackCandidates pid gs
      -- Only creatures some legal declaration contains are offered: with none,
      -- declining is the only legal answer and there is nothing to ask.
      -- `candidates` stays the scope the ceiling and the check judge over, the
      -- same answer, since a legal declaration holds only declarable creatures.
      declarable = couldAttack pid gs
      offerable = filter (\x -> Set.member x declarable) candidates
      -- CR 508.1b's announcements this creature may actually make.
      announceableFor oid = filter (attackTargetAllowed barred oid) (declarableTargets gs)
  -- CR 508.1b / CR 802.3's candidates -- every defending player's own seat,
  -- planeswalkers and battles -- taken ONCE and from the state the declaration
  -- is judged against. Empty is a combat with no defending player, which
  -- declareAttackers has already excluded on the engine's path.
  Monad.unless (Foldable.null offerable) . Foldable.for_ (NonEmpty.nonEmpty (declarableTargets gs)) $ \targets -> do
    -- CR 508.1c's set-shaped restrictions and CR 508.1d's maximization,
    -- taken ONCE for all three questions below, so the ceiling and the check
    -- beside it cannot judge different boards.
    let alone = aloneAnnouncements candidates gs
        limits = CombatRestriction.attackLimit gs
        boundOf = attackCeilingGiven limits alone barred candidates gs
        bound = boundOf Map.empty
        searched = Set.union barred (outbidAnnouncements candidates barred gs)
    -- CR 613.11: an effect can hand CR 508.1a's choice to another player
    -- (Master Warcraft); CR 508.1b's announcements below stay `pid`'s, the
    -- 2008-04-01 ruling's "the active player chooses who or what it's going to
    -- attack".
    parts <- maybe (fst <$> declarationParts CombatDeclaration.Attackers Map.empty pid (fmap attackerOf offerable)) pure asked
    let choosers = fmap fst parts
    announced <-
      if forced
        then pure (forcedAttackDeclaration bound candidates)
        else do
          now <- State.get
          -- CR 805.10b's one combined attack, each chooser offered and kept to
          -- their own part's creatures.
          chosen <-
            Foldable.concat
              <$> Traversable.for
                parts
                ( \(chooser, members) ->
                    let own = filter (\oid -> Foldable.elem (attackerOf oid) members) offerable
                     in filter (\oid -> Foldable.elem oid own) <$> Game.choose (Prompt.DeclareAttackers (Decide.deciderFor chooser now) pid own)
                )
          -- CR 734.1: why the last declaration was reversed is news only
          -- until the next is made.
          Foldable.for_ choosers Game.clearUndoing
          -- Filtered, not trusted: an interpreter cannot attack with a creature
          -- that is not legally an attacker.
          let isCandidate oid = Foldable.elem oid offerable
              -- Deduplicated too: CR 508.1a's declaration is a SET, and the
              -- event fold below would otherwise record a creature's
              -- declaration twice and make CR 506.5's count disagree with it.
              offered = ListUtils.nubOrd (filter isCandidate chosen)
          -- CR 508.1b: the announcement, one question per chosen creature, in the
          -- rule's own order -- BEFORE CR 508.1c's restrictions and CR 508.1d's
          -- requirements, which is what a requirement naming its object (Alluring
          -- Siren) forces: whether a declaration obeys the maximum is a question
          -- about the announcements, so they have to exist before it can be asked.
          -- The price is that a creature the CR 508.1d degradation below then drops
          -- was asked about; only an interpreter that repeats a rewound declaration
          -- reaches that path.
          --
          -- The options are this creature's own, not the whole list: CR 508.1c's
          -- aimed-at restriction is asked BEFORE the announcement, so a forbidden
          -- player is never offered. `targets` is the fallback the list cannot need --
          -- `offered` is filtered to `offerable`, each of which has at least one
          -- announcement -- and is what keeps this total.
          --
          -- Narrower still where the chosen creatures have a legal declaration at
          -- all: only an announcement that, beside the ones already made, some
          -- announcements for the rest complete into a declaration CR 508.1c and
          -- 508.1d let stand. Any other is one the preamble would rewind (Alluring
          -- Siren's lured creature at a planeswalker), and every legal declaration
          -- stays reachable, since its own announcements complete each other. A set
          -- of creatures with no legal declaration keeps the whole list, and the
          -- rewind below. ProtocolSpec's Alluring Siren cases and
          -- data/scenarios/combat-cost's Siren scenarios are the proof.
          let announceFrom earlier pending = case pending of
                [] -> pure (reverse earlier)
                oid : later -> do
                  let open = Map.fromList (fmap (Bifunctor.second Set.singleton) earlier <> fmap (\o -> (o, Set.fromList (announceableFor o))) later)
                      completes target = attackCreaturesAllowedGiven limits alone searched candidates boundOf (\o t -> maybe False (Set.member t) (Map.lookup o (Map.insert oid (Set.singleton target) open))) offered gs
                      own = announceableFor oid
                      -- One announcement is asked nothing either way, so not searched.
                      kept = if Foldable.null (drop 1 own) then own else filter completes own
                      options = Maybe.fromMaybe targets (Foldable.asum [NonEmpty.nonEmpty kept, NonEmpty.nonEmpty own])
                  target <- announceAttackTarget pid oid options
                  announceFrom ((oid, target) : earlier) later
          announceFrom [] offered
    let -- CR 508.1a-d's declaration, announcements included, as a map -- the
        -- key `rejected` is taken on, since it is the declaration the preamble
        -- rewinds rather than the interpreter's raw answer.
        proposal = Map.fromList announced
        -- Declining to attack is NOT always legal: under a CR 508.1d
        -- requirement (Curse of the Nightly Hunt) "no attacks" can itself be
        -- the illegal answer.
        allowed = attackProposalAllowedGiven limits alone boundOf proposal gs
        -- Whether the preamble's rewind still has a fresh declaration to ask
        -- for. False once this exact declaration has already been rewound,
        -- which is what makes the recursion terminate.
        again = not (Set.member proposal rejected)
    -- data/scenarios/combat-cost/cr-508-1d-an-illegal-declaration-is-rewound-and-asked-again-not-replaced-by-the-ceiling-s.json
    -- is the proof.
    -- The chooser asked again is told why (Bookkeeping.undone).
    if not allowed && again
      then Foldable.for_ choosers (\chooser -> Game.noteUndoing chooser (Undoing.IllegalDeclaration (LeftOut.MkLeftOut {LeftOut.declaration = CombatDeclaration.Attackers, LeftOut.creatures = attackersLeftHome declarable (boundOf proposal) proposal}))) >> attemptAttackDeclaration perform pid (Just parts) False (Set.insert proposal rejected)
      else do
        -- A declaration already rewound once and offered again degrades to
        -- forcedAttackDeclaration. The whole answer is replaced rather than
        -- repaired, declareBlockers' posture: unioning the missing creatures in
        -- could manufacture an attacks-alone illegality. Where several
        -- declarations attain the maximum this takes the SMALLEST, a real
        -- choice among distinguishable declarations.
        --
        -- The ANNOUNCEMENTS are replaced along with the creatures, and are not
        -- re-asked: the ceiling's declaration already names a target per
        -- creature, and re-prompting a player whose answer was just discarded
        -- would ask CR 508.1b about a declaration they did not make.
        let settled = if allowed then announced else forcedAttackDeclaration bound candidates
            attacking = fmap fst settled
            recorded = Map.fromList settled
            -- CR 508.1f: declaring an attacker taps it -- unless attacksUntapped,
            -- which does not change WHETHER it attacks, only what attacking does
            -- to it.
            --
            -- Through Parun.Engine.Event.Core.tap, because rule 508.1f says outright that
            -- "attacking simply causes creatures to become tapped": it is not a
            -- cost, but it IS a tap, and a card watching for one must see it.
            -- Tapped by its own attacking player (CR 805.10a), not the turn's.
            tapIt untapped oid = Monad.unless (Set.member oid untapped) (Event.tap TapCause.DeclaredAsAttacker (attackerOf oid) oid)
        -- UNIONED into the record, not written over it: "the record is mine alone"
        -- is exactly the assumption CR 508.8's second clause breaks, and replacing
        -- the map would silently remove such a creature from combat.
        let attach kept banded g =
              g
                { GameState.turn =
                    (GameState.turn g)
                      { TurnRegisters.combat =
                          (TurnRegisters.combat (GameState.turn g))
                            { Combat.attackers = Map.union kept (Combat.attackers (TurnRegisters.combat (GameState.turn g))),
                              -- CR 702.22c's bands, narrowed to the creatures that
                              -- joined: one a paid toll took away never attacked.
                              Combat.bands =
                                filter
                                  ((>= 2) . Set.size)
                                  (fmap (Set.intersection (Map.keysSet kept)) banded)
                                  <> Combat.bands (TurnRegisters.combat (GameState.turn g)),
                              -- CR 506.4's comparand, taken where the creature joins combat.
                              Combat.joinedUnder = Map.union (Map.fromSet attackerOf (Map.keysSet kept)) (Combat.joinedUnder (TurnRegisters.combat (GameState.turn g))),
                              -- CR 802.2a's third sentence, taken where the creature
                              -- joins combat: the seat its target names NOW is the
                              -- seat it named before any CR 506.4 removal, since a
                              -- control change is itself one. Defender.playerOf so
                              -- this and the reader cannot answer differently.
                              Combat.attackedUnder =
                                Map.union
                                  (Map.mapMaybe (\target -> Defender.playerOf Projection.viewWithLastKnownAnywhere target g) kept)
                                  (Combat.attackedUnder (TurnRegisters.combat (GameState.turn g))),
                              -- CR 506.4's controller clause for a battle, taken at the
                              -- same moment and off the battle itself: the seat above is
                              -- its protector (CR 310.9d), which that rule names
                              -- separately.
                              Combat.attackedControlledBy =
                                Map.union
                                  (Map.mapMaybe (\target -> attackedBattleController target g) kept)
                                  (Combat.attackedControlledBy (TurnRegisters.combat (GameState.turn g))),
                              -- CR 508.8's first clause. Never cleared, so a CR 506.4
                              -- removal later in the step cannot un-declare these
                              -- creatures, and never narrowed to the targets still being
                              -- attacked (see Parun.Types.Combat's `attacked` field).
                              Combat.attacked =
                                Set.union (Set.fromList (Map.elems kept)) (Combat.attacked (TurnRegisters.combat (GameState.turn g))),
                              -- CR 508.3b / 508.4's narrower record, written HERE and
                              -- only here: these creatures were DECLARED, which is what
                              -- those rules distinguish from being put onto the
                              -- battlefield attacking.
                              Combat.declaredAttacked =
                                Set.union (Set.fromList (Map.elems kept)) (Combat.declaredAttacked (TurnRegisters.combat (GameState.turn g))),
                              -- The same record split by attacking player (CR 805.10a).
                              Combat.declaredAttackedBy =
                                Map.unionWith
                                  Set.union
                                  (Map.fromListWith Set.union (fmap (Bifunctor.bimap attackerOf Set.singleton) (Map.toList kept)))
                                  (Combat.declaredAttackedBy (TurnRegisters.combat (GameState.turn g))),
                              -- CR 508.6's same record on CR 500.1's narrower span,
                              -- written here for the reason above and emptied as the
                              -- step ends (Parun.Engine.Engine.endStep).
                              Combat.declaredAttackedThisStep =
                                Set.union (Set.fromList (Map.elems kept)) (Combat.declaredAttackedThisStep (TurnRegisters.combat (GameState.turn g)))
                            }
                      }
                }
        -- CR 508.1's preamble, captured here: everything from this line on is
        -- undone together if the payment below cannot be made.
        before <- State.get
        -- CR 508.1a's chosen creatures, recorded as DECLARED -- here and not
        -- beside CR 508.1k's `attach` below, because the whole point of the
        -- field is to be readable DURING CR 508.1j's payment: Hollow Warrior's
        -- toll asks which creatures were declared this combat, and its
        -- co-attackers do not become attacking creatures until after it is
        -- paid. Inside `before`'s span, so an unpayable toll unwrites it.
        --
        -- Unioned, never overwritten, for Combat.attacked's reason: CR 508.8's
        -- second clause means the record is not this declaration's alone.
        State.modify' $ \g ->
          g
            { GameState.turn =
                (GameState.turn g)
                  { TurnRegisters.combat =
                      (TurnRegisters.combat (GameState.turn g))
                        { Combat.declaredAttackers = Set.union (Set.fromList attacking) (Combat.declaredAttackers (TurnRegisters.combat (GameState.turn g))),
                          -- CR 506.7: every candidate a per-creature requirement
                          -- named as this declaration was judged, attacking or
                          -- not, read off the subject axis and not the pairs
                          -- (AttackRequirement.required).
                          Combat.hadToAttack = Set.union (AttackRequirement.required candidates (declarableTargets gs) (Set.fromList attacking) gs) (Combat.hadToAttack (TurnRegisters.combat (GameState.turn g)))
                        }
                  }
            }
        -- CR 508.1e: the bands, announced after CR 508.1b's targets and before
        -- CR 508.1f's tapping, and asked only where a legal band exists.
        -- Filtered, not trusted: a band the rules do not allow, or one naming a
        -- creature an earlier band already holds, is dropped. A seat is refused
        -- it first, with why (Parun.Play.Protocol.lawful).
        gsBands <- State.get
        banded <-
          if not (bandable recorded gsBands)
            then pure []
            else do
              answer <- Game.choose (Prompt.DeclareBands (Decide.deciderFor pid gsBands) pid settled)
              let keep kept band =
                    if legalBand recorded band gsBands && Foldable.all (Set.disjoint band) kept
                      then kept <> [band]
                      else kept
              pure (Foldable.foldl' keep [] answer)
        -- CR 508.1f, and ONLY 508.1f: 508.1f taps, 508.1h-j determine and pay, and
        -- only 508.1k makes the creatures attacking. The order is observable -- a
        -- Birds of Paradise just declared as an attacker is tapped, so it is no
        -- longer a mana source for the very cost its attack incurred.
        -- One event group: rule 508.1f taps the chosen creatures as one action.
        -- Which stay untapped is asked once, before any taps: Johan's "if
        -- Johan is untapped" is read as the one action begins.
        untapped <- State.gets (\g -> let waived = RulePermission.waivers attacking g in Set.fromList (filter (\oid -> attacksUntapped waived oid g) attacking))
        Event.simultaneously (Foldable.for_ attacking (tapIt untapped))
        -- CR 508.1g: the OPTIONAL costs to attack, after CR 508.1f's tapping and
        -- before CR 508.1h's determination. Asked per creature, and of `attacking`
        -- rather than `chosen` so a creature the CR 508.1d degradation dropped is
        -- never offered one. Read off the PROJECTION rather than the printed face.
        -- One offer per paragraph (CR 701.43d), and exerting for one forecloses no
        -- other (CR 701.43b); which are offered is settled before the first is
        -- paid.
        --
        -- CR 701.43a's keyword action is Event.exert's write. NOT
        -- Effect.DoesNotUntapNext, which is a resolving effect; exerting is a cost
        -- payment. The PLAYER is recorded because rule 701.43a names one. The
        -- step sits after `before`, so CR 508.1's preamble undoes an exert along
        -- with the declaration. Paid here, at the choice, ahead of CR 508.1i's
        -- window rather than among CR 508.1j's payments; the creature is `held`, so a window that removes it
        -- refuses the toll (Cost.payToll), as paying it at CR 508.1j would.
        exerted <- fmap Foldable.concat . Traversable.for attacking $ \oid -> do
          gsExert <- State.get
          fmap Foldable.concat . Traversable.for (exertsOffered oid gsExert) $ \linked -> do
            let you = attackerOf oid
                exertDecider = Decide.deciderFor you gsExert
            answer <- Game.choose (Prompt.ChooseExert exertDecider you oid linked)
            if answer == OptionalDecision.Exercises then [(you, oid)] <$ State.modify' (Event.exert you linked oid) else pure []
        -- CR 702.154a's optional cost to attack, rule 508.1g's other one, asked
        -- after exert's and of `attacking` for the same reason. Rule 702.154d:
        -- ONE offer per instance of the keyword, each independent, so the roster
        -- is Projection.keywordsOf's count rather than hasKeyword's yes-or-no.
        --
        -- The candidates are rule 702.154a's three conjuncts plus battlefield
        -- MEMBERSHIP, canAttackGiven's reading of CR 506.3: a phased-out
        -- permanent is one the game treats as not existing (CR 702.26b) whose
        -- zone still reads Zone.Battlefield. Recomputed inside the loop so a
        -- creature a previous instance already tapped is gone from the next
        -- offer, and so a second attacker's offer sees the first one's tap.
        --
        -- `attacking` is what "you didn't choose to attack with" reads, and only
        -- an attacker rule 508.1f left untapped can tell that conjunct from the
        -- untapped one: vigilance's (CR 702.20b) or a RuleWaiver.AttackTap
        -- waiver's (Johan). It is also what rule
        -- 702.154c's "it isn't possible for a creature to enlist itself" needs:
        -- the bearer is in that list. CR 101.2: never one an effect says can't
        -- become tapped (Event.tapPermitted), which no cost may tap.
        --
        -- Summoning.settledOrHastyGiven is CR 508.1a's own haste-or-settled test,
        -- asked here of a creature that is NOT attacking -- rule 702.154a states
        -- the same two halves.
        --
        -- The tap is Event.tap, Cost.tapObject's route, so a card watching for a
        -- creature becoming tapped (CR 701.26a) sees it. Inside `before`'s span,
        -- so CR 508.1's preamble undoes an enlist along with the declaration. Paid
        -- here, at the choice, and `held` like exert's.
        --
        -- CR 702.154c's "enlists" is GameEvent.Enlisted, written at the tap, which
        -- Guardian of New Benalia's trigger reads; the scenario
        -- guardian-of-new-benalia-scries-2-when-it-enlists-a-creature proves it.
        --
        -- That event is also what CR 702.154b's linked triggered ability watches
        -- (Parun.Engine.Keyword.enlist), so it triggers only where the tap
        -- happened (CR 607.2h).
        enlisted <- fmap Foldable.concat . Traversable.for attacking $ \oid -> do
          gsEnlist <- State.get
          let instances = Map.findWithDefault 0 Keyword.Enlist (Projection.keywordsOf oid gsEnlist)
          fmap Maybe.catMaybes . Traversable.for (List.genericReplicate instances ()) $ \() -> do
            g <- State.get
            let you = attackerOf oid
                grants = Projection.controlGrants g
                pcs = Projection.projectAll g
                enlistable cid =
                  Foldable.notElem cid attacking
                    && Set.member cid (GameState.battlefield g)
                    && fmap Object.tapped (Game.lookupObject cid g) == Just TapState.Untapped
                    && Event.tapPermitted TapCause.OtherTap cid g
                    && Summoning.settledOrHastyGiven pcs you cid g
                    && isCreatureObjectGiven pcs cid g
                enlistCandidates = filter enlistable (Projection.controlsGiven grants you g)
            -- Reject-not-repair, Parun.Engine.Cost's posture: an answer outside
            -- the offer taps nobody and enlists nothing.
            answer <- Game.mayChooseAmong (\enlistDecider who -> Prompt.ChooseEnlist enlistDecider who oid) you enlistCandidates
            Foldable.for_ answer $ \tapped -> do
              Event.tap TapCause.OtherTap you tapped
              State.modify' (Event.recordEvent (GameEvent.Enlisted Enlisted.MkEnlisted {Enlisted.enlister = oid, Enlisted.enlisted = tapped}))
            pure (fmap ((,) you) answer)
        gs1 <- State.get
        -- CR 508.1h: the total cost to attack is determined once and then LOCKED
        -- IN -- this `let`. Asking AttackCost.totalCost a second time is what the
        -- rule forbids, which is why that function leaves locking to its caller.
        -- One total per attacking player, over the creatures they control.
        let owed = fmap (\p -> (p, AttackCost.totalCost (Map.filterWithKey (\oid _ -> attackerOf oid == p) recorded) gs1)) side
        -- CR 508.1i's mana-ability window and CR 508.1j's all-costs-or-nothing
        -- payment are both Cost.payToll, which reverses the declaration back to
        -- `before` rather than spending half of it. Skipped outright when nothing
        -- is owed.
        --
        -- NO "will you pay?" prompt for the player who chose, and that is a rules
        -- reading rather than an elision: CR 508.1j is unconditional once the
        -- creatures are chosen, and CR 508.1d's excuse from paying is exercised
        -- one step earlier, by NOT DECLARING the creature. A payer who did not
        -- choose is asked (payTolls).
        paid <- payTolls perform (partChooser parts pid) before (exerted <> enlisted) owed
        if not paid
          then do
            -- CR 508.1's preamble: the declaration is illegal and CR 734.1
            -- reverses it, which Cost.payToll has done -- back to `before`, less
            -- whatever the payers kept of their mana windows and any card a toll
            -- milled. Reachable by an ordinary player who declares more attackers
            -- than they can pay for.
            --
            -- And then the declaration is made again, normally a smaller attack
            -- the player can afford. CombatEffectSpec's "CR 508.1 the rewound
            -- declaration is made again: two Pikers under a Ghostly Prison
            -- become one" is the proof; the case beside it is what a repeated
            -- answer does instead.
            --
            -- A REPEATED declaration that is not paid for, its payer refusing
            -- again (payTolls), degrades to forcedAttackDeclaration as an
            -- illegal repeat does, so CR 508.1d's requirements still hold. That
            -- declaration owes no toll, the ceiling ranging over free
            -- announcements only, so `forced` cannot come back here.
            --
            -- The chooser asked again is told why (Bookkeeping.undone).
            Monad.unless forced $ do
              Monad.when again (Foldable.for_ choosers (\chooser -> Game.noteUndoing chooser Undoing.UnpaidCost))
              attemptAttackDeclaration perform pid (Just parts) (not again) (if again then Set.insert proposal rejected else rejected)
          else
            -- CR 508.1k: each chosen creature STILL CONTROLLED by its attacking
            -- player becomes an attacking creature. After the payment, which is
            -- the rules' own order, and which can sacrifice a chosen creature
            -- (Ashnod's Altar, Exalted Dragon's land). One that left never
            -- attacked, so it leaves CR 508.1a's record too and every event
            -- below is over `survivors`
            -- (docs/decisions/attacks-alone-after-a-sacrificed-co-attacker.md).
            do
              gsPaid <- State.get
              let survivors = filter (\oid -> stillChosen (attackerOf oid) oid gsPaid) attacking
                  gone = Set.difference (Set.fromList attacking) (Set.fromList survivors)
                  kept = Map.restrictKeys recorded (Set.fromList survivors)
              State.modify' (attach kept banded)
              State.modify' $ \g ->
                g
                  { GameState.turn =
                      (GameState.turn g)
                        { TurnRegisters.combat = (TurnRegisters.combat (GameState.turn g)) {Combat.declaredAttackers = Set.difference (Combat.declaredAttackers (TurnRegisters.combat (GameState.turn g))) gone}
                        }
                  }
              -- CR 508.2b: the declaration is what abilities trigger on, and CR
              -- 508.3a scopes them to a creature DECLARED as an attacker -- one
              -- event per creature chosen HERE, and none for one put onto the
              -- battlefield attacking. Recorded after the record is written, so a
              -- trigger's intervening-if clause (CR 603.4) reads these creatures
              -- attacking.
              --
              -- The event also carries CR 506.5's count of this declaration, the
              -- same on every event of the batch, and CR 508.5's defending player,
              -- computed per creature because CR 508.5a resolves the phrase through
              -- what each creature is attacking -- which is CR 802.2a's narrowing,
              -- and the reason this is not one seat for the batch. A creature
              -- whose target names no player records no event: unreachable, every
              -- target here came from declarableTargets, and each of the three
              -- arms answers a player for one of those.
              --
              -- It carries CR 508.1b's announcement too, beside that player and
              -- not derived from it: rule 508.3a's second sentence asks what the
              -- creature was declared attacking, which for a battle is a
              -- permanent whose protector is the defending player (CR 310.9d).
              -- Parun.BattleSpec's "CR 508.3a whole card: Thrashing Frontliner
              -- declared at the Siege gets +1/+1" is what proves the two are read
              -- apart, its falsifier being the same board with the announcement
              -- aimed at the protector instead.
              --
              -- And each creature as it attacked, whose power a total-power
              -- attack trigger sums (Desert Were-Worm's ruling) and whose
              -- characteristics a CR 608.2i look-back reads: every survivor is a
              -- creature on the battlefield, so the snapshot always exists.
              State.modify'
                ( \g ->
                    let declared = Natural.length survivors
                        record h oid = Maybe.fromMaybe h $ do
                          t <- Map.lookup oid kept
                          d <- Defender.playerOf Projection.viewWithLastKnownAnywhere t g
                          snapshot <- Projection.objectSnapshot oid g
                          pure (Event.recordEvent (GameEvent.AttackerDeclared (AttackerDeclared.MkAttackerDeclared oid d t declared (attackerOf oid) snapshot)) h)
                     in Foldable.foldl' record g survivors
                )
              -- CR 508.3e's arity, which is the declaration's rather than the
              -- creature's: one event per DISTINCT (attacking player, target)
              -- pair, so a player five creatures were sent at was attacked once by
              -- each attacking player. A Set is what makes that structural, and it
              -- orders the batch deterministically besides. The attacking player
              -- is the creature's controller: CR 805.10a makes each player on the
              -- active team one.
              --
              -- One event group, since CR 805.10b's combined attack is one
              -- declaration: CR 508.3b's "is attacked" collapses the group to one
              -- trigger per target (Parun.Engine.Event.Trigger.batchScoped).
              --
              -- After the per-creature batch above, since CR 508.2b puts every
              -- trigger from this declaration on the stack together and the order
              -- they triggered in does not matter.
              State.modify'
                ( \g ->
                    let attacked = Set.fromList (Maybe.mapMaybe (\oid -> fmap ((,) (attackerOf oid)) (Map.lookup oid kept)) survivors)
                     in Event.simultaneouslyPure (\g1 -> Foldable.foldl' (\h (p, t) -> Event.recordEvent (GameEvent.BecameAttacked (BecameAttacked.MkBecameAttacked p t)) h) g1 (Set.toList attacked)) g
                )
              -- CR 508.3d's arity, which is neither of the two above: the
              -- DECLARATION's, so one event however many creatures were named and
              -- however many things they were sent at -- per attacking player,
              -- whom rule 508.3d's "[a player]" names, and CR 805.10a makes each
              -- player on the active team one.
              --
              -- Only for a player who declared one or more creatures, which is
              -- rule 508.3d's "one or more creatures": a player who declined has
              -- not attacked, and this block is reached with `survivors` empty
              -- whenever the whole side did. Proved
              -- by Parun.EventTriggerSpec's Avatar Roku, Firebender group, whose
              -- trigger targets nothing: dropping the guard adds six {R} on an
              -- empty declaration and shows as the wrong power. Boggart
              -- Prankster's board cannot see it, targeting an attacking Goblin
              -- that a declaration naming nobody does not supply, so CR 603.3d
              -- removes that trigger either way.
              --
              -- Last of the three, the batch above's reason: CR 508.2b puts every
              -- trigger from this declaration on the stack together.
              --
              -- One event group, the BecameAttacked batch's reason: CR 805.10b's
              -- combined attack is the team's one declaration, which a
              -- trigger on the whole of it reads once
              -- (Parun.Engine.Event.Binding.combinedDeclaration).
              State.modify'
                ( Event.simultaneouslyPure
                    (\g -> Foldable.foldl' (\h p -> Event.recordEvent (GameEvent.AttackersDeclared p) h) g (filter (\p -> Foldable.any ((== p) . attackerOf) survivors) side))
                )

-- CR 702.22c / 702.22d: whether these attackers may be declared one band --
-- two or more of them, all attacking the same thing, and either at most one
-- without banding (so at least one with it), or all of one [quality] with one of
-- them holding "bands with other [quality]".
legalBand :: Map.Map ObjectId.ObjectId AttackTarget.AttackTarget -> Set.Set ObjectId.ObjectId -> GameState.GameState -> Bool
legalBand recorded band gs =
  let members = Set.toList band
      withBanding = filter (\oid -> Projection.hasKeyword Keyword.Banding oid gs) members
      withOther = Foldable.any (\holder -> Foldable.any (\quality -> Foldable.all (ofQuality quality holder gs) members) (bandsWithOtherOf holder gs)) members
   in Set.size band >= 2
        && Foldable.all (\x -> Map.member x recorded) members
        && Foldable.length (ListUtils.nubOrd (Maybe.mapMaybe (\x -> Map.lookup x recorded) members)) == 1
        && (Foldable.length members - Foldable.length withBanding <= 1 || withOther)

-- CR 508.1e: whether any band can be announced among these attackers -- a
-- creature with banding, or a [quality] creature with "bands with other
-- [quality]", and another creature attacking the same thing (of that quality,
-- for the second).
bandable :: Map.Map ObjectId.ObjectId AttackTarget.AttackTarget -> GameState.GameState -> Bool
bandable recorded gs =
  Foldable.any
    ( \(oid, target) ->
        let others = do
              (other, t) <- Map.toList recorded
              Monad.guard (other /= oid)
              Monad.guard (t == target)
              pure other
         in (Projection.hasKeyword Keyword.Banding oid gs && not (Foldable.null others))
              || Foldable.any (\quality -> ofQuality quality oid gs oid && Foldable.any (ofQuality quality oid gs) others) (bandsWithOtherOf oid gs)
    )
    (Map.toList recorded)

-- CR 701.43d / 508.1g: the exerts this attacker is offered, each by its
-- Exert.linked -- one per instance of the keyword whose gate, if any, it
-- matches, read from the holder as every keyword-borne Filter is (Combat
-- Celebrant's "if this creature hasn't been exerted this turn").
exertsOffered :: ObjectId.ObjectId -> GameState.GameState -> [Maybe AbilityName.AbilityName]
exertsOffered oid gs = do
  (Keyword.Exert exert, instances) <- Map.toList (Projection.keywordsOf oid gs)
  Monad.guard (maybe True (\gate -> ofQuality gate oid gs oid) (Exert.gate exert))
  List.genericReplicate instances (Exert.linked exert)

-- CR 702.22b: the qualities of this creature's "bands with other" abilities.
bandsWithOtherOf :: ObjectId.ObjectId -> GameState.GameState -> [Filter.Type.Filter Keyword.Keyword]
bandsWithOtherOf oid gs = do
  Keyword.BandsWithOther quality <- Map.keys (Projection.keywordsOf oid gs)
  pure quality

-- CR 702.22c: whether a creature is a [quality] creature for the "bands with
-- other [quality]" of `holder`, read from the holder as every keyword-borne
-- Filter is.
ofQuality :: Filter.Type.Filter Keyword.Keyword -> ObjectId.ObjectId -> GameState.GameState -> ObjectId.ObjectId -> Bool
ofQuality quality holder gs oid =
  Filter.matches (Projection.sourceContext gs (Projection.controllerOf holder gs) holder) (Projection.viewOfObject oid gs) quality

-- CR 702.22j / 702.22k: the creatures among these whose "bands with other
-- [quality]" counts -- each a [quality] creature, with another [quality]
-- creature among them.
bandingWithOther :: [ObjectId.ObjectId] -> GameState.GameState -> [ObjectId.ObjectId]
bandingWithOther creatures gs =
  filter
    (\holder -> Foldable.any (\quality -> ofQuality quality holder gs holder && Foldable.any (\other -> other /= holder && ofQuality quality holder gs other) creatures) (bandsWithOtherOf holder gs))
    creatures

-- CR 702.22h: a block declaration with each blocker's attackers widened to
-- their bands -- blocking one member blocks every member still attacking.
withBands :: Combat.Combat -> Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId) -> Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId)
withBands c = fmap (\attackers -> Set.union attackers (Set.unions (fmap (\x -> Game.bandmatesOf x c) (Set.toList attackers))))

-- CR 508.1k / 509.1g: whether a creature chosen under `who` still joins combat
-- once its declaration's costs are paid: on the battlefield and still controlled
-- by `who`. A cost can sacrifice it (Ashnod's Altar).
stillChosen :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
stillChosen who oid gs = Set.member oid (GameState.battlefield gs) && Projection.controllerOf oid gs == Just who

-- CR 508.1j / 509.1f: pay each player's locked-in toll, in `owed`'s order,
-- all or nothing -- a failed payment rewinds to `before` (Cost.payToll), which
-- also undoes the payments ahead of it, less what CR 734.1 lets each player keep
-- or forbids reversing: those payments' mana windows and library moves ride
-- along to it. Each player pays for the creatures they control, which only a
-- shared team's declaration can split (CR 805.10b / 805.10d). A player owing
-- nothing is not asked.
--
-- `handed` names, for each payer, the player another's declaration of their
-- creatures was handed to (Master Warcraft, Odric, Master Tactician, Invasion
-- Plans). Each payer other than them is first asked
-- whether they pay each charge, and a refusal reverses the declaration like an
-- unpayable toll: the Odric ruling "its controller can choose to pay that cost
-- or not", the chooser then proposing again. Asked before anyone pays, so a
-- refusal undoes no payment.
--
-- `held` is Cost.payToll's, each permanent beside the player whose CR 508.1g
-- cost it paid: the permanents those costs were paid with at the choice. Each
-- payer's window answers for their own only, so an earlier payer's toll
-- sacrificing theirs (CR 508.1j, any order) refuses no later one. A block's is
-- empty, CR 509.1 having no optional costs.
payTolls :: ManaAbilityPerformer.ManaAbilityPerformer -> (PlayerId.PlayerId -> Maybe PlayerId.PlayerId) -> GameState.GameState -> [(PlayerId.PlayerId, ObjectId.ObjectId)] -> [(PlayerId.PlayerId, [(ObjectId.ObjectId, Cost.Type.Cost Keyword.Keyword)])] -> Game.Type.Game Bool
payTolls perform handed before held charged =
  let consents asks = case asks of
        [] -> pure True
        (payer, (source, cost)) : rest -> do
          now <- State.get
          answer <- Game.choose (Prompt.ChooseToPay (Decide.deciderFor payer now) payer source PayOffer.CombatToll cost Seq.empty)
          if answer == PaymentDecision.Pays then consents rest else pure False
      go earlier owed = case owed of
        [] -> pure True
        (payer, charges) : rest
          | Foldable.null charges -> go earlier rest
          | otherwise ->
              Cost.payToll
                perform
                before
                ( Set.fromList
                    (fmap snd (filter (\(p, _) -> p == payer) held))
                )
                earlier
                payer
                charges
                >>= maybe (pure False) (\x -> go x rest)
   in do
        gs <- State.get
        -- CR 118.3: only a payer who CAN pay the whole toll is asked; one who can't
        -- has nothing to decide, and the payment below fails for them.
        let affords payer charges = not (Foldable.null charges) && tollPayable payer charges gs
        agreed <-
          consents
            ( do
                (payer, charges) <- charged
                Just chooser <- [handed payer]
                Monad.guard (payer /= chooser)
                Monad.guard (affords payer charges)
                charge <- charges
                pure (payer, charge)
            )
        if agreed then go [] charged else False <$ Cost.restoreKeepingLibraryActions before

-- CR 118.3: can this player pay these charges together, as Cost.payToll
-- pools them, in the order CR 508.1j and CR 509.1f leave them? Nothing owed is
-- always paid.
tollPayable :: PlayerId.PlayerId -> [(ObjectId.ObjectId, Cost.Type.Cost Keyword.Keyword)] -> GameState.GameState -> Bool
tollPayable payer charges gs = case charges of
  [] -> True
  (source, first) : rest -> Cost.canPayToll payer source (Foldable.foldl' Cost.plus first (fmap snd rest)) gs

-- CR 508.1a / 509.1a / 701.38a: the player one row handing a choice on names,
-- Nothing where that leaves the declarer or voter choosing.
--
-- A row naming its controller, CR 109.5's "you", whose controller has left the
-- game is CR 800.4g's object requiring a departed player to choose, and that
-- rule's reassigner is the object's controller, the same departed player. So CR
-- 800.4h hands THAT choice -- who makes the handed one -- to the next player in
-- turn order, who names any player still in the game. Nobody left to ask
-- leaves the declarer or voter choosing.
--
-- A row naming a role names its holder, Invasion Plans' attacking player (CR
-- 506.2). Where shared team turns make several (CR 805.10a), CR 805.10c has the
-- row's controller, or CR 800.4h's next player, choose one, among those within
-- the chooser's range (CR 801.5a). The range-of-influence scenario "CR 801.5a /
-- 805.10c Invasion Plans' controller names only an attacking player within
-- range" proves the cut. None in range is unreachable: Emperor's two
-- contiguous teams put an attacking player in every seat's range.
--
-- Unprinted: a row naming the defending player. Parun.CardSpec's "CR 509.1a no
-- card hands a combat declaration to the defending player" keeps it out of
-- card data.
rowChooser :: HandedChoice.HandedChoice -> RowSource.RowSource -> PlayerEffect.Type.PlayerEffect -> Game.Type.Game (Maybe PlayerId.PlayerId)
rowChooser choice source effect = do
  gs <- State.get
  case (RowSource.object source, RowSource.controller source, PlayerEffect.handedBy choice effect) of
    (Just oid, Just you, Just chooser) ->
      let living = Game.stillPlaying gs
          asker = if Foldable.elem you living then Just you else Game.ruleChooser gs you
       in case chooser of
            Nothing ->
              if Foldable.elem you living
                then pure (Just you)
                else case asker of
                  Nothing -> pure Nothing
                  Just next -> Players.chooseOne next oid Nothing (Players.offer next gs PlayerRelation.AnyPlayer)
            Just role -> case filter (\x -> Foldable.elem x living) (Turn.roleHolders role gs) of
              [] -> pure Nothing
              [one] -> pure (Just one)
              several -> case asker of
                Nothing -> pure Nothing
                Just asking -> Players.chooseOne asking oid Nothing (filter (\x -> Game.inRangeOf asking x gs) several)
    _ -> pure Nothing

-- The player the declaration of `payer`'s creatures was handed to, when it is
-- not `pid`'s own: the chooser of `payer`'s part (declarationParts).
partChooser :: [(PlayerId.PlayerId, [PlayerId.PlayerId])] -> PlayerId.PlayerId -> PlayerId.PlayerId -> Maybe PlayerId.PlayerId
partChooser parts pid payer = case Foldable.find (Foldable.elem payer . snd) parts of
  Just (chooser, _) | chooser /= pid -> Just chooser
  _ -> Nothing

-- CR 508.4: a creature put onto the battlefield attacking has its controller
-- choose what it is attacking as it enters. Resolve calls this for each permanent
-- an effect's EntryRiders say is attacking, and for each creature an effect
-- states is attacking a specified player; joinAttack, for one it states is
-- attacking what a player chooses.
--
-- The creature was never DECLARED, and this function's whole difference from
-- declareAttackers follows: neither GameEvent.AttackerDeclared nor
-- GameEvent.BecameAttacked, so CR 508.3a's exclusion and rule 508.3b's last
-- sentence both hold by construction; no tapping, CR 508.1f tapping what is
-- declared;
-- and none of canAttack's questions, per CR 508.4c.
--
-- The guards are the ways the rules say the creature enters WITHOUT being an
-- attacking creature -- CR 506.3a, CR 506.3b, CR 506.3c / CR 508.4a, CR 506.3f,
-- and an empty Defender.defendingPlayers -- each a silent no-op, which is what
-- those rules say. Parun.CombatSpec's Synthetic Siege Muster pair proves CR
-- 506.3f. CR 508.4a's remaining clauses need no check, attackTargets deriving
-- the offer from the board AT THIS MOMENT, and CR 508.4d holds by construction:
-- the creature gets no key in Combat.blockers.
--
-- CR 508.4's CHOICE is prompted per permanent over CR 508.1b's candidates -- CR
-- 802.3's every defending player within its controller's reach (CR 801.3)
-- included, this being the same announcement -- which Hanweir Garrison's and
-- Meandering Towershell's rulings both require; elided at one candidate.
--
-- `choice` is rule 508.4's parenthetical and rule 702.116a's narrowing, over the
-- one candidate list: `Specified` is an effect that says what the creature
-- attacks (CR 702.49c) and asks nobody, and a specified target outside the
-- candidates is CR 508.4a's no-op, the candidates being exactly the players,
-- planeswalkers and battles that rule still allows. Parun.ActivateSpec's
-- Ninjutsu group proves a ninja takes the returned creature's planeswalker.
putOntoBattlefieldAttacking :: AttackChoice.AttackChoice -> ObjectId.ObjectId -> Game.Type.Game ()
putOntoBattlefieldAttacking choice oid = do
  -- CR 508.4e: this effect's specification applies to the entry whatever a
  -- queued EntryRewrite.EntersAttacking (Kira Nerys, Firebrand) would add, so
  -- that row's own CR 508.4 choice is spent here, met or failed (CR 508.4a).
  -- data/scenarios/activate/cr-508-4e-the-ninja-is-not-attacking-under-kira-nerys-when-the-pikers-jace-has-left.json
  -- proves a ninja whose planeswalker left enters unattacking under Kira.
  State.modify' (\g -> g {GameState.stored = (GameState.stored g) {StoredEffects.pendingEntryEffects = fmap (\pending -> if PendingEntryEffect.object pending == oid then pending {PendingEntryEffect.attacking = False} else pending) (StoredEffects.pendingEntryEffects (GameState.stored g))}})
  gs <- State.get
  let c = TurnRegisters.combat (GameState.turn gs)
      -- CR 801.3 / 508.4: under shared team turns, only the targets within
      -- the creature's own controller's reach.
      targets = filter (withinControllerReach oid gs) (declarableTargets gs)
      -- CR 702.116a's "that player or a planeswalker they control", narrowing
      -- the CR 508.4 candidates above rather than the board: a planeswalker no
      -- defending player controls is not among them to begin with, and a battle
      -- that seat protects is not "a planeswalker they control". An empty
      -- narrowing takes CR 508.4a's no-op below, by analogy, the creature
      -- entering unattacking
      -- (docs/decisions/whether-a-myriad-token-attacks-an-opponent-who-is-not-a-defending-player.md).
      narrowed = case choice of
        AttackChoice.Any -> targets
        AttackChoice.Specified _ -> targets
        AttackChoice.Under pid ->
          filter
            ( \target -> case target of
                AttackTarget.OfPlayer p -> p == pid
                AttackTarget.OfPlaneswalker walker -> Projection.controllerOf walker gs == Just pid
                AttackTarget.OfBattle _ -> False
            )
            targets
  case (NonEmpty.nonEmpty narrowed, Projection.controllerOf oid gs) of
    (Just options, Just controller)
      | Set.member oid (GameState.battlefield gs),
        -- CR 506.3a
        isCreatureObject oid gs,
        -- CR 506.3f
        not (Projection.isBattleOf oid gs),
        -- CR 506.3b / CR 506.2: the attacking player is the active player,
        -- and under the shared team turns option each active player (CR
        -- 805.10a)
        Turn.isActive gs controller -> do
          -- CR 508.4's chooser is the creature's controller, whom the guard above
          -- makes the attacking player -- which is what lets CR 508.1b's
          -- announcement and this one share a prompt.
          mTarget <- case choice of
            AttackChoice.Any -> fmap Just (announceAttackTarget controller oid options)
            -- The narrowing above already cut `options` to this seat's subjects,
            -- so CR 702.116a's choice is the same announcement over fewer of
            -- them -- elided, like every other, at one candidate.
            AttackChoice.Under _ -> fmap Just (announceAttackTarget controller oid options)
            AttackChoice.Specified target -> pure (if Foldable.elem target (NonEmpty.toList options) then Just target else Nothing)
          Foldable.for_ mTarget $ \target ->
            State.put
              gs
                { GameState.turn =
                    (GameState.turn gs)
                      { TurnRegisters.combat =
                          c
                            { Combat.attackers = Map.insert oid target (Combat.attackers c),
                              -- CR 506.4's comparand: this is where the creature joins
                              -- combat.
                              Combat.joinedUnder = Map.insert oid controller (Combat.joinedUnder c),
                              -- CR 802.2a's third sentence, declareAttackers' write on
                              -- the CR 508.4 road: this is where THIS creature joins
                              -- combat, so this is the seat rule 802.2a remembers for
                              -- it, whatever seat an earlier attacker recorded for the
                              -- same permanent.
                              Combat.attackedUnder =
                                Maybe.maybe
                                  (Combat.attackedUnder c)
                                  (\seat -> Map.insert oid seat (Combat.attackedUnder c))
                                  (Defender.playerOf Projection.viewWithLastKnownAnywhere target gs),
                              -- CR 506.4's controller clause for a battle, on the CR
                              -- 508.4 road: THIS creature joins combat now, so the seat
                              -- it compares against is who controls the battle now --
                              -- whatever seat an earlier attacker recorded for it.
                              -- Parun.BattleSpec's Ninja against Word of Seizing proves it.
                              Combat.attackedControlledBy =
                                Maybe.maybe
                                  (Combat.attackedControlledBy c)
                                  (\seat -> Map.insert oid seat (Combat.attackedControlledBy c))
                                  (attackedBattleController target gs),
                              -- CR 508.8's SECOND clause, written inside the guards rather
                              -- than in Resolve's Create arm: CR 506.3a-c and CR 508.4a
                              -- each let the permanent enter without ever becoming an
                              -- attacking creature.
                              Combat.attacked = Set.insert target (Combat.attacked c)
                            }
                      }
                }
    _ -> pure ()

-- CR 508.4's second sentence for a creature already on the battlefield
-- (Tahngarth, First Mate): an effect states it is attacking what `chooser`
-- picks among the players and planeswalkers `alongside`'s attacking creatures
-- are attacking -- no battle, the card printing "a player or planeswalker".
-- That pick is the effect specifying, so putOntoBattlefieldAttacking takes it
-- as Specified and carries the rest: its guards (CR 506.3f being CR 506.3g's
-- no-op too), CR 508.4b, and no event (the creature never "attacked").
--
-- The candidates are read off Combat.attackers as the effect resolves, so what
-- no creature attacks any more is none; through announceAttackTarget, elided at
-- one candidate, and a no-op at none.
joinAttack :: PlayerId.PlayerId -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
joinAttack chooser alongside oid = do
  gs <- State.get
  let attacked =
        ListUtils.nubOrd
          ( do
              (attacker, target) <- Map.toList (Combat.attackers (TurnRegisters.combat (GameState.turn gs)))
              Monad.guard (Projection.controllerOf attacker gs == Just alongside)
              Monad.guard
                ( case target of
                    AttackTarget.OfBattle _ -> False
                    _ -> True
                )
              pure target
          )
  Foldable.for_ (NonEmpty.nonEmpty attacked) $ \options -> do
    target <- announceAttackTarget chooser oid options
    putOntoBattlefieldAttacking (AttackChoice.Specified target) oid

-- CR 508.7: `chooser` may reselect what the attacking creature is attacking,
-- among the kinds of target `kinds` allows: Capricopian's "which player" or
-- Portal Mage's "which player or permanent". The candidates are CR 508.1b's
-- (declarableTargets) cut to its controller's reach (withinReach), which are
-- CR 508.7c-e's: the defending players are opponents of every attacking
-- player (CR 506.2, 805.10a) within range of influence (CR 801.3), and only
-- the chosen one under any option but attacking multiple players. Nothing
-- else is asked of them, CR 508.7b exempting the creature from the
-- declaration's requirements and restrictions, and nothing is paid. Its current target heads the offer as
-- the decline, which is indistinguishable from reselecting it (CR 508.7a);
-- elided at one candidate, and a no-op for a creature not attacking.
reselectAttack :: Set.Set AttackTargetKind.AttackTargetKind -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
reselectAttack kinds chooser oid = do
  gs <- State.get
  let allowed = filter (\target -> Set.member (Game.attackTargetKind target) kinds) (reselectableTargets oid gs)
  Foldable.for_ (Map.lookup oid (Combat.attackers (TurnRegisters.combat (GameState.turn gs)))) $ \current -> do
    target <- announceAttackTarget chooser oid (current :| List.delete current allowed)
    redirectAttack target oid

-- CR 508.7c-e: what an attacking creature may be moved onto. CR 508.7e: under
-- shared team turns, only the targets within its own controller's reach.
reselectableTargets :: ObjectId.ObjectId -> GameState.GameState -> [AttackTarget.AttackTarget]
reselectableTargets oid gs = filter (withinControllerReach oid gs) (declarableTargets gs)

-- CR 508.7: the attacking creature is attacking `target` from now on, asking
-- nobody: reselectAttack's rewrite, and the whole of an effect stating the
-- target (Portal Manipulator). A no-op for a creature not attacking, one already
-- attacking `target`, or a target outside reselectableTargets
-- (docs/decisions/whether-portal-manipulator-moves-attackers-onto-a-player-who-is-not-defending.md).
--
-- Only the attack's present is rewritten: what it is attacking, and the seats
-- recorded for it as it joined combat, which CR 508.5 and CR 802.2a move with
-- the target and CR 506.4 compares against from now on. Combat.declaredAttacked
-- and the rest of the declaration's history keep the declared choice (CR
-- 508.7a), and no event is recorded, the creature not having attacked again
-- (Capricopian's ruling that "whenever this creature attacks" does not
-- trigger).
--
-- An attack trigger on the stack follows its creature's defending player
-- (Event.Binding.reseatDefendingPlayer).
--
-- Its band moves with it (CR 702.22d, 702.22e):
-- docs/decisions/a-reselected-attacker-takes-its-band-along.md.
redirectAttack :: AttackTarget.AttackTarget -> ObjectId.ObjectId -> Game.Type.Game ()
redirectAttack target oid = do
  gs <- State.get
  Foldable.for_ (Map.lookup oid (Combat.attackers (TurnRegisters.combat (GameState.turn gs)))) $ \current ->
    Monad.when (target /= current && Foldable.elem target (reselectableTargets oid gs)) . State.modify' $ \g ->
      let seated = Defender.playerOf Projection.viewWithLastKnownAnywhere target g
          c = TurnRegisters.combat (GameState.turn g)
          moved = Set.insert oid (Game.bandmatesOf oid c)
          reseat seat m = Set.foldr (Map.alter (const seat)) m moved
       in maybe id (Event.Binding.reseatDefendingPlayer moved) seated $
            g
              { GameState.turn =
                  (GameState.turn g)
                    { TurnRegisters.combat =
                        c
                          { Combat.attackers = Map.union (Map.fromSet (const target) moved) (Combat.attackers c),
                            Combat.attackedUnder = reseat seated (Combat.attackedUnder c),
                            Combat.attackedControlledBy = reseat (attackedBattleController target g) (Combat.attackedControlledBy c),
                            -- Written afresh by noteAttackingNothing, as on the
                            -- declaration's road.
                            Combat.attackedProtectedBy = Map.withoutKeys (Combat.attackedProtectedBy c) moved,
                            -- CR 506.4c: they are attacking something again.
                            Combat.attackingNothing = Set.difference (Combat.attackingNothing c) moved
                          }
                    }
              }

-- CR 509.4: a creature put onto the battlefield blocking. `choice` is the
-- rule's two readings: SpecifiedAttacker is the parenthetical, which asks
-- nobody, and AnyAttacker is the main clause, prompted per permanent over the
-- attackers CR 506.3e leaves it able to block -- those attacking its controller,
-- a planeswalker they control or a battle they protect -- and elided at one
-- candidate; with none it enters unblocking, CR 506.3e's no-op.
-- data/scenarios/combat-cost's Synthetic Sudden Interposition scenario proves
-- the prompt and its filter.
--
-- putOntoBattlefieldAttacking's twin, and its difference from
-- attemptBlockDeclaration is the same shape as that function's from
-- declareAttackers. The creature was never DECLARED, so:
--
--   * no GameEvent.BlocksDeclared is recorded, which is CR 509.3a's last
--     sentence ("It won't trigger if the creature is put onto the battlefield
--     blocking"), and the GameEvent.BecameBlocking that IS recorded carries
--     BlockProducer.PutOntoBattlefield, which is CR 509.3b's identical last
--     sentence: rule 509.3d's "In addition, it will trigger if a creature is put
--     onto the battlefield blocking that creature" is why the event is recorded
--     at all, and that producer is what keeps rule 509.3b off it;
--   * no CR 509.1b restriction and no CR 509.1c requirement is checked, and
--     canBlock is never asked, per CR 509.4b in as many words -- so a Saproling
--     put onto the battlefield blocking a flier really does block it,
--     CR 702.9b's restriction being one of those;
--   * nothing is tapped and nothing is required to be untapped, CR 509.1a's
--     condition belonging to the declaration CR 509.4b exempts this creature
--     from.
--
-- GameEvent.AttackerBlocked IS recorded, and that is CR 509.3c's third producer:
-- "It will also trigger if that creature becomes blocked by an effect or by a
-- creature that's put onto the battlefield as a blocker, but only if the
-- attacking creature was an unblocked creature at that time." The clause after
-- the comma is `wasBlocked`, read off Combat.blockers before the write. CR
-- 509.3c and not CR 509.1h is the authority: rule 509.1h is worded about
-- creatures DECLARED as blockers, which this creature is not.
--
-- The guards are the ways the rules say the creature enters WITHOUT ever being a
-- blocking creature, each a silent no-op because that is what those rules say:
-- CR 506.3a (not a creature), CR 506.3f (also a battle), CR 509.4a's first
-- clause (the named creature is no longer attacking), and CR 506.3e / CR
-- 509.4a's second clause -- which is Defender.playerOfAttacker, that function
-- answering CR 508.5's three cases and so exactly rule 506.3e's "attacking the
-- entering creature's controller, a planeswalker that player controls, or a
-- battle that player protects". Parun.CombatSpec's Synthetic Siege Muster pair
-- proves CR 506.3f.
--
-- The last two guards are `blockable`. On the AnyAttacker road the second is the
-- candidate filter, which the Synthetic Sudden Interposition case proves. On the
-- SpecifiedAttacker road both are REGRESSION FENCES rather than proved
-- behaviour: no specifying producer can reach them. Flash Foliage's target slot
-- is Filter.IsAttackingPlayer You, which is STRICTLY NARROWER than rule 506.3e's three cases -- it admits only a
-- creature attacking the caster themselves, never one attacking a planeswalker
-- they control -- and it is re-read at CR 608.2b; Aetherplasm's slot is the
-- attacker its own blocking trigger bound, which CR 509.1a already had attacking
-- that same defending player, a planeswalker they control or a battle they
-- protect -- rule 506.3e's three cases exactly. So no board reaches this function
-- with an attacker that has left combat or one attacking somebody else: the
-- second is reachable in principle now that CR 802.2 gives a combat several
-- defending players, but Aetherplasm's own trigger still binds an attacker its
-- controller was allowed to block; the first needs a card that removes the
-- target from combat between targeting and resolution.
putOntoBattlefieldBlocking :: BlockChoice.BlockChoice -> ObjectId.ObjectId -> Game.Type.Game ()
putOntoBattlefieldBlocking choice oid = do
  start <- State.get
  let blockable controller attacker =
        -- CR 509.4a's first clause
        Map.member attacker (Combat.attackers (TurnRegisters.combat (GameState.turn start)))
          -- CR 506.3e / CR 509.4a's second clause
          && Defender.playerOfAttacker Projection.viewWithLastKnownAnywhere attacker start == Just controller
  case Projection.controllerOf oid start of
    Just controller
      | Set.member oid (GameState.battlefield start),
        -- CR 506.3a
        isCreatureObject oid start,
        -- CR 506.3f
        not (Projection.isBattleOf oid start) -> do
          mAttacker <- case choice of
            BlockChoice.SpecifiedAttacker attacker -> pure (if blockable controller attacker then Just attacker else Nothing)
            -- Through Game.chooseAmong, announceAttackTarget's posture.
            BlockChoice.AnyAttacker -> Game.chooseAmong (\decider who pool -> Prompt.ChoosePermanent decider who oid pool Seq.empty Nothing) controller (filter (blockable controller) (Map.keys (Combat.attackers (TurnRegisters.combat (GameState.turn start)))))
          -- CR 702.22h: blocking one member of a band blocks every member.
          Foldable.for_ mAttacker $ \attacker ->
            Foldable.for_ (attacker : Set.toList (Game.bandmatesOf attacker (TurnRegisters.combat (GameState.turn start)))) (enterBlocking controller oid)
    _ -> pure ()

-- putOntoBattlefieldBlocking's write, once the attacker is settled.
enterBlocking :: PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Game.Type.Game ()
enterBlocking controller oid attacker = do
  gs <- State.get
  let c = TurnRegisters.combat (GameState.turn gs)
  -- CR 509.3c's "was an unblocked creature at that time", read BEFORE the
  -- write below, and CR 509.3e's comparand read at the same moment: the
  -- creatures blocking this attacker before this one joined them. The two
  -- are not the same question, rule 509.1h leaving an attacker blocked by
  -- an EMPTY set.
  let wasBlocked = Map.member attacker (Combat.blockers c)
      before = Map.findWithDefault Set.empty attacker (Combat.blockers c)
  State.put
    gs
      { GameState.turn =
          (GameState.turn gs)
            { TurnRegisters.combat =
                -- CR 509.3d: the attacker "becomes blocked by" this creature, though
                -- CR 509.4 says it never "blocked".
                noteBlockedBy (Map.singleton attacker (Set.singleton oid)) $
                  c
                    { -- insertWith and not adjust: the attacker this creature is
                      -- put onto the battlefield blocking need not have been
                      -- blocked already, so the key may be absent.
                      Combat.blockers = Map.insertWith Set.union attacker (Set.singleton oid) (Combat.blockers c),
                      -- CR 506.4's comparand: this is where the creature joins
                      -- combat.
                      Combat.joinedUnder = Map.insert oid controller (Combat.joinedUnder c)
                    }
            }
      }
  -- CR 509.3d's third producer, in that rule's own words: "In addition,
  -- it will trigger if a creature is put onto the battlefield blocking
  -- that creature." No guard of its own -- the rule states none, where
  -- its "an effect causes a creature to block" clause carries one --
  -- and unconditional on wasBlocked, since another creature already
  -- blocking this attacker does not make this creature's arrival any
  -- less a blocker for it.
  --
  -- The producer is CR 509.4's exclusion: rule 509.3b reads the same
  -- event and must NOT fire off this one.
  --
  -- `wasBlocked` rides the event because no reader can re-derive it
  -- afterwards: the write above has already put this creature into the
  -- attacker's entry, and CR 509.1h lets that entry be an EMPTY set for
  -- an attacker that is blocked all the same. CR 509.3e's filtered form
  -- is the reader.
  --
  -- `before` rides it for a stronger version of the same reason: several
  -- creatures can be put onto the battlefield blocking one attacker
  -- before any trigger is scanned, so the entry read at the scan holds
  -- the arrivals that came AFTER this one too. Both of rule 509.3e's
  -- forms read it.
  State.modify' (recordBecameBlocking (BecameBlocking.MkBecameBlocking oid attacker BlockProducer.PutOntoBattlefield wasBlocked before) oid attacker)
  -- CR 509.3c: the attacker became a blocked creature. The defending
  -- player rides the event as it does off the declaration; the guard
  -- above has already settled that it is this creature's controller.
  --
  -- Blocked by this ONE creature, and that is not a shortcut: this event is
  -- withheld unless the attacker was unblocked, so the arrival that
  -- records it is the only creature blocking the attacker at the moment
  -- it becomes blocked. A doubled arrival's second token joins AFTER
  -- this becoming, and CR 509.3e's count reads that off its own
  -- GameEvent.BecameBlocking instead.
  Monad.unless wasBlocked $
    State.modify' (Event.recordEvent (GameEvent.AttackerBlocked (AttackerBlocked.MkAttackerBlocked attacker controller (Set.singleton oid))))

-- CR 509.1 / CR 802.4: each defending player declares blockers, in APNAP order
-- (CR 101.4) -- the order Defender.defendingPlayers already comes back in. One
-- player is the ordinary game and needs no special case. Under the shared team
-- turns option the defending team declares one combined block (CR 805.10d),
-- which its primary player makes (CR 805.2).
--
-- CR 310.9c needs no clause of its own: this asks each defending player about
-- their own attackers and nobody else's, and attackableBattles admits a battle
-- only when that player is its protector. Parun.BattleSpec's pair of CR 310.9c
-- cases is the proof.
--
-- No still-playing guard: at three or more seats CR 800.4a has removed a departed
-- player's objects, so legalBlockers finds nothing. At two seats CR 800.4a never
-- runs (CR 800.1), but CR 104.2a has ended the game, which Engine.playGame's loop
-- reads before calling this again.
declareBlockers :: ManaAbilityPerformer.ManaAbilityPerformer -> Game.Type.Game ()
declareBlockers perform = do
  -- CR 506.8b's boundary, raised BEFORE the short-circuit below and before any
  -- prompt, the rule opening the window "regardless of whether any blockers are
  -- actually declared". Turn.afterBlockersDeclared is the reader.
  --
  -- The PLACEMENT is a regression fence rather than proved behaviour: moving this
  -- line inside the guard below leaves the suite green, no board in the pool
  -- reaching this step with nothing attacking.
  State.modify' $ \g ->
    g
      { GameState.turn =
          (GameState.turn g)
            { TurnRegisters.combat = (TurnRegisters.combat (GameState.turn g)) {Combat.blockersDeclared = True}
            }
      }
  start <- State.get
  let attacking = Map.keys (Combat.attackers (TurnRegisters.combat (GameState.turn start)))
  Monad.unless (Foldable.null attacking) $ do
    let declarers = ListUtils.nubOrd (fmap (Game.primaryOf start) (Defender.defendingPlayers start))
    -- CR 101.4 / Camouflage: every defending player divides before any pile is
    -- assigned or any blocker declared (pileBlocksFor).
    piled <- pileBlocksFor declarers
    -- CR 805.10c: each handing row's chooser is asked once per combat, so what
    -- one declarer's parts settle carries to the next (declarationParts).
    (_, declared) <-
      Foldable.foldlM
        ( \(settled, events) pid ->
            -- CR 802.4a: those creatures can block only creatures attacking that
            -- player, a planeswalker that player controls, or a battle that player
            -- protects -- which is attackersOn's list, and is the whole of `attacking`
            -- wherever one player defends. CR 805.10d widens it to the whole
            -- defending team's (blockScopeGiven).
            --
            -- A defending player with none of them is SKIPPED rather than asked. CR
            -- 509.1a's choice is "one creature for it to block that's attacking that
            -- player, a planeswalker they control, or a battle they protect", so with
            -- that list empty the empty declaration is the only legal one and there is
            -- nothing to ask. CR 802.2 makes this ordinary at three or more seats:
            -- every opponent defends, and only the ones a creature was aimed at have
            -- an attacker on them.
            case Foldable.concatMap (\x -> attackersOn x start) (sideOf pid start) of
              [] -> pure (settled, events)
              theirs -> do
                now <- State.get
                (parts, settled') <- declarationParts CombatDeclaration.Blockers settled pid (fmap ((\oid -> blockerOf pid oid now) . fst) (declarableBlockers pid now))
                made <- attemptBlockDeclaration perform pid parts theirs Set.empty
                pure (settled', events <> made)
        )
        (piled, [])
        declarers
    -- CR 509.1 / 101.4: every defending player's blocks happen simultaneously
    -- once all have declared, so their events are one Parun.Types.EventGroup,
    -- which CR 603.2c's batch reading needs: Neyith of the Dire Hunt's "one or
    -- more creatures you control ... become blocked" fires once however many
    -- players blocked. Recorded after the fold, not bracketed around it, since
    -- a cost to block is paid within it (CR 509.1f) and is no part of the blocks.
    -- data/scenarios/card-trigger/neyith-of-the-dire-hunt-draws-once-for-blocks-by-two-defending-players.json
    -- proves it.
    State.modify' (Event.simultaneouslyPure (\g -> Foldable.foldl' (flip Event.recordEvent) g declared))
    State.modify' (setPileBlocks Nothing)
    -- CR 509.1h's other half, performed once CR 509.1g has assigned the blockers:
    -- every attacking creature the declaration named no blockers for became an
    -- UNBLOCKED creature. AttackTrigger.Unblocked is the reader.
    --
    -- OUTSIDE the loop above, and the placement is the point: that loop is guarded
    -- four times over -- `attacking`, the defending player, the attackers on that
    -- player, and attemptBlockDeclaration's own candidate check -- and a board
    -- where nobody can block trips all of them --
    -- exactly the board on which every attacker is unblocked. Rule 509.1h carries
    -- no such condition.
    --
    -- Recorded ONCE and never sampled again -- the rule's last sentence keeps an
    -- attacker blocked after every creature blocking it leaves combat, and
    -- TriggerSpec's "losing every blocker does not make the Eternal unblocked"
    -- proves that timing. Testing the KEY rather than the set is isBlocked's own
    -- reading, but a regression fence here: swapping the two leaves the suite
    -- green.
    --
    -- Each event carries CR 508.5's defending player for that attacker, read
    -- and defaulted as becomeBlocked reads it; Parun.KeywordTriggerSpec's
    -- three-seat Abyssal Nightstalker case proves the per-attacker read. One
    -- event group, since the attackers become unblocked together (CR 509.1h).
    State.modify' $ \g ->
      let c = TurnRegisters.combat (GameState.turn g)
          unblocked = filter (\oid -> not (Map.member oid (Combat.blockers c))) (Map.keys (Combat.attackers c))
          record h oid = case Defender.playerOfAttackerOrFirst Projection.viewWithLastKnownAnywhere oid g of
            Nothing -> h
            Just defending -> Event.recordEvent (GameEvent.AttackerUnblocked (AttackerUnblocked.MkAttackerUnblocked oid defending)) h
       in Event.simultaneouslyPure (\g1 -> Foldable.foldl' record g1 unblocked) g

-- CR 509.1 / 700.3 / Camouflage: where an effect makes a declarer's blockers
-- from piles, each defending player on that declarer's side divides the
-- creatures they control into one pile per creature attacking them (CR
-- 805.10e: "for whom that player is the defending player"), and those piles
-- are assigned to those attackers at random, which asks no player
-- (Game.drawDistinct). CR 101.4: the division is each player's simultaneous
-- choice, so every player divides, in APNAP order, before any pile is assigned
-- or blocker declared (CR 802.4). Combat.pileBlocks records every assignment
-- for blockScopeGiven and blockCeilingGiven, which turn it into each
-- declaration's bounds; the blockers are disjoint across players. Answers each
-- handing row's chooser asked while dividing (pileChooser), for declarationParts to
-- reuse: a row handing the declarations on settles its chooser once for the
-- combat (CR 805.10c's one attacking player, CR 805.10d's one combined block),
-- however many players it decides for. The Camouflage scenario "CR 805.10c /
-- 805.10d Invasion Plans over Camouflage asks for the attacking player once"
-- proves it, and declareBlockers carries the memo on to declarationParts.
pileBlocksFor :: [PlayerId.PlayerId] -> Game.Type.Game (Map.Map RowSource.RowSource (Maybe PlayerId.PlayerId))
pileBlocksFor declarers = do
  start <- State.get
  let piled = Maybe.mapMaybe (\pid -> fmap ((,) pid . RowSource.object . fst) (PlayerEffect.choiceRow (== PlayerEffect.Type.BlocksFromPiles) pid start)) declarers
  (divided, settled) <-
    Foldable.foldlM
      ( \(acc, memo) (p, piler) -> do
          let attacking = attackersOn p start
          (chooser, memo') <- pileChooser memo p
          piles <- dividePiles chooser p attacking
          -- CR 608.2i: the spell whose row this is had the chooser make them.
          Monad.unless (Foldable.all Set.null piles) $
            Foldable.for_ piler (State.modify' . Event.recordInstructed InstructedAct.GroupIntoPile (Just chooser))
          pure (acc <> [(piles, attacking)], memo')
      )
      ([], Map.empty)
      (Foldable.concatMap (\(x, piler) -> fmap (\p -> (p, piler)) (sideOf x start)) piled)
  assigned <- Traversable.for divided $ \(piles, attacking) -> do
    order <- Game.drawDistinct Prompt.RandomObject (List.genericLength attacking) attacking
    pure (Map.unionsWith (<>) (fmap (\(pile, attacker) -> Map.fromSet (const (Set.singleton attacker)) pile) (zip piles order)))
  Monad.unless (Foldable.null piled) $ State.modify' (setPileBlocks (Just (Map.unionsWith (<>) assigned)))
  pure settled

-- CR 613.11 / 509.1a: who divides `p`'s creatures into piles -- `p`, as
-- Camouflage says, unless a later row hands `p`'s choice of blockers to its
-- controller (Odric, Master Tactician), applying after the piles' row in
-- timestamp order (docs/decisions/camouflages-piles-are-block-requirements.md).
-- `settled` holds each handing row's chooser already asked this combat
-- (rowChooser), Nothing where it left the declarer choosing.
pileChooser :: Map.Map RowSource.RowSource (Maybe PlayerId.PlayerId) -> PlayerId.PlayerId -> Game.Type.Game (PlayerId.PlayerId, Map.Map RowSource.RowSource (Maybe PlayerId.PlayerId))
pileChooser settled p = Bifunctor.first (Maybe.fromMaybe p) <$> handedChooser (HandedChoice.Declaration CombatDeclaration.Blockers) settled p

-- CR 508.1a / 509.1a / 701.38a: the player the latest row handing `p`'s choice on
-- names (PlayerEffect.choiceRow, rowChooser), asked through `settled`. For
-- blockers, a later piles row overrides it (pileChooser). Nothing leaves the
-- choice where it was.
handedChooser :: HandedChoice.HandedChoice -> Map.Map RowSource.RowSource (Maybe PlayerId.PlayerId) -> PlayerId.PlayerId -> Game.Type.Game (Maybe PlayerId.PlayerId, Map.Map RowSource.RowSource (Maybe PlayerId.PlayerId))
handedChooser choice settled p = do
  gs <- State.get
  let handing = Maybe.isJust . PlayerEffect.handedBy choice
      piles effect = choice == HandedChoice.Declaration CombatDeclaration.Blockers && effect == PlayerEffect.Type.BlocksFromPiles
  case PlayerEffect.choiceRow (\effect -> handing effect || piles effect) p gs of
    Just (source, effect) | handing effect -> do
      chosen <- maybe (rowChooser choice source effect) pure (Map.lookup source settled)
      pure (chosen, Map.insert source chosen settled)
    _ -> pure (Nothing, settled)

-- CR 508.1a / 509.1a / 613.11 / 801.10 / 805.10b / 805.10d: who chooses which
-- part of `pid`'s declaration, as (chooser, the players whose creatures they
-- declare for), grouped in sideOf's order. A handing row applies to a player
-- within its controller's range alone (PlayerEffect.choiceRow), and CR
-- 801.2d puts that player's creatures in range with them, so a team's one
-- combined attack or block is cut by controller: each player's creatures go to
-- their own row's chooser, asked once per combat through `settled`
-- (pileChooser), and the rest stay with `pid`, the team's declarer. Only
-- players in `members` are asked for, so a teammate with nothing to declare
-- prompts no row's chooser. The range-of-influence scenarios "CR 801.10 /
-- 805.10d Invasion Plans hands on only the blocks of a defending player within
-- range" and "CR 801.10 / 805.10b Master Warcraft hands on only the attack of an
-- attacking player within range" prove the cut. Returns `settled` with the
-- choosers asked added.
declarationParts :: CombatDeclaration.CombatDeclaration -> Map.Map RowSource.RowSource (Maybe PlayerId.PlayerId) -> PlayerId.PlayerId -> [PlayerId.PlayerId] -> Game.Type.Game ([(PlayerId.PlayerId, [PlayerId.PlayerId])], Map.Map RowSource.RowSource (Maybe PlayerId.PlayerId))
declarationParts declaration settled pid members = do
  gs <- State.get
  (choosers, settled') <-
    Foldable.foldlM
      ( \(acc, memo) p -> do
          (chosen, memo') <- handedChooser (HandedChoice.Declaration declaration) memo p
          pure (acc <> [(p, Maybe.fromMaybe pid chosen)], memo')
      )
      ([], settled)
      (filter (\p -> Foldable.elem p members) (sideOf pid gs))
  pure (fmap (\c -> (c, fmap fst (filter ((== c) . snd) choosers))) (ListUtils.nubOrd (fmap snd choosers)), settled')

-- CR 805.10d: the defending player a blocker is declared by is the one
-- controlling it, which blockScopeGiven made one of `pid`'s side.
blockerOf :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> PlayerId.PlayerId
blockerOf pid oid gs = Maybe.fromMaybe pid (Projection.controllerOf oid gs)

-- CR 700.3 / Camouflage: `chooser` divides the creatures `p` controls into one
-- pile per creature in `attacking`, any of them empty (CR 700.3d), a creature
-- going into no more piles than the creatures CR 509.1a lets it block. Not
-- asked where `p` controls no creature or nothing attacks `p`. Filtered, not
-- trusted, as bands are: a pile past the count is dropped, and so is a
-- creature that is not `p`'s or has filled its piles.
dividePiles :: PlayerId.PlayerId -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Game.Type.Game [Set.Set ObjectId.ObjectId]
dividePiles chooser p attacking = do
  gs <- State.get
  let board = Snapshot.whole gs
      creatures = filter (\oid -> isCreatureObjectGiven (Snapshot.projected board) oid gs) (Projection.controlsGiven (Snapshot.grants board) p gs)
      arity = blockArityGiven creatures gs
      count :: Natural.Type.Natural
      count = List.genericLength attacking
      keep (kept, used) pile =
        let admitted = Set.filter (\oid -> Foldable.elem oid creatures && withinLimit (arity oid) (Map.findWithDefault 0 oid used + 1)) pile
         in (kept <> [admitted], Set.foldl' (\m oid -> Map.insertWith (+) oid 1 m) used admitted)
  if Foldable.null creatures || Foldable.null attacking
    then pure []
    else do
      answer <- Game.choose (Prompt.DividePiles (Decide.deciderFor chooser gs) p creatures count)
      pure (fst (Foldable.foldl' keep ([], Map.empty :: Map.Map ObjectId.ObjectId Int) (List.genericTake count answer)))

-- CR 509.1 / Camouflage: Combat.pileBlocks, set before the defending players'
-- declarations and cleared after them.
setPileBlocks :: Maybe (Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId)) -> GameState.GameState -> GameState.GameState
setPileBlocks piles g =
  g
    { GameState.turn =
        (GameState.turn g)
          { TurnRegisters.combat = (TurnRegisters.combat (GameState.turn g)) {Combat.pileBlocks = piles}
          }
    }

-- CR 509.1 / Camouflage: while `pid`'s blockers come from piles, the
-- declaration making every block the piles ask for that CR 509.1b's pairwise
-- restrictions allow. Nothing otherwise.
pileDeclaration :: PlayerId.PlayerId -> GameState.GameState -> Maybe (Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId))
pileDeclaration pid gs = case Combat.pileBlocks (TurnRegisters.combat (GameState.turn gs)) of
  Nothing -> Nothing
  Just _ ->
    let board = Snapshot.whole gs
        (candidates, attackers, pairwise, _) = blockScopeGiven board pid gs
        able blocker attacker = pairAllowedGiven board pairwise candidates attackers blocker attacker gs
     in Just (Map.filter (not . Set.null) (Map.fromList (fmap (\blocker -> (blocker, Set.fromList (filter (able blocker) attackers))) candidates)))

-- CR 509.1a's record of WHICH creatures were declared as blockers this combat
-- phase, unioned in. Shared by attemptBlockDeclaration's two writers so the
-- in-flight write and the one that stands cannot disagree about the field.
recordDeclaredBlockers :: Set.Set ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
recordDeclaredBlockers oids g =
  g
    { GameState.turn =
        (GameState.turn g)
          { TurnRegisters.combat =
              (TurnRegisters.combat (GameState.turn g))
                { Combat.declaredBlockers = Set.union oids (Combat.declaredBlockers (TurnRegisters.combat (GameState.turn g)))
                }
          }
    }

-- `body`'s answer, or none where `xs` is empty.
unlessNull :: [x] -> Game.Type.Game [a] -> Game.Type.Game [a]
unlessNull xs body = if Foldable.null xs then pure [] else body

-- One attempt at CR 509.1's declaration, plus the preamble's retry --
-- attemptAttackDeclaration's twin, and for the same reason: CR 509.1's preamble
-- is word for word CR 508.1's, and CR 509.1b/509.1c both end "the declaration of
-- blockers is illegal", so an illegal declaration and one CR 509.1f cannot pay for
-- take the same rewind. The game returns to the moment before the declaration and
-- the defending player declares again.
--
-- `rejected` holds the raw answers already rewound -- there is no announcement
-- step here, so the interpreter's own map IS the declaration -- and bounds the
-- recursion exactly as it does for attackers: a repeat degrades to
-- forcedBlockDeclaration rather than being rewound a second time.
--
-- `parts` is who chooses which part (declarationParts).
--
-- Answers the declaration's events for declareBlockers to record beside the
-- other defending players'; the blocks themselves are written here, so the next
-- to declare sees them (CR 101.4b).
attemptBlockDeclaration :: ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> [(PlayerId.PlayerId, [PlayerId.PlayerId])] -> [ObjectId.ObjectId] -> Set.Set (Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId)) -> Game.Type.Game [GameEvent.GameEvent]
attemptBlockDeclaration perform pid parts attacking rejected = do
  gs <- State.get
  -- Only creatures some legal declaration contains: with none, declining is
  -- the only legal answer and there is nothing to ask.
  let candidates = declarableBlockers pid gs
  unlessNull candidates $ do
    -- CR 613.11: an effect can hand CR 509.1a's choice to another player
    -- (Odric, Master Tactician), legality and payment staying `pid`'s.
    let choosers = fmap fst parts
        -- The candidates each part's chooser declares for.
        partOf members = filter (\(oid, _) -> Foldable.elem (blockerOf pid oid gs) members) candidates
        -- CR 805.10d's one combined block, each chooser's answer kept to its
        -- own part's creatures. The filter is a regression fence: a scenario
        -- never sends a block its prompt did not offer.
        declare now = case parts of
          [(chooser, _)] -> Game.choose (Prompt.DeclareBlockers (Decide.deciderFor chooser now) pid candidates attacking)
          _ ->
            Map.unions
              <$> Traversable.for
                parts
                ( \(chooser, members) -> do
                    let own = partOf members
                    answer <- Game.choose (Prompt.DeclareBlockers (Decide.deciderFor chooser now) pid own attacking)
                    pure (Map.restrictKeys answer (Set.fromList (fmap fst own)))
                )
    now <- State.get
    -- CR 509.1 / Camouflage: where every block the piles ask for can be made
    -- together at no cost, that declaration is the only legal one, so nobody
    -- is asked.
    chosen <- case pileDeclaration pid now of
      Just full | legalBlockDeclaration pid full now && Foldable.all (Foldable.null . snd) (blockTolls pid full now) -> pure full
      _ -> declare now
    -- CR 734.1: why the last declaration was reversed is news only until the
    -- next is made.
    Foldable.for_ choosers Game.clearUndoing
    -- CR 509.1b: an illegal declaration is illegal AS A WHOLE. NOT filtered
    -- down to its legal entries, which is unsound rather than merely inelegant
    -- -- under menace, dropping one blocker from a pair leaves an illegal
    -- single block, so the filter would manufacture the illegality it was meant
    -- to remove.
    --
    -- Declining to block is NOT always legal: under a CR 509.1c requirement
    -- (Lure) "no blocks" can itself be the illegal answer.
    gs1 <- State.get
    let allowed = legalBlockDeclaration pid chosen gs1
        -- Whether the preamble's rewind still has a fresh declaration to ask for.
        again = not (Set.member chosen rejected)
    --
    -- data/scenarios/combat-cost/cr-509-1c-an-illegal-block-declaration-is-rewound-and-asked-again-not-replaced-by-the-ceiling-s.json
    -- is the proof.
    -- The chooser asked again is told why (Bookkeeping.undone).
    if not allowed && again
      then Foldable.for_ choosers (\chooser -> Game.noteUndoing chooser (Undoing.IllegalDeclaration (LeftOut.MkLeftOut {LeftOut.declaration = CombatDeclaration.Blockers, LeftOut.creatures = blockersLeftOut (Set.fromList (fmap fst candidates)) (blockCeiling chosen pid gs1) chosen}))) >> attemptBlockDeclaration perform pid parts attacking (Set.insert chosen rejected)
      else do
        -- A declaration already rewound once and offered again degrades to
        -- forcedBlockDeclaration -- always legal, and equal to "no blocks"
        -- whenever no requirement is in force. Replay.defaultAnswer's "no blocks"
        -- for this prompt routes through here too, so the two cannot disagree.
        let legal = if allowed then chosen else forcedBlockDeclaration pid gs1
        -- CR 509.1d: the total cost to block is determined once and then LOCKED IN
        -- -- this `let`. Asking blockTolls a second time is what the rule
        -- forbids, which is why that function leaves locking to its caller.
        let owed = blockTolls pid legal gs1
        -- CR 509.1's preamble, captured here for the one thing this function does
        -- write ahead of the payment. Everything else it writes is below.
        before <- State.get
        -- CR 509.1a's chosen creatures, recorded as DECLARED before CR 509.1f
        -- pays -- the attacker side's twin, and the side the pool can see: CR
        -- 509.1g makes them blocking only after the payment and CR 509 has no
        -- analogue of CR 508.1f's tapping, so without this a fellow creature
        -- chosen in the SAME declaration still looks untapped and unblocking to
        -- Hollow Warrior's toll. Blockers with no attacker chosen for them are
        -- left out: CR 509.1a pairs every chosen creature with one.
        --
        -- Unioned, never overwritten, for Combat.attacked's reason.
        State.modify' (recordDeclaredBlockers (Map.keysSet (Map.filter (not . Set.null) legal)))
        -- CR 509.1e's mana-ability window and CR 509.1f's all-costs-or-nothing
        -- payment are both Cost.payToll, which reverses the declaration back to
        -- `before` rather than spending half of it. Skipped outright when
        -- nothing is owed, which is every board with no cost to block on it.
        --
        -- NO "will you pay?" prompt for the player who chose, declareAttackers'
        -- reading of the same pair of sentences: CR 509.1f is unconditional once
        -- the creatures are chosen, and CR 509.1c's excuse from paying is
        -- exercised one step earlier, at the Prompt.DeclareBlockers above, by NOT
        -- DECLARING the creature. A payer who did not choose is asked (payTolls).
        --
        -- BEFORE the blocks are recorded, which is the rules' own order and the
        -- reverse of declareAttackers': CR 508.1f taps the chosen creatures before
        -- their cost is determined, while CR 509.1g makes the chosen creatures
        -- blocking only after CR 509.1f's payment. Combat.declaredBlockers above
        -- is the one thing written earlier, and CR 509.1a rather than CR 509.1g is
        -- why it may be.
        paid <- payTolls perform (partChooser parts pid) before [] owed
        -- CR 509.1's preamble: a declaration the defending player cannot pay for
        -- is illegal and CR 734.1 reverses it, which Cost.payToll has done back
        -- to `before`, less what CR 734.1 keeps. The blocks themselves are recorded below, so the only
        -- thing of this function's that undoes is the declaredBlockers write
        -- above -- which has to go, since the retry and the CR 509.1c
        -- degradation both ask the same toll again and would otherwise see stale
        -- ids. Then the rewind is the declaration being made again.
        -- CombatEffectSpec's "CR 509.1 the rewound declaration is made again:
        -- the taxed blocker is dropped and the free one blocks" is the proof; the
        -- case beside it is what a repeated answer does instead.
        gs2 <- State.get
        if not paid && again
          then do
            -- The chooser asked again is told why (Bookkeeping.undone).
            Foldable.for_ choosers (\chooser -> Game.noteUndoing chooser Undoing.UnpaidCost)
            attemptBlockDeclaration perform pid parts attacking (Set.insert chosen rejected)
          else do
            -- CR 702.22h: widened to the attackers' bands after the declaration
            -- is judged, CR 509.1b-c asking only about the block declared.
            let declaration = withBands (TurnRegisters.combat (GameState.turn gs2)) (if paid then legal else forcedBlockDeclaration pid gs2)
            -- The pairs the declaration states, blocker-major, which is the order
            -- CR 509.1a writes it in and the order the events below are recorded in.
            let pairs = do
                  (blocker, attackers) <- Map.toList declaration
                  attacker <- Set.toList attackers
                  pure (blocker, attacker)
            unlessNull pairs $ do
              -- CR 509.1g: only a chosen creature STILL CONTROLLED by its
              -- defending player becomes blocking, since CR 509.1f's payment can
              -- sacrifice one (Ashnod's Altar). Its attacker keeps its key with
              -- what is left, CR 509.1h making it blocked all the same.
              let live = filter (\(b, _) -> stillChosen (blockerOf pid b gs) b gs2) pairs
                  gone = Set.difference (Set.fromList (fmap fst pairs)) (Set.fromList (fmap fst live))
                  add m (b, a) = Map.insertWith Set.union a (if Set.member b gone then Set.empty else Set.singleton b) m
                  merged = Foldable.foldl' add (Combat.blockers (TurnRegisters.combat (GameState.turn gs2))) pairs
                  -- CR 506.4's comparand for the blockers, alongside the attackers'.
                  -- Unioned, the attackers' entries being already in this map.
                  joined = Map.union (Map.fromList (fmap (\(b, _) -> (b, blockerOf pid b gs)) live)) (Combat.joinedUnder (TurnRegisters.combat (GameState.turn gs2)))
              State.modify' $ \g ->
                g
                  { GameState.turn =
                      (GameState.turn g)
                        { TurnRegisters.combat = noteBlockedBy merged ((TurnRegisters.combat (GameState.turn g)) {Combat.blockers = merged, Combat.joinedUnder = joined})
                        }
                  }
              -- CR 509.1a again, for the declaration that actually stands. A
              -- second write and not a duplicate of the one above: on the
              -- CR 509.1c degradation path `declaration` is
              -- forcedBlockDeclaration's rather than `legal`, and the rewind
              -- above has already unwritten `legal`. Less `gone`, which the
              -- first write recorded and which never blocked.
              State.modify' (recordDeclaredBlockers (Set.fromList (fmap fst live)))
              State.modify' $ \g ->
                g
                  { GameState.turn =
                      (GameState.turn g)
                        { TurnRegisters.combat = (TurnRegisters.combat (GameState.turn g)) {Combat.declaredBlockers = Set.difference (Combat.declaredBlockers (TurnRegisters.combat (GameState.turn g))) gone}
                        }
                  }
              -- CR 509.1i: the declaration is a trigger event, and CR 509.2a puts what
              -- it fires onto the stack before the active player gets priority.
              -- Read AFTER the state is written, and over `declaration` rather
              -- than `merged`, since CR 509.4 makes a creature put onto the
              -- battlefield blocking never "blocked" -- which is what the
              -- producer below tells apart from the other two roads.
              --
              -- TWO events per declaration, split by CR 509.3a against CR 509.3b: one
              -- BecameBlocking per PAIR, and one BlocksDeclared per BLOCKING CREATURE.
              -- The count it carries is CR 509.3e's.
              --
              -- CR 509.1h's flag is read off `gs2`, which is the state BEFORE the
              -- write above, and so says of each attacker whether it was already
              -- blocked when this declaration was made. The same set answers CR
              -- 509.3c below.
              --
              -- Not constant here: becomeBlocked writes the key with an EMPTY set
              -- for Effect.BecomesBlocked, which can resolve ahead of this
              -- declaration. No condition reads the flag off a declared pair
              -- today, so no board observes what it holds -- it is recorded
              -- faithfully rather than clamped, since the event is the record.
              let wasBlocked = Map.keysSet (Combat.blockers (TurnRegisters.combat (GameState.turn gs2)))
              -- CR 509.3e's set is read off `gs2` for the flag's reason and holds
              -- what was blocking the attacker BEFORE this declaration, which is
              -- the same set for every pair the declaration names: CR 509.1's
              -- blockers are all declared at once. Empty on every board today,
              -- both of CR 509.4's pooled producers reaching an attacker only
              -- after this declaration -- Flash Foliage prints the restriction
              -- and Aetherplasm has to be blocking already -- and read rather
              -- than written as Set.empty because the event is the record. No
              -- reader looks: both refuse BlockProducer.Declared.
              written <- State.get
              let arrival (blocker, attacker) = becameBlocking (BecameBlocking.MkBecameBlocking blocker attacker BlockProducer.Declared (Set.member attacker wasBlocked) (Map.findWithDefault Set.empty attacker (Combat.blockers (TurnRegisters.combat (GameState.turn gs2))))) blocker attacker written
                  blocks = fmap (GameEvent.BlocksDeclared . uncurry BlocksDeclared.MkBlocksDeclared) (filter (\(b, named) -> not (Set.null named) && Set.notMember b gone) (Map.toList declaration))
              -- CR 509.1h: the same declaration makes each attacker it named a BLOCKED
              -- creature. One event per attacker rather than per pair, which is CR
              -- 509.3c's "only once each combat for that creature" -- a real dedup,
              -- since the defending player can put two blockers on one attacker.
              --
              -- CR 509.3c's "only if the attacking creature was an unblocked creature
              -- at that time" is the difference: an attacker already in Combat.blockers
              -- does not become blocked a second time. A regression fence rather than a
              -- proof, Engine running this once per combat.
              --
              -- Over `declaration` and not `merged`, and that stays exact now that
              -- putOntoBattlefieldBlocking exists: an attacker whose only blocker was
              -- put onto the battlefield blocking became blocked THERE, where that
              -- function records this same event, and CR 509.3c's "only once each
              -- combat" is what `wasBlocked` keeps true across the two writers.
              --
              -- The defending player rides the event as it rides AttackerDeclared (CR
              -- 702.130a's afflict is the reader), with `pid` as the fallback.
              --
              -- CR 509.3e's blockers ride it too, and here they are the whole
              -- declaration's -- read off `merged`, which is the state this
              -- becoming leaves behind. Rule 509.3e's first sentence asks for
              -- exactly that: "if the creature ... is blocked by that many
              -- creatures when blockers are declared".
              let becameBlocked = Set.difference (Set.fromList (fmap snd pairs)) wasBlocked
                  defendingFor oid = Maybe.fromMaybe pid (Defender.playerOfAttacker Projection.viewWithLastKnownAnywhere oid written)
                  blocked attacker = GameEvent.AttackerBlocked (AttackerBlocked.MkAttackerBlocked attacker (defendingFor attacker) (Map.findWithDefault Set.empty attacker merged))
              pure (Maybe.mapMaybe arrival live <> blocks <> fmap blocked (Set.toList becameBlocked))
