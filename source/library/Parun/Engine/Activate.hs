{-# LANGUAGE Safe #-}

module Parun.Engine.Activate where

import qualified Control.Monad as Monad
import qualified Parun.Engine.Activate.Core as Core
import qualified Parun.Engine.Resolve.Common as Resolve
import qualified Parun.Engine.Resolve.Effect as Resolve
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Completion as Completion
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Result as Result

-- The no-subgame activation, for tests: a triggered mana ability that plays a
-- subgame while the cost is paid would draw. Engine's live loop uses
-- activateAbilityWith.
activateAbility :: PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Game.Type.Game ()
activateAbility pid srcId ability = Monad.void (activateAbilityWith (const False) Resolve.noSubgame pid srcId ability)

-- CR 602.2, `runSubgame` being the injected nested-game runner, for a subgame a
-- triggered mana ability starts while the cost is paid (CR 605.4a).
activateAbilityWith :: (Completion.Completion -> Bool) -> Game.Type.Game Result.Result -> PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Game.Type.Game (Maybe Completion.Completion)
activateAbilityWith refused runSubgame = Core.activateAbilityPerforming refused (Resolve.performManaAbility runSubgame)
