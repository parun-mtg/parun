{-# LANGUAGE Safe #-}

-- CR 602.2 over the whole resolver: Parun.Engine.Activate.Announce's activation
-- with the performer Parun.Engine.Resolve.Effect builds, which sits above it so
-- that an effect can activate an ability too.
module Parun.Engine.Activate where

import qualified Control.Monad as Monad
import qualified Parun.Engine.Activate.Announce as Announce
import qualified Parun.Engine.Resolve.Common as Resolve
import qualified Parun.Engine.Resolve.Effect as Resolve
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Completion as Completion
import qualified Parun.Types.Game as Game
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Result as Result

-- The no-subgame activation, for tests: a triggered mana ability that plays a
-- subgame while the cost is paid would draw. Engine's live loop uses
-- activateAbilityWith.
activateAbility :: PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Game.Game ()
activateAbility pid srcId ability = Monad.void (activateAbilityWith (const False) Resolve.noSubgame pid srcId ability)

-- CR 602.2: a player activates the ability, paying its own cost. `runSubgame`
-- is the injected nested-game runner, and `refused` Announce.activateAbility's.
activateAbilityWith :: (Completion.Completion -> Bool) -> Game.Game Result.Result -> PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Game.Game (Maybe Completion.Completion)
activateAbilityWith refused runSubgame = Announce.activateAbility Nothing refused (Resolve.performManaAbility runSubgame)
