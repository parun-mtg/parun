{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}

-- | What the search bot would do at a prompt a person is asked: the bot
-- (Parun.Play.Search) put the same prompt over a world its seat cannot tell
-- from the game (Sample.sample), never the game itself.
module Parun.Play.Advice where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Engine.AskedOf as AskedOf
import qualified Parun.Engine.Game as Engine.Game
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Offer as Offer
import qualified Parun.Play.Protocol as Protocol
import qualified Parun.Play.Search as Search
import qualified Parun.Play.Search.Aim as Aim
import qualified Parun.Play.Search.Contest as Contest
import qualified Parun.Play.Search.Payment as Payment
import qualified Parun.Play.Search.Sample as Sample
import qualified Parun.Registry as Registry
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Generator as Generator
import qualified Parun.Types.Object as Object
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Question as Question
import qualified Parun.Types.SearchBudget as SearchBudget
import qualified Parun.Types.Weights as Weights

-- | The answer the search bot, at this budget and these weights, gives the
-- prompt from `seat`, or why it gives none. It is put the prompt over a world
-- dealt by `prior` from what the seat sees, remembers (`memory`) and is told
-- by the question ('told'), as is the decision its seat's line began at, `kept`
-- ('followed'). It waits on `breathe` at each step, is timed by `clock` and
-- draws from `generator`, apart from the game's own.
-- Parun.AdviceSpec proves it reads nothing its seat cannot see.
advise :: (Monad m) => Registry.Registry m -> (SearchBudget.SearchBudget, Weights.Weights) -> Sample.Prior -> Sample.Memory -> Aim.Kept -> m () -> Contest.Clock m -> Generator.Generator -> PlayerId.PlayerId -> Asked.Asked GameState.GameState r -> m (Either Text.Text r)
advise registry (budget, weights) prior memory kept breathe clock generator seat asked = Game.playing generator $ do
  let known = told asked memory
      dealing = Sample.sample prior known seat
  world <- dealing (Asked.game asked)
  aiming <- traverse (\at -> (\began -> at {Aim.decisionGame = began}) <$> dealing (Aim.decisionGame at)) (Aim.aiming kept)
  let aim = Aim.MkAim {Aim.held = pure kept {Aim.aiming = aiming}, Aim.hold = const (pure ())}
      bot = Search.search registry budget weights prior (pure []) (pure known) aim (Game.underneath breathe) clock
  -- Only how many games enclose the prompt's is read (Choices.restartable).
  Answerer.unwrap bot asked {Asked.game = world, Asked.enclosing = world <$ Asked.enclosing asked}

-- | `memory` with each card the question names to its seat, which looks
-- through a library it cannot otherwise see (CR 701.23a).
told :: Asked.Asked GameState.GameState r -> Sample.Memory -> Sample.Memory
told asked memory =
  let gs = Asked.game asked
      named = do
        Just offer <- [Question.offer <$> Protocol.questionOf gs (Asked.prompt asked)]
        Just _ <- [Protocol.field "names" offer]
        Just cards <- [Protocol.field "from" offer >>= Protocol.arrayOf]
        Just oid <- fmap Offer.objectOf cards
        Just object <- [Engine.Game.lookupObject oid gs]
        Just printing <- [Sample.printingOf object gs]
        pure (oid, (Object.owner object, Object.zone object, printing))
   in memory {Sample.remembered = Map.union (Sample.remembered memory) (Map.fromList named)}

-- | What the search bot would keep had it given `answer` itself, as
-- Search.search keeps it: a priority action begins a line, each announcement
-- after it a step of it, and each payment what it still owes. Kept by the
-- seat whose answer it is; an answer chance or the engine gives keeps all.
followed :: Asked.Asked GameState.GameState r -> r -> Aim.Kept -> Aim.Kept
followed asked answer kept =
  let prompt = Asked.prompt asked
      gs = Asked.game asked
      written = Protocol.encodeAnswer prompt
   in case prompt of
        Prompt.ChooseAction {} -> Aim.nothingKept {Aim.aiming = Just (Aim.MkAiming gs answer [] [])}
        Prompt.Concede _ -> kept
        _
          | Just (_, _, Aim.MkLined every _) <- Aim.lined prompt ->
              let step = fst <$> Foldable.find ((== written answer) . written . snd) (take mostSteps every)
               in kept {Aim.aiming = (\at one -> at {Aim.stepsAnswered = Aim.stepsAnswered at <> [one]}) <$> Aim.aiming kept <*> step}
          | Just _ <- Payment.paymentPayer prompt -> kept {Aim.debts = Payment.answeredTo prompt answer gs (Payment.debtsAt prompt gs (Aim.debts kept))}
          | Maybe.isJust (AskedOf.deciderOf prompt) -> kept {Aim.aiming = Nothing}
          | otherwise -> kept

-- | The most answers to one prompt 'followed' looks through for the one given,
-- which a choice of many targets has more of than are worth finding: past it
-- the line is dropped, and the bot's playouts answer what follows.
mostSteps :: Int
mostSteps = 1000
