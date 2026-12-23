{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Engine.Trigger over keyword triggers on attacking and on other creatures
-- (CR 702): frenzy, exalted, mentor, training, decayed, provoke, evolve, and
-- the cards between. Split out of Parun.KeywordTriggerSpec, which keeps the
-- machinery.
module Parun.AttackKeywordTriggerSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.AloneAmong as AloneAmong
import qualified Parun.Types.AttackCompany as AttackCompany
import qualified Parun.Types.AttackTrigger as AttackTrigger
import qualified Parun.Types.AttackerTrigger as AttackerTrigger
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility

-- CR 702.68a's frenzy, which rule 702 states as a triggered ability: "'Frenzy N'
-- means 'Whenever this creature attacks and isn't blocked, it gets +N/+0 until
-- end of turn.'" selfAttacksUnblockedSpec above proves CR 509.1h's event; this
-- group proves the keyword Parun.Engine.Keyword.frenzy mints on top of it, and
-- with it rule 702's first +N/+0 -- bushido's +N/+N with the toughness term at
-- zero, which is why every reading below is a PAIR.
--
-- Frenzy Sliver {1}{B} Creature -- Sliver 1/1 is the card, and it prints frenzy
-- as a GRANT -- "all Sliver creatures have frenzy 1" -- so the ability is minted
-- off the projection's POST-LAYER keyword count rather than off a printed
-- keyword. Venser's Sliver {5} Artifact Creature -- Sliver 3/3, a vanilla, is
-- the Sliver it lands on, and that split is what keeps the numbers apart: the
-- bonus is 1 and the attacker's power is 3, so a payload reading its source's
-- own power would say 6 where the rule says 4, and one reading the granting
-- permanent's would say 4/2.
--
-- THREE SEATS. Rule 702.68a names no defending player, so what the third seat
-- buys here is narrower than afflictSpec's: at two players "the player attacked"
-- and "the attacker's opponent" collapse, and a bonus wrongly scoped to the seat
-- count rather than to the attack would read the same either way.
--
-- Giant Spider 2/4 is the blocker, so the BLOCKED leg carries an observable of
-- its own rather than only an absence: 3 damage leaves it alive where the 4 a
-- wrongly fired frenzy would deal kills it.
--
-- Readings of power and toughness are taken at the COMBAT DAMAGE step, after the
-- trigger has resolved in the declare blockers step and before damage is dealt.
frenzySpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
frenzySpec s registry =
  let board mine theirs = do
        ours <- traverse (S.printingOf s registry) mine
        yours <- traverse (S.printingOf s registry) theirs
        pure (S.threePlayerCombat ours yours [])
      -- CR 508.1's declaration narrowed to the named creatures, against `who`.
      -- S.aggressiveAnswer attacks with everything and would take whichever
      -- defender sorts first, so a case that is about WHICH creature and WHICH
      -- seat has to say both.
      plan :: PlayerId.PlayerId -> [ObjectId.ObjectId] -> Prompt.Prompt r -> r
      plan who attackers p = case p of
        Prompt.ChooseDefender {} -> who
        Prompt.ChooseAttackTarget {} -> S.attackTo who p
        Prompt.DeclareAttackers _ _ ids -> filter (\x -> Foldable.elem x attackers) ids
        _ -> S.aggressiveAnswer p
      -- The same, with CR 509.1's declaration switched off. The blocked and
      -- unblocked legs below differ in this and nothing else.
      declining :: PlayerId.PlayerId -> [ObjectId.ObjectId] -> Prompt.Prompt r -> r
      declining who attackers p = case p of
        Prompt.DeclareBlockers {} -> Map.empty
        _ -> plan who attackers p
      atDamage :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> GameState.GameState
      atDamage = S.runToStep (Phase.Combat CombatStep.CombatDamage)
   in Spec.describe s "Frenzy" $ do
        -- The proving test and its control, on ONE board differing only in the
        -- answer to Prompt.DeclareBlockers. The Frenzy Sliver stays home in both,
        -- so what is told apart is the bonus and not the presence of the grant.
        Spec.it s "CR 702.68a whole card: an unblocked Venser's Sliver is 4/3, a blocked one is 3/3" $ do
          (gs, mine, theirs, _) <- board ["Frenzy Sliver", "Venser's Sliver"] ["Giant Spider"]
          case (mine, theirs) of
            ([sliver, venser], [spider]) -> do
              Spec.assertEqWith
                s
                "unblocked: +1/+0 on the attacker, and none on the Frenzy Sliver at home"
                (S.powerToughnessOf venser (atDamage (declining S.bob [venser]) gs), S.powerToughnessOf sliver (atDamage (declining S.bob [venser]) gs))
                (Just (4, 3), Just (1, 1))
              Spec.assertEqWith
                s
                "blocked: the attacker is its printed 3/3"
                (S.powerToughnessOf venser (atDamage (plan S.bob [venser]) gs))
                (Just (3, 3))
              Spec.assertEqWith
                s
                "unblocked: bob took 4"
                (S.lifeOf S.bob (S.runCombat (declining S.bob [venser]) gs))
                (Just 16)
              let blocked = S.runCombat (plan S.bob [venser]) gs
              Spec.assertEqWith
                s
                "blocked: bob took nothing and the 2/4 Spider survived 3"
                (S.lifeOf S.bob blocked, S.onBattlefield spider blocked)
                (Just 20, True)
            _ -> Spec.assertFailure s "fixture should give alice two Slivers and bob a Spider"
        -- Rule 509.1h carries no condition about anyone being ABLE to block, so
        -- the board where nobody can is the bonus' board too.
        Spec.it s "CR 509.1h an attacker nobody could block gets the bonus" $ do
          (gs, mine, _, _) <- board ["Frenzy Sliver", "Venser's Sliver"] []
          case mine of
            [_, venser] -> do
              Spec.assertEqWith s "4/3 at the damage step" (S.powerToughnessOf venser (atDamage (plan S.bob [venser]) gs)) (Just (4, 3))
              Spec.assertEqWith s "and bob took 4" (S.lifeOf S.bob (S.runCombat (plan S.bob [venser]) gs)) (Just 16)
            _ -> Spec.assertFailure s "fixture should give alice two Slivers"
        -- "ALL SLIVER CREATURES", read as the card's own filter: the bearer is in
        -- it and a Hill Giant is not. Both attack unblocked on one board, so the
        -- two halves cannot hide behind each other -- a grant that missed the
        -- bearer and a grant that reached everything both leave bob at 14, and
        -- only the pair of sizes tells them apart.
        Spec.it s "CR 702.68a the grant reaches the bearer and stops at the Slivers" $ do
          (gs, mine, _, _) <- board ["Frenzy Sliver", "Hill Giant"] []
          case mine of
            [sliver, giant] -> do
              Spec.assertEqWith
                s
                "the 1/1 Sliver is 2/1 and the 3/3 Giant is untouched"
                (S.powerToughnessOf sliver (atDamage (plan S.bob [sliver, giant]) gs), S.powerToughnessOf giant (atDamage (plan S.bob [sliver, giant]) gs))
                (Just (2, 1), Just (3, 3))
              Spec.assertEqWith s "bob took 2 and 3" (S.lifeOf S.bob (S.runCombat (plan S.bob [sliver, giant]) gs)) (Just 15)
            _ -> Spec.assertFailure s "fixture should give alice a Frenzy Sliver and a Hill Giant"
        -- The third seat, which CR 508.1b's announcement is what changes: bob
        -- keeps his Spider and cannot block for carol, so the bonus follows the
        -- attack rather than the seat. Rule 702.68a names no defending player,
        -- and that is the point of asserting both life totals.
        Spec.it s "CR 509.1h the bonus follows the attack rather than the seat count" $ do
          (gs, mine, _, _) <- board ["Frenzy Sliver", "Venser's Sliver"] ["Giant Spider"]
          case mine of
            [_, venser] -> do
              let after = S.runCombat (plan S.carol [venser]) gs
              Spec.assertEqWith s "4/3 all the same" (S.powerToughnessOf venser (atDamage (plan S.carol [venser]) gs)) (Just (4, 3))
              Spec.assertEqWith s "carol took the 4 and bob took nothing" (S.lifeOf S.bob after, S.lifeOf S.carol after) (Just 20, Just 16)
            _ -> Spec.assertFailure s "fixture should give alice two Slivers"
        -- CR 702.68b: "if a creature has multiple instances of frenzy, each
        -- triggers separately" -- poisonous' multiplicity, asserted at the MINT
        -- because no board in this pool grants a second instance.
        Spec.it s "CR 702.68b each instance is its own ability" $ do
          Spec.assertEqWith s "frenzy 1 held twice is two abilities" (Keyword.triggeredAbilitiesOf (Map.singleton (Keyword.Type.Frenzy 1) 2)) (fmap (Keyword.mintedTriggerBy (Keyword.Type.Frenzy 1)) [Keyword.frenzy 1, Keyword.frenzy 1])
          Spec.assertEqWith s "and frenzy 3 once is one" (Keyword.triggeredAbilitiesOf (Map.singleton (Keyword.Type.Frenzy 3) 1)) (fmap (Keyword.mintedTriggerBy (Keyword.Type.Frenzy 3)) [Keyword.frenzy 3])

-- CR 702.83a's exalted, which rule 702 states as a triggered
-- ability, and with it CR 506.5 -- "attacks alone", the one attack-trigger form
-- that is about the DECLARATION's size rather than about one creature.
--
-- Aven Squire {1}{W} Creature -- Bird Soldier 1/1 is the card: flying and
-- exalted, and flying decides nothing here, since every reading is taken before
-- damage whoever blocked. Hill Giant 3/3 is the creature it pumps, chosen so no
-- reading lands on the same pair -- 3/3 -> 4/4 is not 1/1 -> 2/2, and neither is
-- +2/+2's 5/5.
--
-- Every reading is taken at the COMBAT DAMAGE step, before damage is dealt, so
-- the pump is read directly rather than through what survives combat.
exaltedSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
exaltedSpec s registry =
  let board mine theirs = do
        ours <- traverse (S.printingOf s registry) mine
        yours <- traverse (S.printingOf s registry) theirs
        pure (S.combatBoardOf ours yours)
      -- CR 508.1's declaration narrowed to one named creature. The whole point of
      -- the group: S.aggressiveAnswer attacks with EVERYTHING, which is the
      -- not-alone board rather than the alone one.
      only :: ObjectId.ObjectId -> Prompt.Prompt r -> r
      only oid p = case p of
        Prompt.DeclareAttackers _ _ ids -> filter (== oid) ids
        _ -> S.aggressiveAnswer p
      atDamage :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> GameState.GameState
      atDamage = S.runToStep (Phase.Combat CombatStep.CombatDamage)
   in Spec.describe s "Exalted" $ do
        -- The proving test, and the one that pins WHICH object the payload moves.
        -- alice's Aven Squire stays home while her Hill Giant attacks alone: the
        -- GIANT is 4/4 and the Squire is untouched. A payload written as prowess'
        -- Filter.IsSource would move the Squire's 1/1 and leave the Giant at 3/3,
        -- and a self-scoped condition would not fire at all -- one assertion over
        -- both, so neither can hide behind the other.
        Spec.it s "CR 702.83a whole card: the Squire stays home and the lone attacker is 4/4" $ do
          (gs, mine, _) <- board ["Aven Squire", "Hill Giant"] []
          case mine of
            [squire, giant] ->
              Spec.assertEqWith
                s
                "the attacking Giant took the +1/+1 and the Squire took none"
                (S.powerToughnessOf giant (atDamage (only giant) gs), S.powerToughnessOf squire (atDamage (only giant) gs))
                (Just (4, 4), Just (1, 1))
            _ -> Spec.assertFailure s "fixture should give alice a Squire and a Giant"
        -- CR 506.5's "the ONLY creature declared as an attacker", which is the
        -- count on GameEvent.AttackerDeclared. The SAME board as above, differing
        -- only in the declaration: with the Squire attacking too, nobody is alone
        -- and neither creature is pumped.
        Spec.it s "CR 506.5 two attackers is nobody attacking alone" $ do
          (gs, mine, _) <- board ["Aven Squire", "Hill Giant"] []
          case mine of
            [squire, giant] ->
              Spec.assertEqWith
                s
                "both are at their printed sizes"
                (S.powerToughnessOf giant (atDamage S.aggressiveAnswer gs), S.powerToughnessOf squire (atDamage S.aggressiveAnswer gs))
                (Just (3, 3), Just (1, 1))
            _ -> Spec.assertFailure s "fixture should give alice a Squire and a Giant"
        -- The same multiplicity one permanent over, asserted of the MINT because
        -- no printing in the pool carries exalted twice -- as flanking's, bushido's
        -- and prowess' instance cases are.
        Spec.it s "CR 603.2 two instances mint two abilities, both CR 506.5" $ do
          let abilities = Keyword.abilitiesFor Keyword.Type.Exalted 2
              expected =
                TriggerCondition.Attacks
                  ( AttackTrigger.Attacker
                      AttackerTrigger.defaultValue
                        { AttackerTrigger.creature = Filter.Type.And [Filter.Type.HasCardType CardType.Creature, Filter.Type.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)],
                          AttackerTrigger.company = AttackCompany.Alone AloneAmong.EveryAttacker
                        }
                  )
          Spec.assertEqWith s "two abilities" (Foldable.length abilities) 2
          Spec.assertEqWith s "each watching CR 506.5, filtered on the attacker's controller" (fmap TriggeredAbility.condition abilities) [expected, expected]

