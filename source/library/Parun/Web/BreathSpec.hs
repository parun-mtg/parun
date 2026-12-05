{-# LANGUAGE Safe #-}

module Parun.Web.BreathSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Web.Breath as Breath

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s =
  let one = PlayerId.MkPlayerId 0
   in Spec.describe s "Parun.Web.Breath" $ do
        Spec.describe s "due" $ do
          Spec.it s "gives the page a turn once breath has passed since its last, whoever is asked, a person's seat answered automatically included" $ do
            let person = Breath.ask one False 10.05 (Breath.new 10)
                searching = Breath.ask one True 10.05 (Breath.new 10)
            Spec.assertBool s (Breath.due 10.2 person) "a person's seat, past breath"
            Spec.assertBool s (Breath.due 10.2 searching) "a bot's seat, past breath"
            Spec.assertBool s (Breath.due 10.2 (Breath.new 10)) "no seat asked yet, past breath"
          Spec.it s "gives it none before breath has passed, whoever is asked" $ do
            Spec.assertBool s (not (Breath.due 10.05 (Breath.ask one False 10.01 (Breath.new 10)))) "a person's seat"
            Spec.assertBool s (not (Breath.due 10.05 (Breath.ask one True 10.01 (Breath.new 10)))) "a bot's seat"
          Spec.it s "counts from the page's last turn, not from the prompt asked since" $ do
            Spec.assertBool s (Breath.due 10.2 (Breath.ask one False 10.19 (Breath.new 10))) "asked just now"
            Spec.assertBool s (not (Breath.due 10.25 (Breath.taken 10.2 (Breath.new 10)))) "turn just taken"

        Spec.describe s "waiting" $ do
          Spec.it s "draws the board waiting on a search bot asked breath ago, once" $ do
            let searching = Breath.ask one True 10 (Breath.new 10)
            Spec.assertBool s (not (Breath.waiting 10.05 searching)) "too soon"
            Spec.assertBool s (Breath.waiting 10.2 searching) "past breath"
            Spec.assertBool s (not (Breath.waiting 10.4 (Breath.taken 10.2 searching))) "drawn already"
            Spec.assertBool s (Breath.waiting 10.6 (Breath.ask one True 10.4 (Breath.taken 10.2 searching))) "asked again"
          Spec.it s "never draws it for a person's seat" $
            Spec.assertBool s (not (Breath.waiting 10.2 (Breath.ask one False 10 (Breath.new 10)))) "person"
