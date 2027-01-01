{-# LANGUAGE Safe #-}

module Parun.Codec.EntryPriceSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.EntryPrice as EntryPrice
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.EntryPrice as EntryPrice
import qualified Parun.Types.ExiledToGraveyard as ExiledToGraveyard
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Subtype as Subtype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EntryPrice" $ do
  Spec.it s "PayLife (Razorgrass Field)" $
    CommonSpec.assertCodec s EntryPrice.codec (EntryPrice.PayLife 3) " {\"type\":\"PayLife\",\"value\":3} "
  Spec.it s "Reveal (Rustic Clachan)" $
    CommonSpec.assertCodec
      s
      EntryPrice.codec
      (EntryPrice.Reveal (Filter.HasSubtype (Subtype.Listed ListedSubtype.Kithkin)))
      " {\"type\":\"Reveal\",\"value\":{\"type\":\"HasSubtype\",\"value\":\"Kithkin\"}} "
  Spec.it s "Behold (Theorist's Sanctum)" $
    CommonSpec.assertCodec
      s
      EntryPrice.codec
      (EntryPrice.Behold (Filter.HasSubtype (Subtype.Listed ListedSubtype.Jace)))
      " {\"type\":\"Behold\",\"value\":{\"type\":\"HasSubtype\",\"value\":\"Jace\"}} "
  Spec.it s "ReturnToHand (Rescuer Sphinx)" $
    CommonSpec.assertCodec
      s
      EntryPrice.codec
      (EntryPrice.ReturnToHand (Filter.Not (Filter.HasCardType CardType.Land)))
      " {\"type\":\"ReturnToHand\",\"value\":{\"type\":\"Not\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}}} "
  Spec.it s "PutExiledIntoGraveyard (Ulamog's Despoiler)" $
    CommonSpec.assertCodec
      s
      EntryPrice.codec
      (EntryPrice.PutExiledIntoGraveyard (ExiledToGraveyard.MkExiledToGraveyard 2 (Filter.HasCardType CardType.Land)))
      " {\"type\":\"PutExiledIntoGraveyard\",\"value\":{\"count\":2,\"filter\":{\"type\":\"HasCardType\",\"value\":\"Land\"}}} "
