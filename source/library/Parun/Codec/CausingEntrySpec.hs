{-# LANGUAGE Safe #-}

module Parun.Codec.CausingEntrySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CausingEntry as CausingEntry
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CausingEntry as CausingEntry
import qualified Parun.Types.EntryBearer as EntryBearer
import qualified Parun.Types.Filter as Filter

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CausingEntry" $ do
  -- Strict Proctor's payload.
  Spec.it s "MkCausingEntry, every default" $
    Common.assertCodec
      s
      CausingEntry.codec
      (CausingEntry.MkCausingEntry (Filter.And []) EntryBearer.AnyObject)
      " {} "
  -- Aboleth Spawn's payload.
  Spec.it s "MkCausingEntry, both keys" $
    Common.assertCodec
      s
      CausingEntry.codec
      (CausingEntry.MkCausingEntry (Filter.HasCardType CardType.Creature) EntryBearer.TheEntrant)
      " {\"entrant\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"bearer\":\"TheEntrant\"} "
  Spec.it s "has a schema" $ Common.assertHasSchema s CausingEntry.codec
