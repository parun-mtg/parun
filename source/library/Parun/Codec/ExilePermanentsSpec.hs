{-# LANGUAGE Safe #-}

module Parun.Codec.ExilePermanentsSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ExilePermanents as ExilePermanents
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ExilePermanents as ExilePermanents
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Zone as Zone

-- | Instantiated at 'Keyword.Keyword', the only concrete instantiation anywhere
-- in the pool.
codec :: Codec.Codec (ExilePermanents.ExilePermanents Keyword.Keyword)
codec = ExilePermanents.codec Keyword.codec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ExilePermanents" $ do
  -- Food Chain's one creature. The count is HOW MANY, matched
  -- exactly, Parun.Codec.TapPermanents' key names over a different action.
  Spec.it s "MkExilePermanents" $
    CommonSpec.assertCodec
      s
      codec
      ( ExilePermanents.MkExilePermanents
          { ExilePermanents.count = 1,
            ExilePermanents.whichPermanents = Filter.HasCardType CardType.Creature,
            ExilePermanents.zone = Zone.Battlefield
          }
      )
      " {\"count\":1,\"whichPermanents\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- Nivmagus Elemental's spell on the stack.
  Spec.it s "MkExilePermanents on the stack" $
    CommonSpec.assertCodec
      s
      codec
      ( ExilePermanents.MkExilePermanents
          { ExilePermanents.count = 1,
            ExilePermanents.whichPermanents = Filter.HasCardType CardType.Instant,
            ExilePermanents.zone = Zone.Stack
          }
      )
      " {\"count\":1,\"whichPermanents\":{\"type\":\"HasCardType\",\"value\":\"Instant\"},\"zone\":\"Stack\"} "
  Spec.it s "rejects a zone" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"count\":1,\"whichPermanents\":{\"type\":\"IsSource\"},\"zone\":\"Hand\"}")))
      "expected a decode failure"
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s codec
