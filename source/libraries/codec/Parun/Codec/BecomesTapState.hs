{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.BecomesTapState where

import Control.Monad ((>=>))
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Codec.ActingPermanent as ActingPermanent
import qualified Parun.Codec.Batching as Batching
import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.KeywordFamily as KeywordFamily
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.TapCause as TapCause
import qualified Parun.Codec.TapState as TapState
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Batching as Batching.Type
import qualified Parun.Types.BecomesTapState as BecomesTapState
import qualified Parun.Types.TapCause as TapCause.Type
import qualified Parun.Types.TapState as TapState.Type

-- | A bare object keyed by the record's field names. The status and the actor
-- are required; EachOccurrence, no paying keyword, any tapper, any cause and no
-- "while" write no key.
--
-- Unprinted: a tapper beside an untap or a paying keyword, which the events
-- carrying those never name, and a cause beside any of the three or naming the
-- declaration itself. Each is refused, and Parun.Codec.BecomesTapStateSpec's
-- "rejects" cases prove the refusals.
codec :: Codec.Codec BecomesTapState.BecomesTapState
codec = Fields.objectWith (tapperOnPlainTap >=> causeOnPlainTap) $ do
  status <- Fields.required "status" TapState.codec BecomesTapState.status
  actor <- Fields.required "actor" ActingPermanent.codec BecomesTapState.actor
  batching <- Fields.defaulted "batching" Batching.Type.EachOccurrence Batching.codec BecomesTapState.batching
  paying <- Fields.defaulted "paying" Nothing (Common.maybe KeywordFamily.codec) BecomesTapState.paying
  tapper <- Fields.defaulted "tapper" Nothing (Common.maybe PlayerRelation.codec) BecomesTapState.tapper
  cause <- Fields.defaulted "cause" Nothing (Common.maybe TapCause.codec) BecomesTapState.cause
  while_ <- Fields.defaulted "while" Nothing (Common.maybe Condition.codec) BecomesTapState.while
  pure BecomesTapState.MkBecomesTapState {BecomesTapState.status = status, BecomesTapState.actor = actor, BecomesTapState.batching = batching, BecomesTapState.paying = paying, BecomesTapState.tapper = tapper, BecomesTapState.cause = cause, BecomesTapState.while = while_}

tapperOnPlainTap :: BecomesTapState.BecomesTapState -> Either Text.Text BecomesTapState.BecomesTapState
tapperOnPlainTap watched
  | Maybe.isJust (BecomesTapState.tapper watched) && (BecomesTapState.status watched == TapState.Type.Untapped || Maybe.isJust (BecomesTapState.paying watched)) = Left (Text.pack "BecomesTapState: a tapper beside an untap or a paying keyword is unprinted and not supported")
  | otherwise = Right watched

causeOnPlainTap :: BecomesTapState.BecomesTapState -> Either Text.Text BecomesTapState.BecomesTapState
causeOnPlainTap watched = case BecomesTapState.cause watched of
  Nothing -> Right watched
  Just TapCause.Type.OtherTap
    | BecomesTapState.status watched == TapState.Type.Tapped && Maybe.isNothing (BecomesTapState.paying watched) && Maybe.isNothing (BecomesTapState.tapper watched) -> Right watched
  Just _ -> Left (Text.pack "BecomesTapState: a cause beside an untap, a paying keyword or a tapper, or naming the attack declaration, is unprinted and not supported")
