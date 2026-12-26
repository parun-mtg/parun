{-# LANGUAGE Safe #-}

-- Votes (CR 701.38), and what is asked of them.
module Parun.Oracle.Syntax.Voting where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Text as Text
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Vote as Vote
import qualified Parun.Types.VoteChoices as VoteChoices

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | "Starting with you, each player votes for time or knowledge" (CR 701.38a),
-- after which the words are votes.
vote :: Grammar Effect
vote =
  let letters =
        Grammar.MkGrammar
          { Grammar.opens = Grammar.anything,
            Grammar.parse = \s t ->
              let (word, rest) = Text.span Char.isAlpha t
               in Attempt.at t (Monad.guard (not (Text.null word)) *> [(SlotName.MkSlotName word, s, rest)]),
            Grammar.render = \s slot -> [(SlotName.unwrap slot, s)]
          }
      make (a, b) = Effect.Vote Vote.MkVote {Vote.starter = Reference.you, Vote.choices = VoteChoices.Words (a :| [b]), Vote.secret = False, Vote.upToOne = False}
      match e = case e of
        Effect.Vote v | VoteChoices.Words (a :| [b]) <- Vote.choices v -> Just (a, b)
        _ -> Nothing
   in Reference.noting (\e s -> s {Scope.ballot = foldMap (\(a, b) -> [a, b]) (match e)}) . Reference.forgetting $
        Grammar.embed make match (Grammar.before "starting with you, each player votes for " (Grammar.both (Grammar.after letters " or ") letters))

-- | "Time gets more votes", "knowledge gets more votes or the vote is tied".
prevailing :: Grammar Condition.Type.Condition
prevailing =
  let votes = Quantity.InSlot
      more a b = Condition.Type.Compares (Compares.MkCompares (votes a) Comparison.AtLeast (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (votes b) (Quantity.Literal 1)))))
      tied a b = Condition.Type.Compares (Compares.MkCompares (votes a) Comparison.AtLeast (votes b))
      said a b = let name = Text.unpack (SlotName.unwrap a) in [Grammar.exactly (name <> " gets more votes") (more a b), Grammar.exactly (name <> " gets more votes or the vote is tied") (tied a b)]
      among s = case Scope.ballot s of
        [a, b] -> Grammar.choice (said a b <> said b a)
        _ -> Grammar.choice []
   in Grammar.MkGrammar {Grammar.opens = Grammar.anything, Grammar.parse = \s t -> Grammar.parse (among s) s t, Grammar.render = \s c -> Grammar.render (among s) s c}
