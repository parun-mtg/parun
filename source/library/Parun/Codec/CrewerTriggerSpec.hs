{-# LANGUAGE Safe #-}

module Parun.Codec.CrewerTriggerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CrewerTrigger as CrewerTrigger
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.CrewerTrigger as CrewerTrigger
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TapKeyword as TapKeyword

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CrewerTrigger" $ do
  -- Speedway Fanatic's "whenever this creature crews a Vehicle".
  Spec.it s "the bearer writes no key" $
    CommonSpec.assertCodec s CrewerTrigger.codec (CrewerTrigger.self TapKeyword.Crew) " {\"keyword\":\"Crew\"} "
  -- Tiana, Angelic Mechanic's "another legendary creature".
  Spec.it s "round-trips every field" $
    CommonSpec.assertCodec
      s
      CrewerTrigger.codec
      ( CrewerTrigger.MkCrewerTrigger
          { CrewerTrigger.keyword = TapKeyword.Saddle,
            CrewerTrigger.crewer = ActingPermanent.Matching (Filter.HasSupertype (Supertype.Listed ListedSupertype.Legendary)),
            CrewerTrigger.crewed = Filter.IsSource
          }
      )
      " {\"keyword\":\"Saddle\",\"crewer\":{\"type\":\"Matching\",\"value\":{\"type\":\"HasSupertype\",\"value\":\"Legendary\"}},\"crewed\":{\"type\":\"IsSource\"}} "
