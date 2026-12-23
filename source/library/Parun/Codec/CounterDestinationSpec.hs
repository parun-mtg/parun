{-# LANGUAGE Safe #-}

module Parun.Codec.CounterDestinationSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CounterDestination as CounterDestination
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CounterDestination as CounterDestination
import qualified Parun.Types.CounteredEnd as CounteredEnd
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CounterDestination" $ do
  -- Remand's "put it into its owner's hand instead": every default elided.
  Spec.it s "MkCounterDestination, a bare zone" $
    CommonSpec.assertCodec
      s
      CounterDestination.codec
      (CounterDestination.MkCounterDestination Zone.Hand (CounteredEnd.Stated LibraryPosition.Bottom) Nothing Nothing)
      " {\"zone\":\"Hand\"} "
  -- Memory Lapse's "put it on top of its owner's library instead".
  Spec.it s "MkCounterDestination, the top of a library" $
    CommonSpec.assertCodec
      s
      CounterDestination.codec
      (CounterDestination.MkCounterDestination Zone.Library (CounteredEnd.Stated LibraryPosition.Top) Nothing Nothing)
      " {\"zone\":\"Library\",\"position\":{\"type\":\"Stated\",\"value\":\"Top\"}} "
  -- Desertion's "if an artifact or creature spell is countered this way".
  Spec.it s "MkCounterDestination, narrowed to some spells" $
    CommonSpec.assertCodec
      s
      CounterDestination.codec
      (CounterDestination.MkCounterDestination Zone.Battlefield (CounteredEnd.Stated LibraryPosition.Bottom) (Just (Filter.Or [Filter.HasCardType CardType.Artifact, Filter.HasCardType CardType.Creature])) Nothing)
      " {\"zone\":\"Battlefield\",\"only\":{\"type\":\"Or\",\"value\":[{\"type\":\"HasCardType\",\"value\":\"Artifact\"},{\"type\":\"HasCardType\",\"value\":\"Creature\"}]}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CounterDestination.codec
