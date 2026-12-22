{-# LANGUAGE Safe #-}

module Parun.Codec.EntryAct where

import qualified Parun.Codec.SacrificeCause as SacrificeCause
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.EntryAct as EntryAct

codec :: Codec.Codec EntryAct.EntryAct
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Sacrifice" SacrificeCause.codec EntryAct.Sacrifice (\x -> case x of EntryAct.Sacrifice y -> Just y; _ -> Nothing),
      Arm.nullary "RemoveCounters" EntryAct.RemoveCounters
    ]

tagOf :: EntryAct.EntryAct -> String
tagOf x = case x of
  EntryAct.Sacrifice {} -> "Sacrifice"
  EntryAct.RemoveCounters {} -> "RemoveCounters"
