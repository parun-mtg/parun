{-# LANGUAGE Safe #-}

module Parun.Codec.ExileMaterialsSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ExileMaterials as ExileMaterials
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ExileMaterials as ExileMaterials
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Trait as Trait

-- | Instantiated at 'Keyword.Keyword', the only concrete instantiation anywhere
-- in the pool.
codec :: Codec.Codec (ExileMaterials.ExileMaterials Keyword.Keyword)
codec = ExileMaterials.codec Keyword.codec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ExileMaterials" $ do
  -- CR 702.167a: Tithing Blade's craft exiles one creature, which CR 702.167b
  -- reads across the battlefield and the graveyard at once.
  Spec.it s "MkExileMaterials" $
    CommonSpec.assertCodec
      s
      codec
      ( ExileMaterials.MkExileMaterials
          { ExileMaterials.count = 1,
            ExileMaterials.orMore = False,
            ExileMaterials.whichObjects = Filter.HasCardType CardType.Creature,
            ExileMaterials.oneEach = [],
            ExileMaterials.sharing = Nothing
          }
      )
      " {\"count\":1,\"whichObjects\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- CR 702.167a: Paleontologist's Pick-Axe's craft exiles one or more creatures,
  -- so the count is a minimum and the key is written.
  Spec.it s "MkExileMaterials with orMore" $
    CommonSpec.assertCodec
      s
      codec
      ( ExileMaterials.MkExileMaterials
          { ExileMaterials.count = 1,
            ExileMaterials.orMore = True,
            ExileMaterials.whichObjects = Filter.HasCardType CardType.Creature,
            ExileMaterials.oneEach = [],
            ExileMaterials.sharing = Nothing
          }
      )
      " {\"count\":1,\"orMore\":true,\"whichObjects\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- CR 702.167a: Throne of the Grim Captain's materials are a list, each met by
  -- a different object, so the key is written.
  Spec.it s "MkExileMaterials with oneEach" $
    CommonSpec.assertCodec
      s
      codec
      ( ExileMaterials.MkExileMaterials
          { ExileMaterials.count = 2,
            ExileMaterials.orMore = False,
            ExileMaterials.whichObjects = Filter.Or [Filter.HasSubtype (Subtype.Listed ListedSubtype.Dinosaur), Filter.HasSubtype (Subtype.Listed ListedSubtype.Pirate)],
            ExileMaterials.oneEach = [Filter.HasSubtype (Subtype.Listed ListedSubtype.Dinosaur), Filter.HasSubtype (Subtype.Listed ListedSubtype.Pirate)],
            ExileMaterials.sharing = Nothing
          }
      )
      " {\"count\":2,\"oneEach\":[{\"type\":\"HasSubtype\",\"value\":\"Dinosaur\"},{\"type\":\"HasSubtype\",\"value\":\"Pirate\"}],\"whichObjects\":{\"type\":\"Or\",\"value\":[{\"type\":\"HasSubtype\",\"value\":\"Dinosaur\"},{\"type\":\"HasSubtype\",\"value\":\"Pirate\"}]}} "
  -- CR 205.2a: Eye of Ojer Taq's two materials share a card type.
  Spec.it s "MkExileMaterials with sharing" $
    CommonSpec.assertCodec
      s
      codec
      ( ExileMaterials.MkExileMaterials
          { ExileMaterials.count = 2,
            ExileMaterials.orMore = False,
            ExileMaterials.whichObjects = Filter.And [],
            ExileMaterials.oneEach = [],
            ExileMaterials.sharing = Just (Trait.CardType Nothing)
          }
      )
      " {\"count\":2,\"sharing\":{\"type\":\"CardType\"},\"whichObjects\":{\"type\":\"And\",\"value\":[]}} "
  -- Unprinted: a shared trait beside a one-to-one list, so refused.
  Spec.it s "rejects sharing beside oneEach" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"count\":2,\"oneEach\":[{\"type\":\"And\",\"value\":[]}],\"sharing\":{\"type\":\"CardType\"},\"whichObjects\":{\"type\":\"And\",\"value\":[]}}")))
      "sharing beside oneEach decodes"
