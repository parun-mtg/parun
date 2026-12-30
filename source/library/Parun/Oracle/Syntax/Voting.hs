{-# LANGUAGE Safe #-}

-- Votes (CR 701.38), and what is asked of them.
module Parun.Oracle.Syntax.Voting where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Vote as Vote
import qualified Parun.Types.VoteChoices as VoteChoices
import qualified Parun.Types.VoteObjects as VoteObjects
import qualified Parun.Types.VotePlayers as VotePlayers

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | "Starting with you, each player votes for time or knowledge", or in secret
-- "each player secretly votes for a player, then those votes are revealed" (CR
-- 701.38a).
vote :: Grammar Effect
vote =
  let make secret (choices, upToOne) = Effect.Vote Vote.MkVote {Vote.starter = Reference.you, Vote.choices = choices, Vote.secret = secret, Vote.upToOne = upToOne}
      match e = case e of
        Effect.Vote v -> Just (Vote.choices v, Vote.upToOne v)
        _ -> Nothing
      certain = Grammar.partial (\c -> Just (c, False)) (\(c, upToOne) -> Monad.guard (not upToOne) *> Just c)
      ballot =
        Grammar.choice
          [ certain (Grammar.choice [wordChoices, playerChoices, objectChoices (Cost.articled Noun.Permanent) Nothing, objectChoices (Grammar.after (Cost.articled Noun.Card) " in your graveyard") (Just (PlayerScope.Related PlayerRelation.You))]),
            Grammar.partial (\c -> Just (c, True)) (\(c, upToOne) -> Monad.guard upToOne *> Just c) (Grammar.before "up to one " (objectChoices (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Singular)) Nothing))
          ]
   in Reference.noting (\e s -> s {Scope.poll = fmap (polling . fst) (match e)}) . Reference.forgetting $
        Grammar.choice
          [ Grammar.embed (make False) match (Grammar.before "starting with you, each player votes for " ballot),
            Grammar.embed (make True) match (Grammar.before "each player secretly votes for " (Grammar.after ballot ", then those votes are revealed"))
          ]

-- | What the words after a vote ask its votes of.
polling :: VoteChoices.VoteChoices -> Scope.Poll
polling choices = case choices of
  VoteChoices.Words slots -> Scope.Words (NonEmpty.toList slots)
  VoteChoices.Players v -> Scope.Players (VotePlayers.slot v)
  VoteChoices.Objects v ->
    let noun = maybe "permanent" (const "card") (VoteObjects.graveyards v)
     in Scope.Objects (VoteObjects.slot v) (ListUtils.nubOrd (Text.pack noun : Foldable.concatMap Noun.callings (Noun.conjuncts (VoteObjects.filter v))))

-- | "Time or knowledge", "blue, black, red, or green".
wordChoices :: Grammar VoteChoices.VoteChoices
wordChoices =
  let letters =
        Grammar.MkGrammar
          { Grammar.opens = Grammar.anything,
            Grammar.parse = \s t ->
              let (word, rest) = Text.span Char.isAlpha t
               in Attempt.at t (Monad.guard (not (Text.null word)) *> [(SlotName.MkSlotName word, s, rest)]),
            Grammar.render = \s slot -> [(SlotName.unwrap slot, s)]
          }
      several slots = Monad.guard (Foldable.length slots > 1) *> NonEmpty.nonEmpty slots
   in Grammar.partial (fmap VoteChoices.Words . several) (\c -> case c of VoteChoices.Words slots -> several (NonEmpty.toList slots) *> Just (NonEmpty.toList slots); _ -> Nothing) (Grammar.listed "or" letters)

-- | "A player", "another player".
playerChoices :: Grammar VoteChoices.VoteChoices
playerChoices =
  let of_ another = VoteChoices.Players VotePlayers.MkVotePlayers {VotePlayers.another = another, VotePlayers.slot = SlotName.MkSlotName (Text.pack "votes")}
   in Grammar.choice [Grammar.exactly "a player" (of_ False), Grammar.exactly "another player" (of_ True)]

-- | "A nonland permanent you don't control", by the words for it, and the
-- graveyards it is a card in. Those with the most votes are kept.
objectChoices :: Grammar Noun.Conjunct -> Maybe PlayerScope.PlayerScope -> Grammar VoteChoices.VoteChoices
objectChoices described graveyards =
  Grammar.embed
    (\f -> VoteChoices.Objects VoteObjects.MkVoteObjects {VoteObjects.filter = f, VoteObjects.slot = Target.electedSlot, VoteObjects.anyVotes = False, VoteObjects.others = Nothing, VoteObjects.graveyards = graveyards})
    (\c -> case c of VoteChoices.Objects v -> Just (VoteObjects.filter v); _ -> Nothing)
    described

-- | "Time gets more votes", "knowledge gets more votes or the vote is tied", "no
-- creature got votes".
prevailing :: Grammar Condition.Type.Condition
prevailing =
  let votes = Quantity.InSlot
      more a b = Condition.Type.Compares (Compares.MkCompares (votes a) Comparison.AtLeast (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (votes b) (Quantity.Literal 1)))))
      tied a b = Condition.Type.Compares (Compares.MkCompares (votes a) Comparison.AtLeast (votes b))
      said a b = let name = Text.unpack (SlotName.unwrap a) in [Grammar.exactly (name <> " gets more votes") (more a b), Grammar.exactly (name <> " gets more votes or the vote is tied") (tied a b)]
      among s = Grammar.choice $ case Scope.poll s of
        Just (Scope.Words [a, b]) -> said a b <> said b a
        Just (Scope.Objects slot nouns) -> fmap (\noun -> Grammar.exactly ("no " <> Text.unpack noun <> " got votes") (Comparing.compares (Quantity.BoundCount slot) Comparison.Exactly 0)) nouns
        _ -> []
   in Grammar.MkGrammar {Grammar.opens = Grammar.anything, Grammar.parse = \s t -> Grammar.parse (among s) s t, Grammar.render = \s c -> Grammar.render (among s) s c}
