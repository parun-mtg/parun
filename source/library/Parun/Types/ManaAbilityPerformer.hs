{-# LANGUAGE Safe #-}

module Parun.Types.ManaAbilityPerformer where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Game as Game
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PendingTrigger as PendingTrigger
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SlotName as SlotName

-- | CR 405.6c: how the payment path runs a mana ability's non-mana effects
-- where it stands (CR 605.3b), passed in because Parun.Engine.Resolve sits
-- above Parun.Engine.Cost.
--
-- No default: one would silently drop the damage Ancient Tomb deals at
-- whichever call site forgot it.
data ManaAbilityPerformer = MkManaAbilityPerformer
  { -- | CR 405.6c / 608.2c: run these effects, and answer the slots with those they bound added.
    effects :: ObjectId.ObjectId -> Maybe AbilityName.AbilityName -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> Game.Game (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)),
    -- | CR 605.4a: apply one triggered mana ability where it stands, without the stack.
    triggered :: PendingTrigger.PendingTrigger -> Game.Game (),
    -- | CR 118.12: offer a clause's cost, given the answers so far by ordinal; says if it happens.
    payGate :: ObjectId.ObjectId -> PlayerId.PlayerId -> ClauseIndex.ClauseIndex -> PayGate.PayGate -> Map.Map ClauseIndex.ClauseIndex (Map.Map PlayerId.PlayerId (Maybe Natural.Natural)) -> Game.Game (Bool, Map.Map ClauseIndex.ClauseIndex (Map.Map PlayerId.PlayerId (Maybe Natural.Natural))),
    -- | CR 603.5 / 608.2d: ask a clause's "may"; the slots with who took it added, or Nothing if nobody did.
    optional :: ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ClauseIndex.ClauseIndex -> Clause.Clause Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Game.Game (Maybe (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient))),
    -- | CR 614.11a's queued effects, CR 706's roll and CR 705.1's reflip window.
    settle :: Settle.Settle
  }
