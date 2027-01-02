{-# LANGUAGE Safe #-}

module Parun.Codec.ManaSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Mana as Mana
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.Supertype as Supertype

-- | The unit almost every source makes, spelled once so the cases below differ
-- only in what this spec is about.
plain :: ManaType.ManaType -> ManaUnit.ManaUnit
plain = ManaUnit.plain

plainJson :: String -> String
plainJson manaType =
  "{\"manaType\":" <> manaType <> ",\"tags\":[],\"retention\":\"Ordinary\",\"restriction\":null,\"rider\":null,\"sourceChoices\":null}"

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Mana" $ do
  -- CR 106.4: an empty pool, which is what every player has at the end of every
  -- step and phase -- that rule's own "each player's mana pool empties".
  Spec.it s "an empty pool" $
    CommonSpec.assertCodec s Mana.codec (Mana.MkMana []) " [] "
  -- CR 106.4's unspent mana, spelled as a list because the units are not fungible:
  -- the two red units here are equal and BOTH must survive, which a set would
  -- collapse and a count-per-type could not tell from one red plus one snow red.
  Spec.it s "two indistinguishable red units beside a snow one" $
    CommonSpec.assertCodec
      s
      Mana.codec
      ( Mana.MkMana
          [ plain (ManaType.Colored Color.Red),
            plain (ManaType.Colored Color.Red),
            ManaUnit.MkManaUnit
              { ManaUnit.manaType = ManaType.Colored Color.Red,
                ManaUnit.tags = Set.singleton (ProductionTag.Supertype (Supertype.Listed ListedSupertype.Snow)),
                ManaUnit.retention = ManaRetention.Ordinary,
                ManaUnit.restrictions = Set.empty,
                ManaUnit.rider = Nothing,
                ManaUnit.spendTrigger = Nothing,
                ManaUnit.sourceChoices = Nothing,
                ManaUnit.sourceLastExiled = Nothing,
                ManaUnit.sourceWatermarks = Set.empty,
                ManaUnit.producer = Nothing,
                ManaUnit.undecided = False
              }
          ]
      )
      ( " ["
          <> plainJson "{\"type\":\"Colored\",\"value\":\"Red\"}"
          <> ","
          <> plainJson "{\"type\":\"Colored\",\"value\":\"Red\"}"
          <> ",{\"manaType\":{\"type\":\"Colored\",\"value\":\"Red\"},\"tags\":[{\"Supertype\":\"Snow\"}],\"retention\":\"Ordinary\",\"restriction\":null,\"rider\":null,\"sourceChoices\":null}] "
      )
