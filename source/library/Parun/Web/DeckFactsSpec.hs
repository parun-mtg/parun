{-# LANGUAGE Safe #-}

module Parun.Web.DeckFactsSpec where

import qualified Data.ByteString as ByteString
import qualified Data.Functor.Identity as Identity
import qualified Data.Map.Lazy as LazyMap
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Text.Encoding as Encoding
import qualified GHC.Stack as Stack
import qualified Parun.Legality as Legality
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Color as Color
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Web.DeckFacts as DeckFacts

spec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> DataRoot.DataRoot -> Registry.Registry Identity.Identity -> [(FilePath, Either Text.Text Card.Card)] -> n ()
spec s dataRoot registry corpus = Spec.describe s "Parun.Web.DeckFacts" $ do
  let pauper = Text.pack "pauper"
      factsOf checks = DeckFacts.factsOf (Registry.rootIn dataRoot) (LazyMap.fromList corpus) registry checks . Text.pack
      checking = do
        check <- Legality.named dataRoot pauper
        either (Spec.assertFailure s . Text.unpack) (\checker -> pure [(pauper, checker)]) check

  Spec.it s "a deck's facts are its colours, main deck, curve and formats" $ do
    checks <- checking
    let facts = factsOf checks "4 Shock\n4 Grizzly Bears\n52 Mountain\nSideboard\n2 Counterspell\n"
    Spec.assertEqWith s "colours" (DeckFacts.colours facts) (Set.fromList [Color.Blue, Color.Red, Color.Green])
    Spec.assertEqWith s "size" (DeckFacts.size facts) 60
    Spec.assertEqWith s "curve" (DeckFacts.curve facts) [0, 4, 4, 0, 0, 0, 0]
    Spec.assertEqWith s "formats" (DeckFacts.legalIn facts) (Set.singleton pauper)

  Spec.it s "a deck breaking a format, or with a bad line, is not legal in it" $ do
    checks <- checking
    let legal = DeckFacts.legalIn . factsOf checks
    Spec.assertEqWith s "CR 100.2a: five Shocks" (legal "5 Shock\n55 Mountain\n") Set.empty
    Spec.assertEqWith s "no such card" (legal "4 Shock\n56 Mountain\n1 Mountian\n") Set.empty

  Spec.it s "packed facts read back, without a deck whose do not decode" $ do
    let facts = Map.fromList [(Text.pack "sets/a/one", DeckFacts.MkDeckFacts (Set.singleton Color.Red) 60 [0, 4, 0, 0, 0, 0, 1] (Set.singleton pauper)), (Text.pack "sets/a/two", DeckFacts.MkDeckFacts Set.empty 40 [0, 0, 0, 0, 0, 0, 0] Set.empty)]
        broken = Encoding.encodeUtf8 (Text.pack "sets/a/three\0{oh no\0")
    Spec.assertEq s (DeckFacts.unpack (ByteString.append broken (Encoding.encodeUtf8 (DeckFacts.pack facts)))) facts
