{-# LANGUAGE Safe #-}

module Parun.Codec.PickedAct where

import qualified Parun.Codec.CausedAct as CausedAct
import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.PickedAct as PickedAct

-- | 'Arm.keyed', so a caused act stays Parun.Codec.CausedAct's bare tag and
-- only an act with a payload is an object: @{"AttachTo": "token"}@.
codec :: Codec.Codec PickedAct.PickedAct
codec =
  Arm.keyed
    tagOf
    ( fmap (\act -> Arm.nullary (CausedAct.tagOf act) (PickedAct.Caused act)) CausedAct.values
        <> [ Arm.payload "AttachTo" SlotName.codec PickedAct.AttachTo (\x -> case x of PickedAct.AttachTo slot -> Just slot; _ -> Nothing),
             Arm.nullary "AttachSource" PickedAct.AttachSource,
             Arm.payload "PutCounter" (CounterKind.codec Keyword.codec) PickedAct.PutCounter (\x -> case x of PickedAct.PutCounter kind -> Just kind; _ -> Nothing),
             Arm.nullary "PutOntoBattlefield" PickedAct.PutOntoBattlefield
           ]
    )

tagOf :: PickedAct.PickedAct -> String
tagOf act = case act of
  PickedAct.Caused caused -> CausedAct.tagOf caused
  PickedAct.AttachTo _ -> "AttachTo"
  PickedAct.AttachSource -> "AttachSource"
  PickedAct.PutCounter _ -> "PutCounter"
  PickedAct.PutOntoBattlefield -> "PutOntoBattlefield"
