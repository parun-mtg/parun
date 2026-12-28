{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}

module Parun.Web.SideboardingSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Play.Sideboarding as Sideboarding
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Sideboarding as Web.Sideboarding

spec :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Web.Sideboarding" $ do
  let listed = Text.unlines . fmap Text.pack
      deck = listed ["Format: constructed", "4 Shock", "56 Mountain", "", "Sideboard", "1 Duress"]
      opened list =
        Web.Sideboarding.MkScreen
          { Web.Sideboarding.deck = Sideboarding.open (Set.fromList Sideboarding.offered) list list,
            Web.Sideboarding.game = 2,
            Web.Sideboarding.whose = Nothing,
            Web.Sideboarding.entries = Map.empty,
            Web.Sideboarding.limits = Just (60, False, Just 15),
            Web.Sideboarding.problems = [],
            Web.Sideboarding.reading = Nothing,
            Web.Sideboarding.leaving = False
          }
      pressing label page = Html.labelled (Text.pack "button") (Text.pack label) page >>= \path -> Html.handler (Text.pack "click") path page
      press :: (Stack.HasCallStack) => String -> Web.Sideboarding.Screen -> m Web.Sideboarding.Screen
      press label screen = case pressing label (Web.Sideboarding.view screen) of
        Just event -> pure (Web.Sideboarding.update event screen)
        Nothing -> Spec.assertBool s False ("no button " <> label) >> pure screen
      holds :: (Stack.HasCallStack) => String -> Web.Sideboarding.Screen -> m ()
      holds piece screen =
        let page = Html.toText (Web.Sideboarding.view screen)
         in Spec.assertBool s (Text.isInfixOf (Text.pack piece) page) (Text.unpack page)

  Spec.it s "moves a copy with one press each way, both sizes and their limits shown" $ do
    holds "Deck: 60 cards, at least 60" (opened deck)
    holds "Sideboard: 1 card, at most 15" (opened deck)
    out <- press "Move Shock out of the deck" (opened deck)
    holds "Deck: 59 cards, at least 60" out
    holds "Sideboard: 2 cards, at most 15" out
    swapped <- press "Move Duress into the deck" out
    holds "Deck: 60 cards, at least 60" swapped
    holds "Sideboard: 1 card, at most 15" swapped

  Spec.it s "resets to the match's starting deck, once there is something to reset" $ do
    holds "disabled=\"\">Reset</button>" (opened deck)
    out <- press "Move Shock out of the deck" (opened deck)
    back <- press "Reset" out
    Spec.assertEqWith s "the deck" (Sideboarding.listText (Web.Sideboarding.deck back)) deck

  Spec.it s "goes on to the next game, but not while the deck has a problem, which it says" $ do
    let label = "Play game 2"
        blocked = (opened deck) {Web.Sideboarding.problems = [Text.pack "Too few cards."]}
    Spec.assertEqWith s "ready" (pressing label (Web.Sideboarding.view (opened deck))) (Just Web.Sideboarding.MkPlay)
    holds "disabled=\"\">Play game 2</button>" blocked
    holds "<li>Too few cards.</li>" blocked

  Spec.it s "CR 100.2b offers the basic lands beside a Limited deck, and not a constructed one" $ do
    let offers screen = filter (\land -> Foldable.elem land (Web.Sideboarding.lands screen)) (fmap CardName.unwrap Sideboarding.offered)
    Spec.assertEqWith s "Limited" (Foldable.length (offers (opened (listed ["Format: limited", "40 Forest (M10) 246"])))) 4
    Spec.assertEqWith s "constructed" (offers (opened deck)) []
    added <- press "Move Island into the deck" (opened (listed ["Format: limited", "40 Forest"]))
    holds "Deck: 41 cards" added

  Spec.it s "waits for the other player once done, and asks before leaving gives the match up" $ do
    let page = Html.toText . Web.Sideboarding.waiting 2
    Spec.assertBool s (Text.isInfixOf (Text.pack "Waiting for the other player\x2026") (page False)) (Text.unpack (page False))
    Spec.assertEqWith s "waiting" (pressing "Give up the match" (Web.Sideboarding.waiting 2 False)) Nothing
    Spec.assertEqWith s "asked" (fmap (\label -> pressing label (Web.Sideboarding.waiting 2 True)) ["Stay", "Give up the match"]) [Just Web.Sideboarding.MkStay, Just Web.Sideboarding.MkGiveUp]
