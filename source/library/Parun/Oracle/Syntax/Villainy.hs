{-# LANGUAGE Safe #-}

-- | Villainous choices (CR 701.55).
module Parun.Oracle.Syntax.Villainy where

import qualified Control.Monad as Monad
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Sentence as Sentence
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ChosenCardInHand as ChosenCardInHand
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.OrElse as OrElse
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity

type Grammar = Reference.Grammar

-- | "Each opponent faces a villainous choice \8212 That player discards a card,
-- or you draw a card" (CR 701.55a), the first of the two clauses at the place
-- given. Given what an option may say, and what it may say you may do.
facing :: Natural.Natural -> Grammar [Sentence.Effect] -> Grammar [Sentence.Effect] -> Grammar [Clause.Clause Card.Card Sentence.Ability]
facing place stated offered =
  let index = ClauseIndex.MkClauseIndex
      option who other es =
        (Sentence.clause Optionality.Mandatory Nothing es)
          { Clause.orElse = Just OrElse.MkOrElse {OrElse.siblings = Set.singleton (index other), OrElse.chooser = who, OrElse.villainous = True, OrElse.selection = CardSelection.ByChoice, OrElse.count = 1, OrElse.drafted = False, OrElse.forEach = Nothing}
          }
      make (who, (a, b)) = [option who (place + 1) a, option who place b]
      match cs = case cs of
        [a, b] -> fmap (\o -> (OrElse.chooser o, (Sentence.effects a, Sentence.effects b))) (Clause.orElse a)
        _ -> Nothing
      -- Several face it one at a time (CR 701.55d).
      named who s = case who of
        PlayerRef.InSlot slot -> s {Scope.person = Just slot}
        _ -> s {Scope.person = Just Target.facingSlot}
      one who = case who of
        PlayerRef.InSlot _ -> True
        PlayerRef.Relative relation -> relation == PlayerRelation.Opponent
        _ -> False
      whom = Reference.noting named (Grammar.admitting (const one) Reference.player)
      options = Sentence.undone said (Grammar.before ", or " said)
      said = Grammar.choice [stated, Grammar.before "you may " (declining offered)]
      after_ _ s = if Scope.person s == Just Target.facingSlot then s {Scope.person = Nothing} else s
   in Grammar.mentioning " faces a villainous choice \8212 " . Grammar.embed make match . Reference.noting after_ . Reference.forgetting $
        Grammar.both (Grammar.after whom " faces a villainous choice \8212 ") options

-- | What you may do in an option: a card put out of your hand is up to one, the
-- option itself being no "may" (CR 701.55b).
declining :: Grammar [Sentence.Effect] -> Grammar [Sentence.Effect]
declining =
  let counted from to es = case es of
        [Effect.MoveToZone m] | ObjectRef.ChosenCardInHand c <- MoveToZone.ref m -> do
          Monad.guard (ChosenCardInHand.count c == from)
          Just [Effect.MoveToZone m {MoveToZone.ref = ObjectRef.ChosenCardInHand c {ChosenCardInHand.count = to}}]
        _ -> Nothing
      any_ = HowMany.UpTo (Just (Quantity.Literal 1))
   in Grammar.partial (counted HowMany.one any_) (counted any_ HowMany.one)
