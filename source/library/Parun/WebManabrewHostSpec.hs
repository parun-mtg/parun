{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Web.Manabrew.Host: the calls a Manabrew client makes, over a config as
-- it builds one.
module Parun.WebManabrewHostSpec where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Types.Format as Format
import qualified Parun.Types.RuleFamily as RuleFamily
import qualified Parun.Web.Manabrew.Host as Host

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "WebManabrewHost" $ do
  let fresh = Host.MkHost {Host.registry = registry, Host.formats = Map.singleton (Text.pack "commander") commander, Host.match = Nothing, Host.unread = []}
      calls host name = Host.call host (Text.pack name)
      ran host name args = fst <$> calls host name args
      failure = either Text.unpack (const "nothing thrown")
      started config = snd <$> calls fresh "start" [config]
  Spec.it s "a match starts from a config, and each seat's view and prompt follow its responses" $ do
    (begun, host) <- calls fresh "start" [match []]
    Spec.assertEqWith s "started" (Monad.void begun) (Right ())
    Spec.assertEqWith s "names" (begun >>= maybe (Left Text.empty) (fmap (fmap (at ["name"])) . Common.asArray) . at ["state", "gameView", "players"]) (Right [Just (Value.string "Ann"), Just (Value.string "Ben")])
    views <- traverse (\n -> ran host "view" [Value.integer n]) [0, 1]
    let asked = filter (\(_, view) -> Foldable.any (Foldable.any (/= Value.null) . at ["prompt"]) view) (zip [0 :: Integer ..] views)
    case asked of
      [(chooser, Right view)] -> do
        Spec.assertEqWith s "one seat is asked who starts" (at ["prompt", "input", "type"] view) (Just (Value.string "chooseStartingPlayer"))
        let open = Maybe.fromMaybe Value.null (at ["prompt", "promptId"] view)
        (refused, same) <- calls host "respond" [Value.integer (1 - chooser), open, choose]
        Spec.assertEqWith s "the other seat's answer" (fmap (at ["error", "code"]) refused) (Right (Just (Value.string "wrongPlayer")))
        (answered, after) <- calls same "respond" [Value.integer chooser, open, choose]
        Spec.assertEqWith s "the asked seat's" (fmap (at ["error"]) answered) (Right Nothing)
        next <- ran after "view" [Value.integer 1]
        Spec.assertEqWith s "the first player is asked to mulligan" (fmap (at ["prompt", "input", "type"]) next) (Right (Just (Value.string "mulligan")))
        (left, _) <- calls after "direct" [Value.integer 1, Value.object [Value.pair "type" (Value.string "concede")]]
        Spec.assertEqWith s "a concession ends it" (fmap (at ["state", "gameView", "winnerId"]) left) (Right (Just (Value.string "player-0")))
      _ -> Spec.assertFailure s "one seat should be asked"
  Spec.it s "a seed plays the same game wherever it is started" $ do
    let views n = started (match [("seed", Value.integer n)]) >>= \host -> traverse (\seat -> ran host "view" [Value.integer seat]) [0, 1]
    first <- views 7
    second <- views 7
    third <- views 8
    Spec.assertEqWith s "the same" first second
    Spec.assertBool s (first /= third) "another seed's differs"
  Spec.it s "a card Parun doesn't have is an issue, once, and the match won't start" $ do
    let config = match [("decks", Value.array [deck [("sideboard", [("Nonesuch", "", ""), ("Nonesuch", "", "")])], deck []])]
    checked <- ran fresh "validate" [config]
    Spec.assertEqWith s "valid" (fmap (at ["valid"]) checked) (Right (Just (Value.boolean False)))
    Spec.assertEqWith
      s
      "issues"
      (fmap (at ["issues"]) checked)
      (Right (Just (Value.array [Value.object [Value.pair "playerIndex" (Value.integer 0), Value.pair "playerName" (Value.string "Ann"), Value.pair "section" (Value.string "sideboard"), Value.pair "cardName" (Value.string "Nonesuch"), Value.pair "error" (Value.string "no card is named Nonesuch")]])))
    refused <- ran fresh "start" [config]
    Spec.assertEqWith s "start" (failure refused) "Nonesuch: no card is named Nonesuch"
    fine <- ran fresh "validate" [match []]
    Spec.assertEqWith s "a playable match" (fmap (at ["valid"]) fine) (Right (Just (Value.boolean True)))
  Spec.it s "the card pool is read ahead a slice at a time, until none is left" $ do
    let slices host = do
          (answer, next) <- calls host "ahead" []
          fmap ((answer, Foldable.length (Host.unread next)) :) (if answer == Right (Value.boolean True) then slices next else pure [])
    read' <- slices fresh {Host.unread = replicate 250 (Left Text.empty)}
    Spec.assertEqWith s "more to read, and how much" read' [(Right (Value.boolean True), 150), (Right (Value.boolean True), 50), (Right (Value.boolean False), 0)]
  Spec.it s "what Parun can't play as asked is refused, not played otherwise" $ do
    let thrown changes = failure <$> ran fresh "start" [match changes]
    reasons <-
      traverse
        thrown
        [ [("startingLife", Value.integer 30)],
          [("openingHandSize", Value.integer 5)],
          [("format", Value.string "Oathbreaker")],
          [("protocolVersion", Value.integer 6)],
          [("playerNames", Value.array (fmap Value.string ["Ann", "Ben", "Cat"])), ("decks", Value.array [deck [], deck [], deck []])]
        ]
    Spec.assertEqWith
      s
      "reasons"
      reasons
      [ "this game starts at 20 life, not 30",
        "Parun deals opening hands of seven cards only",
        "Parun has no format Oathbreaker",
        "Parun speaks Manabrew protocol 7",
        "Parun plays Manabrew matches of two players only"
      ]
    early <- ran fresh "view" [Value.integer 0]
    Spec.assertEqWith s "before a match" (failure early) "no match has started"
    texts <- traverse (\args -> fst <$> Host.exchange fresh (Text.pack "register") (Text.pack args)) ["[[]]", "[]", "?"]
    Spec.assertEqWith s "as text" (fmap Text.unpack (take 2 texts)) ["{\"value\":{\"failed\":[]}}", "{\"throws\":\"no such call: register\"}"]
    Spec.assertBool s (Foldable.all (Text.isPrefixOf (Text.pack "{\"throws\":")) (drop 2 texts)) "arguments that aren't JSON"
  Spec.it s "CR 903.6 a commander named apart from its deck, or listed in it, starts in the command zone, at 40 life" $ do
    let named = deck [("cards", ("Isamaru, Hound of Konda", "CHK", "19") : replicate 20 ("Plains", "", ""))]
        listed = deck [("cards", replicate 20 ("Plains", "", "")), ("commanders", [("Isamaru, Hound of Konda", "CHK", "19")])]
    host <- started (match [("format", Value.string "Commander"), ("startingLife", Value.integer 40), ("commanderNames", Value.array [Value.string "Isamaru, Hound of Konda", Value.null]), ("decks", Value.array [named, listed])])
    -- Whoever is asked who starts: the other's answer changes nothing.
    dealt <- Foldable.foldlM (\h seat -> snd <$> calls h "respond" [Value.integer seat, Value.integer 1, choose]) host [0, 1]
    view <- ran dealt "view" [Value.null]
    let zones = either (const []) (Foldable.concat . (at ["state", "gameView", "zones"] Monad.>=> either (const Nothing) Just . Common.asArray)) view
        count kind owner = fmap (at ["count"]) (filter (\z -> at ["zone"] z == Just (Value.string kind) && at ["ownerId"] z == Just (Value.string owner)) zones)
    Spec.assertEqWith s "command zones" (fmap (count "command") ["player-0", "player-1"]) [[Just (Value.integer 1)], [Just (Value.integer 1)]]
    Spec.assertEqWith s "libraries, seven of twenty cards drawn" (fmap (count "library") ["player-0", "player-1"]) [[Just (Value.integer 13)], [Just (Value.integer 13)]]
    Spec.assertBool s (Foldable.any (Text.isInfixOf (Text.pack "\"setCode\":\"CHK\"") . Common.render) view) "drawn at its deck's printing"

-- | A response naming player 1 to start.
choose :: Value.Value
choose = Value.object [Value.pair "type" (Value.string "chooseStartingPlayer"), Value.pair "output" (Value.object [Value.pair "type" (Value.string "chooseStartingPlayerDecision"), Value.pair "playerId" (Value.string "player-1")])]

commander :: Format.Format
commander = Format.MkFormat {Format.rules = RuleFamily.Commander, Format.pool = Nothing, Format.boosters = mempty}

-- | A match config, these fields in place of its own.
match :: [(String, Value.Value)] -> Value.Value
match changes =
  Value.object . fmap (uncurry Value.pair) . Map.toList $
    Map.union
      (Map.fromList changes)
      ( Map.fromList
          [ ("playerNames", Value.array [Value.string "Ann", Value.string "Ben"]),
            ("startingLife", Value.integer 20),
            ("seed", Value.integer 1),
            ("format", Value.null),
            ("decks", Value.array [deck [], deck []]),
            ("commanderNames", Value.array [Value.null, Value.null]),
            ("openingHandSize", Value.integer 7),
            ("botPlayers", Value.array []),
            ("humanPlayers", Value.array [Value.boolean True, Value.boolean True])
          ]
      )

-- | A deck of Mountains and Raging Goblins, these sections in place of its
-- own: each card's name, set code and collector number.
deck :: [(String, [(String, String, String)])] -> Value.Value
deck changes =
  let card (name, set, number) = Value.object [Value.pair "identity" (Value.object [Value.pair "id" (Value.string name), Value.pair "name" (Value.string name), Value.pair "setCode" (Value.string set), Value.pair "cardNumber" (Value.string number)])]
      sections = Map.union (Map.fromList changes) (Map.fromList [("cards", replicate 24 ("Mountain", "LEA", "291") <> replicate 16 ("Raging Goblin", "", "")), ("sideboard", [])])
   in Value.object (Value.pair "name" (Value.string "Deck") : fmap (\(key, cards) -> Value.pair key (Value.array (fmap card cards))) (Map.toList sections))

at :: [String] -> Value.Value -> Maybe Value.Value
at path value = Foldable.foldlM (\v key -> either (const Nothing) Just (Common.asObject v) >>= Common.optionalField key) value path
