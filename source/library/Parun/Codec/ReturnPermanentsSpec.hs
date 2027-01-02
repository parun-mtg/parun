{-# LANGUAGE Safe #-}

module Parun.Codec.ReturnPermanentsSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ReturnPermanents as ReturnPermanents
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ReturnPermanents as ReturnPermanents
import qualified Parun.Types.Zone as Zone

-- | Instantiated at 'Keyword.Keyword', the only concrete instantiation anywhere
-- in the pool.
codec :: Codec.Codec (ReturnPermanents.ReturnPermanents Keyword.Keyword)
codec = ReturnPermanents.codec Keyword.codec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ReturnPermanents" $ do
  -- Meloku the Clouded Mirror's one land. The count is HOW MANY, matched
  -- exactly, Parun.Codec.TapPermanents' key names over a different action.
  Spec.it s "MkReturnPermanents" $
    CommonSpec.assertCodec
      s
      codec
      ( ReturnPermanents.MkReturnPermanents
          { ReturnPermanents.count = CostAmount.Fixed 1,
            ReturnPermanents.whichPermanents = Filter.HasCardType CardType.Land,
            ReturnPermanents.into = Zone.Hand
          }
      )
      " {\"count\":{\"type\":\"Fixed\",\"value\":1},\"whichPermanents\":{\"type\":\"HasCardType\",\"value\":\"Land\"}} "
  -- Library ninjutsu's attacker.
  Spec.it s "MkReturnPermanents into a library" $
    CommonSpec.assertCodec
      s
      codec
      ( ReturnPermanents.MkReturnPermanents
          { ReturnPermanents.count = CostAmount.Fixed 1,
            ReturnPermanents.whichPermanents = Filter.HasCardType CardType.Creature,
            ReturnPermanents.into = Zone.Library
          }
      )
      " {\"count\":{\"type\":\"Fixed\",\"value\":1},\"into\":\"Library\",\"whichPermanents\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "rejects a zone" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"count\":{\"type\":\"Fixed\",\"value\":1},\"into\":\"Exile\",\"whichPermanents\":{\"type\":\"IsSource\"}}")))
      "expected a decode failure"
