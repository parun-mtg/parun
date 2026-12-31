{-# LANGUAGE Safe #-}

module Parun.Web.LoadingSpec where

import qualified Data.ByteString as ByteString
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Extra.Int as Int
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Scenario.Load as Load
import qualified Parun.Spec as Spec
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Loading as Loading

-- | script/scenario-shards.json: how many shards, and some names' own.
packing :: Codec.Codec (Natural.Natural, Map.Map Text.Text Natural.Natural)
packing = Fields.object ((,) <$> Fields.required "count" Common.natural fst <*> Fields.required "examples" (Common.textMap id Right Common.natural) snd)

spec :: (Stack.HasCallStack, Monad n) => DataRoot.DataRoot -> Spec.Spec IO n -> n ()
spec dataRoot s = Spec.describe s "Parun.Web.Loading" $ do
  let arrived names loading = Foldable.foldl' (flip (Loading.arrive . Right . Text.pack)) loading names
  Spec.describe s "ready" $ do
    Spec.it s "waits for every slice of the cards" $ do
      Spec.assertEqWith s "three of four" (Loading.ready Loading.MkCards (arrived ["cards-0", "cards-1", "cards-2"] Loading.new)) False
      Spec.assertEqWith s "all four" (Loading.ready Loading.MkCards (arrived ["cards-0", "cards-1", "cards-2", "cards-3"] Loading.new)) True

  Spec.describe s "demand" $ do
    Spec.it s "asks for the chunks not yet arrived" $ do
      Spec.assertEqWith s "scenarios" (snd (Loading.demand Loading.MkScenarios Loading.new)) [Text.pack "scenarios"]
      Spec.assertEqWith s "boosters" (snd (Loading.demand Loading.MkBoosters Loading.new)) [Text.pack "boosters"]
      Spec.assertEqWith s "decks, arrived" (snd (Loading.demand Loading.MkDecks (arrived ["decks"] Loading.new))) []

    Spec.it s "asks for a scenario's own shard, and no other" $ do
      let arni = Text.pack "activate/arni-brokenbrow-boasts-alone-to-base-power-one"
      Spec.assertEqWith s "its shard" (snd (Loading.demand (Loading.MkScenario arni) (arrived ["scenarios"] Loading.new))) [Text.pack "scenarios-40"]
      Spec.assertEqWith s "unready on a neighbour" (Loading.ready (Loading.MkScenario arni) (arrived ["scenarios", "scenarios-39", "scenarios-41"] Loading.new)) False
      Spec.assertEqWith s "the list, no shard" (snd (Loading.demand Loading.MkScenarios (arrived ["scenarios-40"] Loading.new))) [Text.pack "scenarios"]

    Spec.it s "records the need as wanted" $ do
      Spec.assertEq s (Loading.wanted (fst (Loading.demand Loading.MkRules Loading.new))) [Loading.MkRules]

  Spec.describe s "release" $ do
    Spec.it s "lets go of every shard but the one a scenario is read from" $ do
      let held = arrived ["decks", "scenarios", "scenarios-39", "scenarios-40"] Loading.new
          arni = Loading.MkScenario (Text.pack "activate/arni-brokenbrow-boasts-alone-to-base-power-one")
          (kept, spare) = Loading.release arni held
      Spec.assertEqWith s "the other" spare [Text.pack "scenarios-39"]
      Spec.assertEqWith s "the rest kept" kept (arrived ["decks", "scenarios", "scenarios-40"] Loading.new)
      Spec.assertEqWith s "nothing for the list" (Loading.release Loading.MkScenarios held) (held, [])

  -- script/build-web.sh packs the shards by this file's number, and checks its
  -- names against the script that packs them (script/scenario-shards.js).
  Spec.describe s "shardOf" $ do
    Spec.it s "agrees with the build, and sends every scenario listed to a shard it makes" $ do
      contents <- ByteString.readFile "script/scenario-shards.json"
      (count, examples) <- either (Spec.assertFailure s . Text.unpack) pure (Load.decodeWith packing contents)
      Spec.assertEqWith s "the examples" (Map.mapWithKey (const . Int.toNaturalSaturating . Loading.shardOf) examples) examples
      Spec.assertEqWith s "how many" (Int.toNaturalSaturating Loading.shards) count
      manifest <- ByteString.readFile (Load.manifestPath dataRoot)
      themes <- either (Spec.assertFailure s . Text.unpack) pure (Load.parseManifest manifest)
      Spec.assertEqWith s "past the last" (filter ((>= count) . Int.toNaturalSaturating . Loading.shardOf) (Foldable.concat themes)) []

  Spec.describe s "blocked" $ do
    Spec.it s "names a failed chunk the need has, which keeps it unready" $ do
      let failed = Loading.arrive (Left (Text.pack "cards-2")) (arrived ["cards-0", "cards-1", "cards-3"] Loading.new)
      Spec.assertEqWith s "blocked" (Loading.blocked Loading.MkCards failed) (Just (Text.pack "cards-2"))
      Spec.assertEqWith s "unready" (Loading.ready Loading.MkCards failed) False
      Spec.assertEqWith s "another need" (Loading.blocked Loading.MkDecks failed) Nothing

  Spec.describe s "problem" $ do
    Spec.it s "says which need did not load" $ do
      Spec.assertEqWith s "none" (Loading.problem Loading.new) Nothing
      Spec.assertEqWith s "cards" (Loading.problem (Loading.arrive (Left (Text.pack "cards-1")) Loading.new)) (Just (Text.pack "Couldn't load the cards. Reload to try again."))

    Spec.it s "says why one need did not load, not another" $ do
      let both = Loading.arrive (Left (Text.pack "decks")) (Loading.arrive (Left (Text.pack "scenarios")) Loading.new)
      Spec.assertEqWith s "scenarios" (Loading.problemFor Loading.MkScenarios both) (Just (Text.pack "Couldn't load the scenarios. Reload to try again."))
      Spec.assertEqWith s "cards" (Loading.problemFor Loading.MkCards both) Nothing

    Spec.it s "leaves a scenario's to its replay" $ do
      let failed = Loading.arrive (Left (Text.pack "scenarios-0")) Loading.new
      Spec.assertEqWith s "its own" (Loading.problemFor (Loading.MkScenario Text.empty) failed) (Just (Text.pack "Couldn't load the scenario. Reload to try again."))
      Spec.assertEqWith s "the page's" (Loading.problem failed) Nothing

  Spec.describe s "progress" $ do
    Spec.it s "says how far the cards have come, then sets the table" $ do
      let at ns = Loading.progress (arrived ns Loading.new)
      Spec.assertEqWith s "none" (at []) ("Loading the cards\x2026", 0)
      Spec.assertEqWith s "half" (at ["cards-0", "cards-2"]) ("Loading the cards\x2026", 50)
      Spec.assertEqWith s "all" (at ["cards-0", "cards-1", "cards-2", "cards-3"]) ("Setting the table\x2026", 100)

  Spec.describe s "view" $ do
    Spec.it s "draws how far it has come as a bar" $ do
      Spec.assertEq s (Text.isInfixOf (Text.pack "max=\"100\" value=\"75\"") (Html.toText (Loading.view (arrived ["cards-0", "cards-1", "cards-2"] Loading.new)))) True
