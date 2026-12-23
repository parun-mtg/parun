{-# LANGUAGE Safe #-}

module Parun.Codec.CausedAct where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.CausedAct as CausedAct

-- | Each act a bare tag, Arm.enum's form, which Designate's payload keeps it
-- from deriving: giving a designation is tagged as the designation.
codec :: Codec.Codec CausedAct.CausedAct
codec = Arm.enumWith tagOf values

-- | Every act, in declaration order: the list Enum would derive.
values :: [CausedAct.CausedAct]
values = [CausedAct.Discard, CausedAct.Sacrifice, CausedAct.Exile, CausedAct.Destroy] <> fmap CausedAct.Designate [minBound .. maxBound]

tagOf :: CausedAct.CausedAct -> String
tagOf act = case act of
  CausedAct.Discard -> "Discard"
  CausedAct.Sacrifice -> "Sacrifice"
  CausedAct.Exile -> "Exile"
  CausedAct.Destroy -> "Destroy"
  CausedAct.Designate designation -> show designation
