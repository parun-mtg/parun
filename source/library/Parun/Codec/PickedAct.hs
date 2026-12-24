{-# LANGUAGE Safe #-}

module Parun.Codec.PickedAct where

import qualified Parun.Codec.CausedAct as CausedAct
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.PickedAct as PickedAct

-- | 'Arm.keyed', so a caused act stays Parun.Codec.CausedAct's bare tag and
-- only an attach to a slot writes @{"AttachTo": "token"}@.
codec :: Codec.Codec PickedAct.PickedAct
codec =
  Arm.keyed
    tagOf
    ( fmap (\act -> Arm.nullary (CausedAct.tagOf act) (PickedAct.Caused act)) CausedAct.values
        <> [ Arm.payload "AttachTo" SlotName.codec PickedAct.AttachTo (\x -> case x of PickedAct.AttachTo slot -> Just slot; _ -> Nothing),
             Arm.nullary "AttachSource" PickedAct.AttachSource
           ]
    )

tagOf :: PickedAct.PickedAct -> String
tagOf act = case act of
  PickedAct.Caused caused -> CausedAct.tagOf caused
  PickedAct.AttachTo _ -> "AttachTo"
  PickedAct.AttachSource -> "AttachSource"
