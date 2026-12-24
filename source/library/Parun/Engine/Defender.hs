{-# LANGUAGE Safe #-}

-- Who is defending: CR 506.2's designation for the combat phase, and CR 508.5's
-- "the defending player" for an ability of an attacking creature. Its own module
-- rather than functions in Parun.Engine.Combat because unrelated halves of the
-- engine ask them and several sit BELOW combat: Parun.Engine.Target narrows a
-- target slot by CR 508.5 (CR 702.39a's "target creature defending player
-- controls") and Combat itself imports Parun.Engine.Event.Core, which reaches Target,
-- while Parun.Engine.Projection and Parun.Engine.CombatRestriction both read the
-- designation and Combat imports both -- so the questions have to live under all
-- of them. Below Parun.Engine.Players too, which names CR 508.5's player, and so
-- below Parun.Engine.Count and Parun.Engine.Battle, which import that.
module Parun.Engine.Defender where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Combat as Combat
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.TurnRegisters as TurnRegisters

-- CR 506.2 / CR 802.2: the players defending the combat in progress, in APNAP
-- order (CR 101.4) -- the order CR 802.4 has them declare blockers in and CR
-- 802.5 has them assign combat damage in. Empty outside combat, and on a combat
-- phase whose beginning-of-combat turn-based action found no opponent.
--
-- The one place the designation is read, so that CR 802's several defending
-- players arrive here rather than at each reader. Exactly Parun.Types.Combat's
-- defenders field: the beginning of combat step settles the whole group, one
-- player under CR 507.1 and every opponent under CR 802.2, so nothing is left
-- for this function to derive. Only those who may be attacked: CR 811.4's
-- barred defending players are designatedPlayers' below, since every combat
-- rule reading this list asks who can be attacked, blocks, or is attacked.
--
-- A LIST and not one player, because CR 802.2a denies that several defending
-- players can be folded into one: a reader wanting "a defending player" wants
-- one specific one, resolved per attacking creature from what that creature is
-- attacking (playerOf below), never the whole group.
defendingPlayers :: GameState.GameState -> [PlayerId.PlayerId]
defendingPlayers = Combat.defenders . (TurnRegisters.combat . GameState.turn)

-- CR 802.2: EVERY defending player, the ones CR 811.4 bars attacks on
-- (Parun.Types.Combat's barred) included. defendingPlayers above is the
-- attackable part, which every combat rule reads; this is for CR 802.2a's
-- "defending player" with no attacking creature to resolve it, which the
-- controller chooses from the whole group (Yare, Kusari-Gama).
-- Parun.Engine.Turn.roleHolders holds the definition.
designatedPlayers :: GameState.GameState -> [PlayerId.PlayerId]
designatedPlayers = Turn.roleHolders PlayerRole.Defending

-- CR 508.5 / CR 802.2a: the defending player an attacking creature's ability
-- refers to -- "the player that creature is attacking, the controller of the
-- planeswalker that creature is attacking, or the protector of the battle that
-- creature is attacking". One arm per AttackTarget arm, because that rule's case
-- split IS this type's, and it is the narrowing CR 802.2a demands: with several
-- defending players "a defending player" is resolved here, per attacking
-- creature, and never off the group.
--
-- CR 310.9d is the battle arm's other half, and it is wider than CR 508.5: while a
-- battle is being attacked, EVERY rule and effect that refers to the defending
-- player relative to it means the protector. Reading it off the protector here
-- rather than off the combat record is what makes that true of a battle whose
-- controller is the attacking player -- the case CR 310.9b's "notably" creates.
--
-- The view lookup is a PARAMETER because this module sits below
-- Parun.Engine.Projection -- Projection reads the designation from here -- and CR
-- 508.5's planeswalker arm is a layer-2 question, and defenderOfAttack's
-- onlyBattle a layer-4 one. Every caller above Projection passes
-- Projection.viewWithLastKnownAnywhere, which is what CR 608.2h's last known
-- information asks for once CR 704.5i has buried the planeswalker: reading the
-- object itself would answer nobody, and reading its owner the wrong seat.
-- So does Projection.framedBy for a source's own ability; the CR 613 layer fold,
-- below Projection, frames through Parun.Engine.SourceContext.framedWith with its
-- own bounded view.
-- data/scenarios/planeswalker-combat's "swathcutter-giant" and "gaeas-liege"
-- scenarios prove the two.
--
-- CR 506.4 is why the lookup serves CR 802.2a's PRESENT tense on its own: a
-- planeswalker whose controller changes is removed from combat, so "controls" and
-- "controlled before it was removed" cannot disagree while the creature is still
-- attacking it. Once they can -- which is exactly once the removal has happened --
-- rule 802.2a's third sentence is the answer, and playerOfAttacker below is where
-- it is read, that seat being recorded per ATTACKER.
--
-- Nothing means the target names no player: no defending player at all (outside
-- combat), or a battle mid-repair with no designation (CR 310.11).
playerOf :: (GameState.GameState -> ObjectId.ObjectId -> Maybe Filter.View) -> AttackTarget.AttackTarget -> GameState.GameState -> Maybe PlayerId.PlayerId
playerOf viewOf target gs = case target of
  AttackTarget.OfPlayer pid -> Just pid
  AttackTarget.OfPlaneswalker pw -> Filter.controller =<< viewOf gs pw
  -- CR 310.9d while the battle is there: the protector is the defending player
  -- relative to it, including CR 310.11's mid-repair battle whose designation
  -- names nobody. Once it has left, CR 506.4c keeps the creature attacking,
  -- with no live battle left to read, and CR 508.5's second sentence still asks
  -- for its protector -- so the second arm is CR 608.2h's filed designation
  -- (Parun.Types.LastKnown's protector) and never the head of defendingPlayers,
  -- which CR 802.2a denies is an answer at all once several players defend.
  --
  -- The filed designation is also what the declaration itself records:
  -- Parun.Engine.Combat writes attackedUnder and the AttackerDeclared event after
  -- CR 508.1i's mana window, so a battle sacrificed to pay the attack cost has
  -- already gone. Parun.BattleSpec's "CR 508.1i / 508.5 a Siege sacrificed to pay
  -- the attack tax leaves its protector defending" (Krark-Clan Ironworks) proves
  -- it. Once that seat is recorded, defenderOfAttack below reads it instead.
  --
  -- Battlefield membership rather than a missing object, the question
  -- attackableBattles already asks: the two arms are "is it there" and "was it
  -- there", so a battle still in GameState.objects but in another zone reads as
  -- gone rather than carrying a stale designation forward.
  AttackTarget.OfBattle oid
    | Set.member oid (GameState.battlefield gs) -> Object.protector =<< Game.lookupObject oid gs
    | otherwise -> LastKnown.protector =<< Game.lastKnownOf oid gs

-- CR 506.4e's third sentence: a permanent attacked as a planeswalker that is
-- now a battle and no planeswalker is a battle being attacked, so CR 310.9d
-- makes its protector the defending player relative to it. Proved by
-- data/scenarios/planeswalker-combat's "only-a-battle-is-blocked-by-its-protector".
onlyBattle :: (GameState.GameState -> ObjectId.ObjectId -> Maybe Filter.View) -> ObjectId.ObjectId -> GameState.GameState -> Bool
onlyBattle viewOf pw gs =
  maybe
    False
    (\view -> Set.member CardType.Battle (Filter.cardTypes view) && Set.notMember CardType.Planeswalker (Filter.cardTypes view))
    (viewOf gs pw)

-- The same rule, asked of the attacking CREATURE rather than of what it attacks
-- -- which is the shape every caller but the declaration's own event wants, rule
-- 508.5 being phrased about a creature. Nothing when the object is not attacking
-- at all, which is the honest answer: a creature that is not an attacker has no
-- defending player.
--
-- CR 802.2a's THIRD sentence lives here rather than in playerOf, because the seat
-- it names -- "the controller of the planeswalker that creature was attacking
-- before it was removed from combat" -- is recorded per attacker
-- (Parun.Types.Combat's attackedUnder) and playerOf sees only the target. CR 506.4
-- is what makes the record answer both tenses at once: it removes the planeswalker
-- the moment its controller changes, so the recorded seat and the live one differ
-- for precisely the creature that is no longer attacking it.
--
-- BOTH permanent arms, and for one reason. A battle's defending player is its
-- protector (CR 310.9d), and that designation moves under CR 704.5y as well as
-- under CR 310.9f: a protector who takes the battle becomes a player who can't
-- protect it (CR 310.12a), so rule 704.5y re-chooses in the same breath that CR
-- 506.4 removes the battle from combat. A battle's two tenses come apart exactly
-- where a planeswalker's do, so both read the record. An attacked player is the
-- seat itself.
--
-- playerOf's own live arms answer for an attacker with no recorded seat: a combat
-- record built by hand rather than declared. In a running game both writers of
-- Combat.attackers record one.
playerOfAttacker :: (GameState.GameState -> ObjectId.ObjectId -> Maybe Filter.View) -> ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
playerOfAttacker viewOf attacker gs =
  (\target -> defenderOfAttack viewOf attacker target gs)
    =<< Map.lookup attacker (Combat.attackers (TurnRegisters.combat (GameState.turn gs)))

-- playerOfAttacker, or the first defending player where the attack names none
-- (its permanent gone with no record of it), for an event that has to say who
-- was defending.
playerOfAttackerOrFirst :: (GameState.GameState -> ObjectId.ObjectId -> Maybe Filter.View) -> ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
playerOfAttackerOrFirst viewOf attacker gs =
  Foldable.asum [playerOfAttacker viewOf attacker gs, Maybe.listToMaybe (defendingPlayers gs)]

-- CR 508.5 whole: playerOfAttacker while the creature is attacking, and once it
-- has been removed from combat, the player it was attacking before that
-- (Combat.removedDefending) -- for a reference made by an ability of that
-- creature, which can outlive the attack (Sensational Spider-Man's trigger,
-- provoke). The combat callers keep playerOfAttacker: each asks about a
-- creature still attacking.
defendingPlayerOf :: (GameState.GameState -> ObjectId.ObjectId -> Maybe Filter.View) -> ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
defendingPlayerOf viewOf attacker gs =
  Foldable.asum
    [ playerOfAttacker viewOf attacker gs,
      Map.lookup attacker (Combat.removedDefending (TurnRegisters.combat (GameState.turn gs)))
    ]

-- playerOfAttacker with the target already in hand, for a caller walking
-- Combat.attackers' own entries (Parun.Engine.Damage).
defenderOfAttack :: (GameState.GameState -> ObjectId.ObjectId -> Maybe Filter.View) -> ObjectId.ObjectId -> AttackTarget.AttackTarget -> GameState.GameState -> Maybe PlayerId.PlayerId
defenderOfAttack viewOf attacker target gs = case target of
  AttackTarget.OfPlayer {} -> playerOf viewOf target gs
  -- CR 506.4e: a battle being attacked, so its protector rather than the seat
  -- recorded for the planeswalker it was: the one recorded for it
  -- (Combat.attackedProtectedBy), which CR 508.5's second sentence still names
  -- once a protector change has removed it, else the battle's own. The
  -- fallback is a regression fence: no test makes it a battle after the attack.
  AttackTarget.OfPlaneswalker pw
    | onlyBattle viewOf pw gs ->
        Foldable.asum
          [ Map.lookup attacker (Combat.attackedProtectedBy (TurnRegisters.combat (GameState.turn gs))),
            playerOf viewOf (AttackTarget.OfBattle pw) gs
          ]
  _ ->
    Foldable.asum
      [ Map.lookup attacker (Combat.attackedUnder (TurnRegisters.combat (GameState.turn gs))),
        playerOf viewOf target gs
      ]
