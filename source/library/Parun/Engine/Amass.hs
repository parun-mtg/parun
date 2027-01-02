{-# LANGUAGE Safe #-}

-- | CR 701.47, "amass [subtype] N", and CR 701.71, "empower Jace N": the whole
-- of both keyword actions, which share one shape. Casing on the AmassKind is casing on the rulebook's keyword action,
-- never on an EFFECT's identity.
module Parun.Engine.Amass where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Create as Event
import qualified Parun.Engine.Event.Mint as Event
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AmassKind as AmassKind
import qualified Parun.Types.Card as Card
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.CounterCause as CounterCause
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerInstruction as PlayerInstruction
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.ProposedEvent as ProposedEvent
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Subtype as Subtype.Type
import qualified Parun.Types.TapState as TapState

tokenOf :: AmassKind.AmassKind -> Card.Card
tokenOf kind = case kind of
  AmassKind.Army subtype color -> Keyword.armyToken subtype color
  AmassKind.EmpowerJace -> Keyword.jaceToken

counterKindOf :: AmassKind.AmassKind -> CounterKind.CounterKind keyword
counterKindOf kind = case kind of
  AmassKind.Army _ _ -> CounterKind.PlusOnePlusOne
  AmassKind.EmpowerJace -> CounterKind.Loyalty

-- | The pool the choice is made out of: armiesOf, or CR 701.71a's, the PROJECTED
-- type and subtype (CR 613.1d) and a token (CR 111.1), so a Jace CARD is not a
-- candidate.
candidatesOf :: AmassKind.AmassKind -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
candidatesOf kind pid gs = case kind of
  AmassKind.Army _ _ -> armiesOf pid gs
  AmassKind.EmpowerJace ->
    List.sort
      ( filter
          (\oid -> Projection.isPlaneswalkerOf oid gs && Set.member (Subtype.Type.Listed ListedSubtype.Jace) (Projection.subtypesOf oid gs) && Game.isToken oid gs)
          (Projection.controls pid gs)
      )

-- | CR 701.47a's "an Army creature you control", ascending so that both the
-- single-candidate shortcut and a transcript are deterministic. BOTH conjuncts
-- are the rule's, and both the PROJECTED questions (CR 613.1d's layer 4).
armiesOf :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
armiesOf pid gs =
  List.sort
    ( filter
        (\oid -> Projection.isCreatureOf oid gs && Set.member (Subtype.Type.Listed ListedSubtype.Army) (Projection.subtypesOf oid gs))
        (Projection.controls pid gs)
    )

-- | CR 701.47a, or CR 701.71a once CR 614.1a's replacements of the instruction
-- have settled it. A replaced one does not happen (CR 614.6).
amass :: Settle.Settle -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> AmassKind.AmassKind -> Natural.Natural -> Game.Type.Game (Maybe ObjectId.ObjectId)
amass settle pid source resolving kind n = case kind of
  AmassKind.Army _ _ -> amassOnce settle pid source resolving kind n
  AmassKind.EmpowerJace -> do
    outcome <- Event.applyReplacementsIn settle Nothing Set.empty Set.empty (ProposedEvent.WouldPerform PlayerInstruction.EmpowerJace Nothing pid n)
    case outcome >>= Replacement.asPerformed PlayerInstruction.EmpowerJace of
      Nothing -> pure Nothing
      Just (performer, count) -> amassOnce settle performer source resolving kind count

-- | CR 701.47a or 701.71a, in the order both rules fix: the token BEFORE the
-- choice, so a player who controlled none is choosing among the one they now do.
--
-- Amass only: CR 205.1b's type addition, a timestamped layer-4 continuous effect
-- with Expiry.Never, rule 701.47a stating no duration. Skipped when the Army's
-- projected types already have the subtype, which is the rule's own "if it isn't
-- a [subtype]" and not an optimisation.
--
-- ANSWERS the object chosen, CR 701.47c's "the amassed Army". Nothing is the
-- empty pool.
amassOnce :: Settle.Settle -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> AmassKind.AmassKind -> Natural.Natural -> Game.Type.Game (Maybe ObjectId.ObjectId)
amassOnce settle pid source resolving kind n = do
  gs0 <- State.get
  Monad.when (Foldable.null (candidatesOf kind pid gs0)) $ do
    Monad.void
      -- Entered before the choice below, which may pick it.
      . Event.enteringNow
      $ Event.createTokens settle pid (NonEmpty.singleton (tokenOf kind, Nothing, 1)) Nothing TapState.Untapped Map.empty [] Nothing Set.empty False
    -- CR 603.8: the 0/0 stands before its counters.
    State.modify' Trigger.fileBoards
  gs1 <- State.get
  -- CR 701.47b: an impossible choice is not a failed amass. Neither rule is a
  -- "may".
  picked <- Game.chooseAmong (\decider asked -> Prompt.ChooseAmass decider asked resolving) pid (candidatesOf kind pid gs1)
  case picked of
    Nothing -> pure Nothing
    Just chosen -> do
      Monad.when (n > 0)
        . Monad.void
        $ Event.putCounters (CounterCause.ByEffect pid) chosen (counterKindOf kind) n
      gs2 <- State.get
      case kind of
        AmassKind.EmpowerJace -> pure ()
        AmassKind.Army subtype _ ->
          Monad.unless (Set.member subtype (Projection.subtypesOf chosen gs2)) $ do
            -- CR 603.8: the counters are on it before it gains the subtype.
            let (ts, gs3) = Game.freshTimestamp (Trigger.fileBoards gs2)
                effect =
                  ContinuousEffect.MkContinuousEffect
                    { ContinuousEffect.source = source,
                      ContinuousEffect.timestamp = ts,
                      ContinuousEffect.expiry = Expiry.Never,
                      ContinuousEffect.modification = Modification.CreatureSubtype ChangeMode.InAddition subtype,
                      ContinuousEffect.textBoxes = Nothing,
                      ContinuousEffect.affected = Affected.TheseObjects (Set.singleton chosen)
                    }
            State.put gs3 {GameState.stored = (GameState.stored gs3) {StoredEffects.continuousEffects = effect : StoredEffects.continuousEffects (GameState.stored gs3)}}
      pure (Just chosen)