-- CR 702.134a's mentor, which rule 702 states as a triggered ability
-- and the FIRST whose ability TARGETS -- so this is the group that runs a
-- keyword-minted TargetSlot through CR 601.2c's choosing, and with it
-- Filter.Measures' OfSource operand, whose bound is the source's own power rather
-- than a literal.
--
-- Blade Instructor {2}{W} Creature -- Human Soldier 3/1 is the card: mentor and
-- nothing else, so every number below is the keyword's. Its fellow attackers are
-- the pool's vanillas, picked so no two readings land on the same pair -- a
-- mentored Goblin Piker is 3/2, which is neither its printed 2/1 nor the
-- Instructor's 3/1, and a mentored Icehide Golem is 3/3, which is neither.
--
-- Every reading is taken at the COMBAT DAMAGE step, after the trigger has
-- resolved in the declare attackers step and before damage is dealt, so the
-- counter is read directly rather than through what survives combat.
mentorSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
mentorSpec s registry =
  let board mine theirs = do
        ours <- traverse (S.printingOf s registry) mine
        yours <- traverse (S.printingOf s registry) theirs
        pure (S.combatBoardOf ours yours)
      -- CR 508.1's declaration narrowed to the named creatures, and CR 603.3d's
      -- target named outright. S.aggressiveAnswer attacks with everything and
      -- Replay.defaultAnswer would take whichever target sorts first, so a case
      -- that is about WHICH creature has to say both itself.
      plan :: [ObjectId.ObjectId] -> ObjectId.ObjectId -> Prompt.Prompt r -> r
      plan attackers target p = case p of
        Prompt.DeclareAttackers _ _ ids -> filter (\x -> Foldable.elem x attackers) ids
        Prompt.ChooseTargets _ _ _ sets -> fmap (const (Set.singleton (Recipient.ToCreature target))) sets
        _ -> S.aggressiveAnswer p
      atDamage :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> GameState.GameState
      atDamage = S.runToStep (Phase.Combat CombatStep.CombatDamage)
      -- CR 122.1: what is actually on the permanent, which a +1/+1 EFFECT would
      -- leave empty while reading the same 3/2.
      countersOn oid gs = maybe Map.empty Object.counters (Game.lookupObject oid gs)
   in Spec.describe s "Mentor" $ do
        -- The proving test. Both attack, the Instructor mentors the smaller
        -- attacker, and the assertion covers all three things at once: the
        -- counter lands on the TARGET, the bearer takes none, and what landed is
        -- a CR 122.1a counter rather than a pump.
        Spec.it s "CR 702.134a whole card: the mentored attacker takes a +1/+1 counter" $ do
          (gs, mine, _) <- board ["Blade Instructor", "Goblin Piker"] []
          case mine of
            [instructor, piker] -> do
              let after = atDamage (plan [instructor, piker] piker) gs
              Spec.assertEqWith
                s
                "the Piker is 3/2 and the Instructor is untouched"
                (S.powerToughnessOf piker after, S.powerToughnessOf instructor after)
                (Just (3, 2), Just (3, 1))
              Spec.assertEqWith s "and it is a counter" (countersOn piker after) (Map.singleton CounterKind.PlusOnePlusOne 1)
            _ -> Spec.assertFailure s "fixture should give alice an Instructor and a Piker"
        -- CR 603.3d, which sends a trigger through CR 601.2c-d: with TWO smaller
        -- attackers the rules leave which one open,
        -- so the controller is asked and the answer is honoured. More candidates
        -- than the slot needs, so the prompt cannot be short-circuited away.
        Spec.it s "CR 603.3d the controller picks which smaller attacker is mentored" $ do
          (gs, mine, _) <- board ["Blade Instructor", "Goblin Piker", "Icehide Golem"] []
          case mine of
            [instructor, piker, golem] -> do
              let after = atDamage (plan [instructor, piker, golem] golem) gs
              Spec.assertEqWith
                s
                "the Golem took the counter and the Piker did not"
                (S.powerToughnessOf golem after, S.powerToughnessOf piker after)
                (Just (3, 3), Just (2, 1))
            _ -> Spec.assertFailure s "fixture should give alice an Instructor, a Piker and a Golem"
        -- The bound is the SOURCE's power and not a number written into the
        -- ability: Hammer Dropper {2}{R}{W} Creature -- Giant Soldier 5/2 is the
        -- pool's other mentor, and the Hill Giant its 3-power sibling could not
        -- touch two cases up is a legal target for it -- same board, same
        -- declaration, only the mentor's power differs.
        Spec.it s "CR 702.134a a 5-power mentor reaches the 3/3 a 3-power one cannot" $ do
          (gs, mine, _) <- board ["Hammer Dropper", "Hill Giant"] []
          case mine of
            [dropper, giant] ->
              Spec.assertEqWith
                s
                "3 < 5, so the Giant is 4/4"
                (S.powerToughnessOf giant (atDamage (plan [dropper, giant] giant) gs))
                (Just (4, 4))
            _ -> Spec.assertFailure s "fixture should give alice a Dropper and a Giant"
        -- The same multiplicity asserted of the MINT, as exalted's and flanking's
        -- instance cases are, and with it the slot the gameplay cases above can
        -- only see through its effects: CR 508.3a's condition, and a target slot whose
        -- filter is the rule's two printed narrowings.
        Spec.it s "CR 702.134b two instances mint two targeting abilities" $ do
          let abilities = Keyword.abilitiesFor Keyword.Type.Mentor 2
              expectedSlot =
                TargetSlot.required
                  Pool.Creatures
                  (Just (Filter.Type.And [Filter.Type.IsAttacking Nothing, Filter.Type.Measures (Measures.MkMeasures Measure.Power Comparison.LessThan (Operand.OfSource Measure.Power))]))
              slotsOf ability = Foldable.concatMap (Map.elems . Mode.targetSlots) (Modal.modes (TriggeredAbility.modal ability))
          Spec.assertEqWith s "two abilities" (Foldable.length abilities) 2
          Spec.assertEqWith
            s
            "each watching CR 508.3a's declaration"
            (fmap TriggeredAbility.condition abilities)
            [TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue), TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue)]
          Spec.assertEqWith s "each with rule 702.134a's one slot" (Foldable.concatMap slotsOf abilities) [expectedSlot, expectedSlot]

