{-# LANGUAGE Safe #-}

module Parun.Codec.ForEach where

import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.LoopMembers as LoopMembers
import qualified Parun.Codec.LoopOrder as LoopOrder
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.PayBranch as PayBranch
import qualified Parun.Codec.PayGate as PayGate
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.PayGate as PayGate.Type

-- | The effect codec is a parameter so that neither module has to name the
-- other (Parun.Types.ForEach).
--
-- The structural fields are required: a loop with no body or no name for its
-- member is an author's mistake. `individually` defaults to False, simultaneous
-- processing being CR 608.2f's own default, and `members` to LoopMembers.Every,
-- a card stating only "you may". `payGate` defaults to Nothing and `order` to
-- CR 101.4's APNAP order. `outcomes` defaults to none, and is refused without a
-- gate or under the gate's own branch, which `body` is.
codec ::
  (Eq effect, Typeable.Typeable effect) =>
  Codec.Codec effect ->
  Codec.Codec (ForEach.ForEach effect)
codec effectCodec =
  Fields.objectWith gatedOutcomes $
    ForEach.MkForEach
      <$> Fields.required "ref" ObjectRef.codec ForEach.ref
      <*> Fields.defaulted "members" LoopMembers.Every LoopMembers.codec ForEach.members
      <*> Fields.required "slot" SlotName.codec ForEach.slot
      <*> Fields.required "body" (Common.seq effectCodec) ForEach.body
      <*> Fields.defaulted "individually" False Common.boolean ForEach.individually
      <*> Fields.defaulted "payGate" Nothing (Common.maybe PayGate.codec) ForEach.payGate
      <*> Fields.defaulted "outcomes" Map.empty (Common.keyedList (Common.keyValue PayBranch.codec (Common.seq effectCodec))) ForEach.outcomes
      <*> Fields.defaulted "order" LoopOrder.Apnap LoopOrder.codec ForEach.order

gatedOutcomes :: ForEach.ForEach effect -> Either Text.Text (ForEach.ForEach effect)
gatedOutcomes loop = case ForEach.payGate loop of
  _ | Map.null (ForEach.outcomes loop) -> Right loop
  Just gate | Map.notMember (PayGate.Type.branch gate) (ForEach.outcomes loop) -> Right loop
  _ -> Left (Text.pack "ForEach: outcomes need a payGate, and not under its own branch")
