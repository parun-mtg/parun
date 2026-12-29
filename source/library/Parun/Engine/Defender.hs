{-# LANGUAGE Safe #-}

-- Who is defending: CR 506.2's designation for the combat phase, and CR 508.5's
-- "the defending player" for an ability of an attacking creature. Its own
-- module, below Parun.Engine.Combat, because Parun.Engine.Target,
-- Parun.Engine.Projection and Parun.Engine.CombatRestriction ask too and Combat
-- imports them; below Parun.Engine.Players as well, which names CR 508.5's
-- player.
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
-- order (CR 101.4), which CR 802.4 and CR 802.5 read. Empty outside combat, and
-- on a combat phase whose beginning-of-combat turn-based action found no
-- opponent. Only those who may be attacked: CR 811.4's barred defending players
-- are designatedPlayers' below.
--
-- A LIST because CR 802.2a denies that several defending players can be folded
-- into one: a reader wanting "a defending player" resolves one per attacking
-- creature (playerOf below).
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
-- refers to, resolved per attacking creature and never off the group. For a
-- battle it is the protector to EVERY rule and effect (CR 310.9d), even where
-- the battle's controller is the attacking player (CR 310.9b).
--
-- The view lookup is a PARAMETER because this module sits below
-- Parun.Engine.Projection, and CR 508.5's planeswalker arm is a layer-2
-- question and defenderOfAttack's onlyBattle a layer-4 one. Callers above
-- Projection pass Projection.viewWithLastKnownAnywhere, CR 608.2h's last known
-- information once CR 704.5i has buried the planeswalker; the CR 613 layer fold
-- frames through Parun.Engine.SourceContext.framedWith with its own bounded
-- view. data/scenarios/planeswalker-combat's "swathcutter-giant" and
-- "gaeas-liege" scenarios prove the two.
--
-- CR 506.4 removes a planeswalker whose controller changes from combat, so the
-- lookup serves only CR 802.2a's PRESENT tense. After the removal,
-- playerOfAttacker below reads the recorded seat.
--
-- Nothing means the target names no player: no defending player at all (outside
-- combat), or a battle mid-repair with no designation (CR 310.11).
playerOf :: (GameState.GameState -> ObjectId.ObjectId -> Maybe Filter.View) -> AttackTarget.AttackTarget -> GameState.GameState -> Maybe PlayerId.PlayerId
playerOf viewOf target gs = case target of
  AttackTarget.OfPlayer pid -> Just pid
  AttackTarget.OfPlaneswalker pw -> Filter.controller =<< viewOf gs pw
  -- CR 310.9d while the battle is there: the protector, including CR 310.11's
  -- mid-repair battle whose designation names nobody. Once it has left, CR
  -- 506.4c keeps the creature attacking, and the second arm reads CR 608.2h's
  -- filed designation, never the head of defendingPlayers (CR 802.2a).
  --
  -- The declaration itself reaches the second arm: Parun.Engine.Combat writes
  -- attackedUnder and the AttackerDeclared event after CR 508.1i's mana window,
  -- so a battle sacrificed to pay the attack cost has already gone.
  -- Parun.BattleSpec's "CR 508.1i / 508.5 a Siege sacrificed to pay the attack
  -- tax leaves its protector defending" proves it.
  --
  -- Battlefield membership rather than a missing object, so a battle still in
  -- GameState.objects but in another zone reads as gone.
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

-- The same rule, asked of the attacking CREATURE rather than of what it
-- attacks. Nothing when the object is not attacking at all.
--
-- CR 802.2a's THIRD sentence lives here rather than in playerOf, because "the
-- controller of the planeswalker that creature was attacking before it was
-- removed from combat" is recorded per attacker (Parun.Types.Combat's
-- attackedUnder) and playerOf sees only the target. The recorded seat and the
-- live one differ only for a creature no longer attacking it (CR 506.4).
-- Battles read the record too: their protector moves under CR 310.9f and CR
-- 704.5y.
--
-- playerOf's own live arms answer for an attacker with no recorded seat: a
-- combat record built by hand rather than declared.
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
