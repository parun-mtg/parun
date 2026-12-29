{-# LANGUAGE Safe #-}

-- | CR 729: the inherent triggered ability rule 729.1 writes out, which has no
-- source, so the rules core mints it. The counters are PlayerCounterKind.Rad on
-- Player.counters.
--
-- Composed of ordinary opcodes, but for CR 729.1a's "life loss from radiation":
-- the loss carries LifeLossCause.ByRadiation, which Strong, the Brutish
-- Thespian's replacement narrows by. data/scenarios/rad's
-- cr-729-1a-the-loss-from-radiation-becomes-a-gain-and-damage-on proves it.
module Parun.Engine.Rad where

import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified Parun.Engine.Mint as Mint
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LifeLoss as LifeLoss
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.Mill as Mill
import qualified Parun.Types.MillTally as MillTally
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCounterTally as PlayerCounterTally
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RemovePlayerCounters as RemovePlayerCounters
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnScope as TurnScope

-- | The slot rule 729.1's mill binds its count into, for the two clauses after
-- it to read back as Quantity.InSlot -- "for each nonland card milled this way".
--
-- An ordinary slot name, not a reserved one: it is written mid-resolution by
-- Resolve's Mill arm onto the effect's own source, which is exactly where Bane
-- of Progress' "destroyed this way" is written. No card can collide with it,
-- this ability being the only thing that ever reads it.
milledSlot :: SlotName.SlotName
milledSlot = SlotName.MkSlotName (Text.pack "milledThisWay")

-- | CR 729.1's "nonland card". A card type question, judged against each milled
-- card's own CR 613 projection (Resolve's Mill arm): rule 613.1 names no zone, so
-- a layer-4 effect that makes a library card a land is one this rule sees.
nonland :: Filter.Filter Keyword.Keyword
nonland = Filter.Not (Filter.HasCardType CardType.Land)

-- | CR 729.1's intervening "if": "if that player has one or more rad counters".
-- "That player" is the one whose precombat main phase began, who is this
-- ability's controller, so PlayerRelation.You resolves it.
hasRadCounters :: Condition.Condition
hasRadCounters =
  Condition.Compares
    ( Compares.MkCompares
        (Quantity.PlayerCounters (PlayerCounterTally.MkPlayerCounterTally (PlayerRef.Relative PlayerRelation.You) (Just PlayerCounterKind.Rad)))
        Comparison.AtLeast
        (Quantity.Literal 1)
    )

-- | CR 729.1. Three effects in ONE mode, in the order the rule states them,
-- because the second and third read what the first counted (CR 608.2c).
--
-- The intervening "if" is checked on resolution too (CR 603.4, 608.2a): this
-- ability REMOVES the counters it fires on, so a second instance waiting behind
-- the first must find none and do nothing.
ability :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)
ability =
  Mint.triggerIf
    -- CR 500.1 / 505.1a: a turn has exactly one precombat main phase and it is
    -- the active player's, so @Relative You@ plus the active player as this
    -- ability's controller IS rule 729.1's "each player's precombat main
    -- phase" -- the rule quantifies over turns, not over the players of one.
    (TriggerCondition.StepBegins (StepBegins.MkStepBegins Phase.PrecombatMain Nothing (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You))))
    hasRadCounters
    ( Seq.fromList
        [ -- "that player mills a number of cards equal to the
          -- number of rad counters they have", counting the
          -- nonland cards it milled.
          Effect.Mill
            ( Mill.MkMill
                (PlayerRef.Relative PlayerRelation.You)
                (Quantity.PlayerCounters (PlayerCounterTally.MkPlayerCounterTally (PlayerRef.Relative PlayerRelation.You) (Just PlayerCounterKind.Rad)))
                (Just (MillTally.MkMillTally {MillTally.slot = milledSlot, MillTally.filter = nonland}))
                -- CR 701.17c's slot: rule 729.1 looks back at how MANY
                -- cards were milled, never at which.
                Nothing
            ),
          -- "for each nonland card milled this way, that player
          -- loses 1 life" -- one life per card, which is the count
          -- itself.
          --
          -- CR 729.1a's cause, the one field of this ability that no card could
          -- have written: rule 729.1a makes "life loss from radiation" mean a
          -- loss this very ability caused, so the loss says so and
          -- Parun.Engine.Replacement.applies narrows by it.
          Effect.LoseLife
            ( LifeLoss.MkLifeLoss
                (PlayerRef.Relative PlayerRelation.You)
                (Quantity.InSlot milledSlot)
                LifeLossCause.ByRadiation
                Nothing
            ),
          -- "and removes one rad counter from themselves",
          -- likewise once per card.
          Effect.RemovePlayerCounters (RemovePlayerCounters.MkRemovePlayerCounters (PlayerRef.Relative PlayerRelation.You) PlayerCounterKind.Rad (Quantity.InSlot milledSlot) Nothing)
        ]
    )

-- | CR 729.1: the ability, paired with each active player, for
-- Parun.Engine.Event.Trigger.inherentTriggers. Under the shared team turns
-- option each member of the active team has one (CR 805.4d).
abilities :: GameState.GameState -> [(PlayerId.PlayerId, TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))]
abilities gs = fmap (\pid -> (pid, ability)) (Turn.activePlayers gs)