-- CR 702.134c, the OTHER half of rule 702.134: not mentor's own attack trigger but
-- an ability that watches a mentor ability RESOLVE. "An ability that triggers
-- whenever a creature mentors another creature triggers whenever a mentor ability
-- whose source is the first creature and whose target is the second creature
-- resolves", which is TriggerCondition.AttachedCreatureMentors read off
-- GameEvent.Mentored.
--
-- Aegis of the Legion {R}{W} Artifact -- Equipment is the card and the only printing
-- that reads rule 702.134c: "Equipped creature gets +1/+1 and has mentor. Whenever
-- equipped creature mentors a creature, put a shield counter on that creature. Equip
-- {3}". Every case below equips it by fixture (CR 301.5a's attachment as a state,
-- not the ability that makes it), so what is under test is the trigger rather than
-- CR 702.6a's equip.
--
-- Hill Giant 3/3 wears it, which makes it a 4/4 with mentor -- so no number here is
-- printed on any card in the board: the mentor's 4 is the Equipment's bonus, the
-- mentored Goblin Piker's 3/2 is its printed 2/1 plus rule 702.134a's counter, and 4
-- is not 3 is not 2. The Aegis itself is a fourth reading again, holding no counters
-- at all.
--
-- What separates "a creature MENTORED another" from "a creature WITH MENTOR
-- attacked" is the pair of declarations: the Giant attacking beside the Piker
-- mentors it, and the Giant attacking ALONE triggers rule 702.134a all the same and
-- mentors nothing, rule 702.134a's target having to be an attacking creature. The
-- two boards are the same board; only the attackers differ.
mentorsTriggerSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
mentorsTriggerSpec s registry =
  let board mine = do
        ours <- traverse (S.printingOf s registry) mine
        pure (S.combatBoardOf ours [])
      plan :: [ObjectId.ObjectId] -> ObjectId.ObjectId -> Prompt.Prompt r -> r
      plan attackers target p = case p of
        Prompt.DeclareAttackers _ _ ids -> filter (\x -> Foldable.elem x attackers) ids
        Prompt.ChooseTargets _ _ _ sets -> fmap (const (Set.singleton (Recipient.ToCreature target))) sets
        _ -> S.aggressiveAnswer p
      atDamage :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> GameState.GameState
      atDamage = S.runToStep (Phase.Combat CombatStep.CombatDamage)
      countersOn oid gs = maybe Map.empty Object.counters (Game.lookupObject oid gs)
   in Spec.describe s "CR 702.134c a creature mentoring another" $ do
        -- The proving test, and the whole of rule 702.134c in one board: the mentor
        -- ability resolves, and the ability watching it puts its counter on the
        -- creature that was MENTORED -- rule 702.134c's "second creature", which is
        -- neither the Aegis (the ability's own source) nor the Giant (the first
        -- creature). Rule 702.134a's +1/+1 counter sits beside it on the same
        -- permanent, so the two kinds are told apart rather than counted together.
        Spec.it s "CR 702.134c the mentored creature takes the shield counter" $ do
          (gs, mine, _) <- board ["Hill Giant", "Goblin Piker", "Aegis of the Legion"]
          case mine of
            [giant, piker, aegis] -> do
              let after = atDamage (plan [giant, piker] piker) (S.attach aegis giant gs)
              Spec.assertEqWith
                s
                "the Piker carries rule 702.134a's counter and rule 702.134c's"
                (countersOn piker after)
                (Map.fromList [(CounterKind.PlusOnePlusOne, 1), (CounterKind.Shield, 1)])
              Spec.assertEqWith
                s
                "and neither the mentor nor the Equipment carries either"
                (countersOn giant after, countersOn aegis after)
                (Map.empty, Map.empty)
              Spec.assertEqWith
                s
                "the equipped Giant is a 4/4 and the mentored Piker a 3/2"
                (S.powerToughnessOf giant after, S.powerToughnessOf piker after)
                (Just (4, 4), Just (3, 2))
            _ -> Spec.assertFailure s "fixture should give alice a Giant, a Piker and an Aegis"
        -- CR 122.6: BOTH counters go on through the placement funnel, so a CR 614.16
        -- replacement reaches them. Doubling Season ({5}{G}, "If an effect would put
        -- one or more counters on a permanent you control, it puts twice that many")
        -- doubles each, and 2 and 2 is a different reading from 1 and 1: rule
        -- 702.134a's counter would not double if the mentor opcode wrote it straight
        -- onto the permanent, and rule 702.134c's would not if the shield counter
        -- did.
        Spec.it s "CR 122.6 Doubling Season doubles both of them" $ do
          (gs, mine, _) <- board ["Hill Giant", "Goblin Piker", "Aegis of the Legion", "Doubling Season"]
          case mine of
            [giant, piker, aegis, _] -> do
              let after = atDamage (plan [giant, piker] piker) (S.attach aegis giant gs)
              Spec.assertEqWith
                s
                "two of each"
                (countersOn piker after)
                (Map.fromList [(CounterKind.PlusOnePlusOne, 2), (CounterKind.Shield, 2)])
              Spec.assertEqWith s "so the Piker is a 4/3" (S.powerToughnessOf piker after) (Just (4, 3))
            _ -> Spec.assertFailure s "fixture should give alice a Giant, a Piker, an Aegis and a Doubling Season"
        -- The same funnel narrowed to ONE of the two kinds, which is what tells the
        -- readings apart that Doubling Season above leaves symmetrical: Hardened
        -- Scales ({G}, "If one or more +1/+1 counters would be put on a creature you
        -- control, that many plus one are put instead") reaches rule 702.134a's
        -- counter and not rule 702.134c's, so the Piker ends on two +1/+1 counters
        -- and one shield counter -- a pair no other reading of this board produces.
        Spec.it s "CR 614.1 Hardened Scales reaches the +1/+1 counter alone" $ do
          (gs, mine, _) <- board ["Hill Giant", "Goblin Piker", "Aegis of the Legion", "Hardened Scales"]
          case mine of
            [giant, piker, aegis, _] -> do
              let after = atDamage (plan [giant, piker] piker) (S.attach aegis giant gs)
              Spec.assertEqWith
                s
                "two +1/+1 counters, one shield counter"
                (countersOn piker after)
                (Map.fromList [(CounterKind.PlusOnePlusOne, 2), (CounterKind.Shield, 1)])
            _ -> Spec.assertFailure s "fixture should give alice a Giant, a Piker, an Aegis and a Hardened Scales"
        -- CR 301.5f's "equipped creature", which is the whole of what the condition
        -- narrows by. A mentoring happens -- Blade Instructor's own printed mentor
        -- (CR 702.134a) puts its counter on the Piker -- and the Aegis, worn by an
        -- Icehide Golem that stayed home, is watching the wrong creature, so no
        -- shield counter is put. An engine that read the condition as "a creature
        -- mentors" rather than "equipped creature mentors" would fire here.
        Spec.it s "CR 702.134c another creature's mentoring is not the equipped creature's" $ do
          (gs, mine, _) <- board ["Blade Instructor", "Goblin Piker", "Icehide Golem", "Aegis of the Legion"]
          case mine of
            [instructor, piker, golem, aegis] -> do
              let after = atDamage (plan [instructor, piker] piker) (S.attach aegis golem gs)
              Spec.assertEqWith
                s
                "the Instructor's counter landed and no shield counter did"
                (countersOn piker after)
                (Map.singleton CounterKind.PlusOnePlusOne 1)
              Spec.assertEqWith
                s
                "nor anywhere else"
                (countersOn golem after, countersOn instructor after, countersOn aegis after)
                (Map.empty, Map.empty, Map.empty)
            _ -> Spec.assertFailure s "fixture should give alice an Instructor, a Piker, a Golem and an Aegis"

-- CR 702.149a's training, which rule 702 states as a triggered
-- ability -- and the first whose trigger CONDITION reads the rest of the
-- declaration, through a power comparison against the source power
-- AttackCompany.WithAnother supplies.
--
-- Apprentice Sharpshooter {2}{G} Creature -- Human Archer 1/4 is the card: reach
-- and training, and reach touches nothing here, so every number below is the
-- keyword's. Its 1 power is what the companions are measured against -- Goblin
-- Piker's 2 clears it, a second Sharpshooter's 1 does not.
--
-- Readings are taken at the DECLARE BLOCKERS step, one step after the trigger
-- resolves, so the counter is read before combat damage can move anything.
trainingSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
trainingSpec s _ =
  Spec.describe s "Training" $ do
    -- The same multiplicity asserted of the MINT, as mentor's and flanking's
    -- instance cases are: CR 702.149b says each instance triggers separately,
    -- and no card in the pool prints training twice.
    Spec.it s "CR 702.149b two instances mint two abilities" $ do
      let abilities = Keyword.abilitiesFor Keyword.Type.Training 2
          expected =
            TriggerCondition.Attacks
              ( AttackTrigger.Attacker
                  AttackerTrigger.defaultValue
                    { AttackerTrigger.company = AttackCompany.WithAnother (Filter.Type.And [Filter.Type.HasCardType CardType.Creature, Filter.Type.Measures (Measures.MkMeasures Measure.Power Comparison.GreaterThan (Operand.OfSource Measure.Power))])
                    }
              )
      Spec.assertEqWith s "two abilities" (Foldable.length abilities) 2
      Spec.assertEqWith
        s
        "each watching CR 702.149a's declaration"
        (fmap TriggeredAbility.condition abilities)
        [expected, expected]

-- CR 702.39a's provoke, which rule 702 states as a triggered
-- ability and the FIRST whose payload creates a CR 509.1c blocking REQUIREMENT
-- -- so this is the group that runs a resolution-created requirement through the
-- declare blockers step, and with it Filter.ControlledByRole Defending.
--
-- Goblin Grappler {R} Creature -- Goblin 1/1 is the card: provoke and nothing
-- else, so every reading below is the keyword's. Its victims are the pool's
-- vanillas.
--
-- The gameplay cases are scenarios (cr-702-39a-*, cr-508-5-*); the mint stays here.
provokeSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
provokeSpec s _ =
  Spec.describe s "Provoke" $ do
    -- CR 702.39b's instances, asserted of the MINT as mentor's are, and with
    -- them the slot the gameplay cases can only see through its effects: CR
    -- 508.3a's condition, and rule 702.39a's one printed narrowing.
    Spec.it s "CR 702.39b two instances mint two targeting abilities" $ do
      let abilities = Keyword.abilitiesFor Keyword.Type.Provoke 2
          expectedSlot = TargetSlot.required Pool.Creatures (Just (Filter.Type.ControlledByRole PlayerRole.Defending))
          slotsOf ability = Foldable.concatMap (Map.elems . Mode.targetSlots) (Modal.modes (TriggeredAbility.modal ability))
      Spec.assertEqWith s "two abilities" (Foldable.length abilities) 2
      Spec.assertEqWith
        s
        "each on CR 508.3a's condition"
        (fmap TriggeredAbility.condition abilities)
        [TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue), TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue)]
      Spec.assertEqWith s "each with rule 702.39a's one slot" (Foldable.concatMap slotsOf abilities) [expectedSlot, expectedSlot]

