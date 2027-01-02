{-# LANGUAGE Safe #-}

module Parun.Codec.FromOutsideTheGameSpec where

import qualified Data.Either as Either
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.FromOutsideTheGame as FromOutsideTheGame
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FromOutsideTheGame as FromOutsideTheGame
import qualified Parun.Types.OutsideDestination as OutsideDestination
import qualified Parun.Types.OutsidePick as OutsidePick
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Trait as Trait

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.FromOutsideTheGame" $ do
  -- CR 400.11c / 701.20a. Burning Wish's shape: a quality, and the reveal it
  -- prints.
  Spec.it s "MkFromOutsideTheGame, revealing" $
    CommonSpec.assertCodec
      s
      (FromOutsideTheGame.codec Keyword.codec)
      ( FromOutsideTheGame.MkFromOutsideTheGame
          { FromOutsideTheGame.count = 1,
            FromOutsideTheGame.upTo = False,
            FromOutsideTheGame.destination = OutsideDestination.Hand,
            FromOutsideTheGame.filter = Filter.HasCardType CardType.Sorcery,
            FromOutsideTheGame.reveal = True,
            FromOutsideTheGame.differentIn = Set.empty,
            FromOutsideTheGame.pick = Nothing,
            FromOutsideTheGame.sample = Nothing,
            FromOutsideTheGame.exiledFaceDown = False,
            FromOutsideTheGame.selection = CardSelection.ByChoice,
            FromOutsideTheGame.sharing = Nothing,
            FromOutsideTheGame.intoCommanderGames = False,
            FromOutsideTheGame.slot = Nothing
          }
      )
      " {\"count\":1,\"destination\":\"Hand\",\"filter\":{\"type\":\"HasCardType\",\"value\":\"Sorcery\"},\"reveal\":true,\"upTo\":false} "
  -- Research's shape, and the pair is the point: every field differs from the
  -- case above, so a dropped count, upTo, reveal, filter or destination alike
  -- fails to round-trip. The empty And is CR 400.11c's
  -- "a card you own from outside the game" -- a quality that card does not state
  -- either, which admits everything.
  Spec.it s "MkFromOutsideTheGame, up to four, no reveal, no stated quality, and a shuffled library" $
    CommonSpec.assertCodec
      s
      (FromOutsideTheGame.codec Keyword.codec)
      ( FromOutsideTheGame.MkFromOutsideTheGame
          { FromOutsideTheGame.count = 4,
            FromOutsideTheGame.upTo = True,
            FromOutsideTheGame.destination = OutsideDestination.LibraryShuffled,
            FromOutsideTheGame.filter = Filter.And [],
            FromOutsideTheGame.reveal = False,
            FromOutsideTheGame.differentIn = Set.empty,
            FromOutsideTheGame.pick = Nothing,
            FromOutsideTheGame.sample = Nothing,
            FromOutsideTheGame.exiledFaceDown = False,
            FromOutsideTheGame.selection = CardSelection.ByChoice,
            FromOutsideTheGame.sharing = Nothing,
            FromOutsideTheGame.intoCommanderGames = False,
            FromOutsideTheGame.slot = Nothing
          }
      )
      " {\"count\":4,\"destination\":\"LibraryShuffled\",\"filter\":{\"type\":\"And\",\"value\":[]},\"reveal\":false,\"upTo\":true} "
  -- Extrapolate the Impossible's shape: CR 201.2b's different names and an
  -- opponent's pick, the two defaulted keys written out.
  Spec.it s "MkFromOutsideTheGame, different names and an opponent's pick" $
    CommonSpec.assertCodec
      s
      (FromOutsideTheGame.codec Keyword.codec)
      ( FromOutsideTheGame.MkFromOutsideTheGame
          { FromOutsideTheGame.count = 2,
            FromOutsideTheGame.upTo = False,
            FromOutsideTheGame.destination = OutsideDestination.Hand,
            FromOutsideTheGame.filter = Filter.And [],
            FromOutsideTheGame.reveal = True,
            FromOutsideTheGame.differentIn = Set.singleton DifferentIn.Names,
            FromOutsideTheGame.pick = Just (OutsidePick.MkOutsidePick PlayerRelation.Opponent 1),
            FromOutsideTheGame.sample = Nothing,
            FromOutsideTheGame.exiledFaceDown = False,
            FromOutsideTheGame.selection = CardSelection.ByChoice,
            FromOutsideTheGame.sharing = Nothing,
            FromOutsideTheGame.intoCommanderGames = False,
            FromOutsideTheGame.slot = Nothing
          }
      )
      " {\"count\":2,\"destination\":\"Hand\",\"differentIn\":[\"Names\"],\"filter\":{\"type\":\"And\",\"value\":[]},\"pick\":{\"chooser\":\"Opponent\",\"count\":1},\"reveal\":true,\"upTo\":false} "
  -- Compleated Clone Shell's shape: four random sideboard cards, one exiled
  -- face down.
  Spec.it s "MkFromOutsideTheGame, a random sample, exiled face down" $
    CommonSpec.assertCodec
      s
      (FromOutsideTheGame.codec Keyword.codec)
      ( FromOutsideTheGame.MkFromOutsideTheGame
          { FromOutsideTheGame.count = 1,
            FromOutsideTheGame.upTo = False,
            FromOutsideTheGame.destination = OutsideDestination.Exile,
            FromOutsideTheGame.filter = Filter.And [],
            FromOutsideTheGame.reveal = False,
            FromOutsideTheGame.differentIn = Set.empty,
            FromOutsideTheGame.pick = Nothing,
            FromOutsideTheGame.sample = Just 4,
            FromOutsideTheGame.exiledFaceDown = True,
            FromOutsideTheGame.selection = CardSelection.ByChoice,
            FromOutsideTheGame.sharing = Nothing,
            FromOutsideTheGame.intoCommanderGames = False,
            FromOutsideTheGame.slot = Nothing
          }
      )
      " {\"count\":1,\"destination\":\"Exile\",\"exiledFaceDown\":true,\"filter\":{\"type\":\"And\",\"value\":[]},\"reveal\":false,\"sample\":4,\"upTo\":false} "
  -- Greatest Show in the Multiverse's cost: five cards, one artist, different
  -- names.
  Spec.it s "MkFromOutsideTheGame, sharing an artist" $
    CommonSpec.assertCodec
      s
      (FromOutsideTheGame.codec Keyword.codec)
      ( FromOutsideTheGame.MkFromOutsideTheGame
          { FromOutsideTheGame.count = 5,
            FromOutsideTheGame.upTo = False,
            FromOutsideTheGame.destination = OutsideDestination.Exile,
            FromOutsideTheGame.filter = Filter.And [],
            FromOutsideTheGame.reveal = False,
            FromOutsideTheGame.differentIn = Set.singleton DifferentIn.Names,
            FromOutsideTheGame.pick = Nothing,
            FromOutsideTheGame.sample = Nothing,
            FromOutsideTheGame.exiledFaceDown = False,
            FromOutsideTheGame.selection = CardSelection.ByChoice,
            FromOutsideTheGame.sharing = Just Trait.Artist,
            FromOutsideTheGame.intoCommanderGames = False,
            FromOutsideTheGame.slot = Nothing
          }
      )
      " {\"count\":5,\"destination\":\"Exile\",\"differentIn\":[\"Names\"],\"filter\":{\"type\":\"And\",\"value\":[]},\"reveal\":false,\"sharing\":{\"type\":\"Artist\"},\"upTo\":false} "
  -- The Rebellious Intelligence's "a random card from outside the game".
  Spec.it s "MkFromOutsideTheGame, at random" $
    CommonSpec.assertCodec
      s
      (FromOutsideTheGame.codec Keyword.codec)
      ( FromOutsideTheGame.MkFromOutsideTheGame
          { FromOutsideTheGame.count = 1,
            FromOutsideTheGame.upTo = False,
            FromOutsideTheGame.destination = OutsideDestination.Hand,
            FromOutsideTheGame.filter = Filter.And [],
            FromOutsideTheGame.reveal = False,
            FromOutsideTheGame.differentIn = Set.empty,
            FromOutsideTheGame.pick = Nothing,
            FromOutsideTheGame.sample = Nothing,
            FromOutsideTheGame.exiledFaceDown = False,
            FromOutsideTheGame.selection = CardSelection.AtRandom,
            FromOutsideTheGame.sharing = Nothing,
            FromOutsideTheGame.intoCommanderGames = True,
            FromOutsideTheGame.slot = Nothing
          }
      )
      " {\"count\":1,\"destination\":\"Hand\",\"filter\":{\"type\":\"And\",\"value\":[]},\"intoCommanderGames\":true,\"reveal\":false,\"selection\":\"AtRandom\",\"upTo\":false} "
  Spec.it s "rejects a random selection beside upTo, differentIn, pick, sample or sharing" $
    Spec.assertEqWith
      s
      "each refused, the plain one read"
      (fmap (\extra -> Either.isLeft (Codec.decode (FromOutsideTheGame.codec Keyword.codec) =<< Common.parse (Text.pack ("{\"count\":1,\"destination\":\"Hand\",\"filter\":{\"type\":\"And\",\"value\":[]},\"reveal\":false,\"selection\":\"AtRandom\"," <> extra <> "}")))) ["\"upTo\":true", "\"upTo\":false,\"differentIn\":[\"Names\"]", "\"upTo\":false,\"pick\":{\"chooser\":\"Opponent\",\"count\":1}", "\"upTo\":false,\"sample\":4", "\"upTo\":false,\"sharing\":{\"type\":\"Artist\"}", "\"upTo\":false"])
      [True, True, True, True, True, False]
  Spec.it s "rejects intoCommanderGames beside sample" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode (FromOutsideTheGame.codec Keyword.codec) =<< Common.parse (Text.pack "{\"count\":1,\"destination\":\"Hand\",\"filter\":{\"type\":\"And\",\"value\":[]},\"reveal\":false,\"upTo\":false,\"sample\":4,\"intoCommanderGames\":true}")))
      "refused"
  -- Fear of the Unknown's "Exile it. You may cast that card".
  Spec.it s "a slot round-trips, and a cost or a draw rewrite refuses one" $ do
    let json = "{\"count\":1,\"destination\":\"Exile\",\"filter\":{\"type\":\"And\",\"value\":[]},\"reveal\":false,\"slot\":\"exiled\",\"upTo\":false}"
    CommonSpec.assertCodec
      s
      (FromOutsideTheGame.codec Keyword.codec)
      (FromOutsideTheGame.MkFromOutsideTheGame 1 False OutsideDestination.Exile (Filter.And []) False Set.empty Nothing Nothing False CardSelection.ByChoice Nothing False (Just (SlotName.MkSlotName (Text.pack "exiled"))))
      (" " <> json <> " ")
    Spec.assertBool s (Either.isLeft (Codec.decode (FromOutsideTheGame.slotless Keyword.codec) =<< Common.parse (Text.pack json))) "refused"
