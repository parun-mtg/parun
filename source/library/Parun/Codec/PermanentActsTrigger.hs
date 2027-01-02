{-# LANGUAGE Safe #-}

module Parun.Codec.PermanentActsTrigger where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Codec.AbilityName as AbilityName
import qualified Parun.Codec.ActingPermanent as ActingPermanent
import qualified Parun.Codec.Batching as Batching
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.PermanentAction as PermanentAction
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Batching as Batching.Type
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction.Type
import qualified Parun.Types.PermanentActsTrigger as PermanentActsTrigger

-- | A bare object keyed by the record's field names; no Filter, no payer, no
-- name and EachOccurrence write no key.
--
-- Refuses TurnFaceUp, which Parun.Types.TriggerCondition's TurnedFaceUp
-- watches.
--
-- Unprinted: a payer beside an action no player is named for, which no event
-- would match.
codec :: Codec.Codec PermanentActsTrigger.PermanentActsTrigger
codec =
  Fields.objectWith (payerOnPayment Monad.>=> notTurnedFaceUp) $
    ( \action actor revealed payer linked batching ->
        PermanentActsTrigger.MkPermanentActsTrigger
          { PermanentActsTrigger.acted = PermanentActed.MkPermanentActed {PermanentActed.action = action, PermanentActed.permanent = actor, PermanentActed.revealed = revealed, PermanentActed.spent = (), PermanentActed.payer = payer, PermanentActed.linked = linked},
            PermanentActsTrigger.batching = batching
          }
    )
      <$> Fields.required "action" PermanentAction.codec (PermanentActed.action . PermanentActsTrigger.acted)
      <*> Fields.required "permanent" ActingPermanent.codec (PermanentActed.permanent . PermanentActsTrigger.acted)
      <*> Fields.defaulted "revealed" Nothing (Common.maybe (Filter.codec Keyword.codec)) (PermanentActed.revealed . PermanentActsTrigger.acted)
      <*> Fields.defaulted "payer" Nothing (Common.maybe PlayerRelation.codec) (PermanentActed.payer . PermanentActsTrigger.acted)
      <*> Fields.defaulted "linked" Nothing (Common.maybe AbilityName.codec) (PermanentActed.linked . PermanentActsTrigger.acted)
      <*> Fields.defaulted "batching" Batching.Type.EachOccurrence Batching.codec PermanentActsTrigger.batching

payerOnPayment :: PermanentActsTrigger.PermanentActsTrigger -> Either Text.Text PermanentActsTrigger.PermanentActsTrigger
payerOnPayment watched =
  let acted = PermanentActsTrigger.acted watched
   in if Maybe.isJust (PermanentActed.payer acted) && Foldable.notElem (PermanentActed.action acted) [PermanentAction.Type.PayEcho, PermanentAction.Type.PayCumulativeUpkeep, PermanentAction.Type.Mutate, PermanentAction.Type.Augment, PermanentAction.Type.FullyStation]
        then Left (Text.pack "PermanentActs: a payer beside an action no player is named for is unprinted and not supported")
        else Right watched

notTurnedFaceUp :: PermanentActsTrigger.PermanentActsTrigger -> Either Text.Text PermanentActsTrigger.PermanentActsTrigger
notTurnedFaceUp watched =
  if PermanentActed.action (PermanentActsTrigger.acted watched) == PermanentAction.Type.TurnFaceUp
    then Left (Text.pack "PermanentActs: a permanent turned face up is watched by TurnedFaceUp")
    else Right watched