-- CR 702.112a's renown, which rule 702 states as a triggered
-- ability -- and the first minted one carrying an intervening "if" (CR 603.4),
-- which is the whole of why it fires once and not once per connection.
--
-- Rhox Maulers {4}{G} Creature -- Rhino Soldier 4/4 is the card: trample and
-- renown 2. The 2 is what separates "N counters" from "a counter"; the trample is
-- why the blocked case needs a blocker that absorbs all four damage (Apprentice
-- Sharpshooter, 1/4), since a smaller one would let renown's own event through.
--
-- Valeron Wardens {2}{G} Creature -- Human Monk 1/3 is the second card, and a
-- printing that WATCHES the designation (as Relic Seeker does): renown 2 plus
-- "whenever a creature you control becomes renowned, draw a card" (CR
-- 702.112b's marker read by something other than renown itself).
--
-- CR 702.112b's "until it leaves the battlefield" is read on Object.newIncarnation
-- directly, below. Parun.SetupSpec's "no per-incarnation state survives" case does
-- NOT cover it -- that case asks whether the forgetting is idempotent, which is
-- blind to a field it never touches.
-- CR 702.100d: each instance of evolve triggers separately, asserted of the MINT
-- since no printing carries evolve twice. The gameplay cases are scenarios under
-- data/scenarios/attack-keyword-trigger/ (cr-702-100a-*, cr-608-2a-*, cr-608-2h-*).
evolveSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
evolveSpec s _ =
  Spec.describe s "Evolve" $ do
    Spec.it s "CR 702.100d two instances mint two abilities" $ do
      let abilities = Keyword.abilitiesFor Keyword.Type.Evolve 2
          expected =
            TriggerCondition.Enters (EntersTrigger.matching (Filter.Type.And [Filter.Type.HasCardType CardType.Creature, Filter.Type.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]))
      Spec.assertEqWith s "two abilities" (Foldable.length abilities) 2
      Spec.assertEqWith
        s
        "each watching CR 603.6a's entry"
        (fmap TriggeredAbility.condition abilities)
        [expected, expected]

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Trigger" $ do
  frenzySpec s registry
  exaltedSpec s registry
  mentorSpec s registry
  mentorsTriggerSpec s registry
  trainingSpec s registry
  provokeSpec s registry
  evolveSpec s registry
