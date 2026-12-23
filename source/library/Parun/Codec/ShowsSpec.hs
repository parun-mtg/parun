{-# LANGUAGE Safe #-}

module Parun.Codec.ShowsSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Shows as Shows
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Audience as Audience
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ShownCards as ShownCards
import qualified Parun.Types.Shows as Shows
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Shows" $ do
  -- Fblthp, Lost on the Range's look: the top card, to its owner alone.
  Spec.it s "MkShows" $
    CommonSpec.assertCodec
      s
      Shows.codec
      (Shows.MkShows ShownCards.TopOfLibrary Audience.ThatPlayer Nothing)
      " {\"cards\":\"TopOfLibrary\",\"to\":\"ThatPlayer\"} "
  -- Firestorm Phoenix's reveal: one card in the hand, to every player.
  Spec.it s "MkShows with matching" $
    CommonSpec.assertCodec
      s
      Shows.codec
      (Shows.MkShows ShownCards.Hand Audience.Everyone (Just (Filter.IsBound (SlotName.MkSlotName (Text.pack "handArrival")))))
      " {\"cards\":\"Hand\",\"to\":\"Everyone\",\"matching\":{\"type\":\"IsBound\",\"value\":\"handArrival\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Shows.codec
