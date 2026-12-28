{-# LANGUAGE Safe #-}

-- Any amount paid as an ability resolves (CR 118.12), and what hangs on it: "you
-- may pay any amount of {E}", "you may pay {1}{W} any number of times".
module Parun.Oracle.Syntax.Paying where

import qualified Data.Foldable as Foldable
import qualified Data.Text as Text
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Cost as Syntax.Cost
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Prompting as Prompting
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Sentence as Sentence
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.PaidResource as PaidResource
import qualified Parun.Types.PayAny as PayAny
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | Where the amount is kept.
slot :: SlotName.SlotName
slot = SlotName.MkSlotName (Text.pack "paid")

-- | What is paid, given the words before and after it, and where "that many" is
-- how much was.
paying :: String -> Grammar PaidResource.PaidResource -> String -> Grammar PaidResource.PaidResource
paying before g after =
  let named r = case r of
        PaidResource.Energy -> Scope.tallying True ("amount of {E} paid", "") paid . Scope.tallying False ("{E} paid", "{E} paid") paid
        PaidResource.Life -> Scope.tallying True ("life paid", "") paid
        PaidResource.Mana _ -> \s -> s {Scope.much = Just paid}
      paid = Quantity.InSlot slot
   in Reference.noting named (Grammar.before before (Grammar.after g after))

-- | "You may pay any amount of {E}".
any_ :: Grammar PaidResource.PaidResource
any_ =
  paying
    "you may pay any amount of "
    (Grammar.choice [Grammar.exactly "{E}" PaidResource.Energy, Grammar.exactly "life" PaidResource.Life, mana (\m -> Foldable.length (ManaCost.unwrap m) == 1)])
    ""

-- | "You may pay {1}{W} any number of times".
often :: Grammar PaidResource.PaidResource
often = paying "you may pay " (mana (not . Foldable.null . ManaCost.unwrap)) " any number of times"

mana :: (ManaCost.ManaCost -> Bool) -> Grammar PaidResource.PaidResource
mana admits = Grammar.embed PaidResource.Mana (\r -> case r of PaidResource.Mana m -> Just m; _ -> Nothing) (Grammar.admitting (const admits) Syntax.Cost.mana)

clause :: Grammar PaidResource.PaidResource -> Grammar (Clause.Clause Card.Card Ability)
clause =
  Grammar.embed
    (\r -> Sentence.clause Optionality.Mandatory Nothing [Effect.PayAny PayAny.MkPayAny {PayAny.resource = r, PayAny.slot = slot, PayAny.linked = False, PayAny.payer = Reference.you, PayAny.upTo = Nothing}])
    (\c -> case Sentence.effects c of [Effect.PayAny p] -> Just (PayAny.resource p); _ -> Nothing)

-- | An amount paid and nothing hanging on it. Of life, another ability asks of
-- it (Maralen of the Mornsong Avatar), which its own words don't say.
freely :: Grammar (Clause.Clause Card.Card Ability)
freely = Grammar.mentioning "you may pay any amount of " (clause (Grammar.admitting (const (/= PaidResource.Life)) any_))

-- | "You may pay one or more {E}. If you do, ...", asked of whether any was.
gated :: Grammar [Effect] -> Grammar [Clause.Clause Card.Card Ability]
gated sentences =
  let some = paying "you may pay one or more " (Grammar.exactly "{E}" PaidResource.Energy) ""
   in Grammar.mentioning ". if you do, " (Sentence.two (clause (Grammar.choice [some, any_])) (hanging (Grammar.before ". if you do, " sentences)))

-- | What is done where any was paid.
hanging :: Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability)
hanging =
  let condition = Comparing.least 1 (Quantity.InSlot slot)
   in Grammar.embed (\es -> (Sentence.clause Optionality.Mandatory Nothing es) {Clause.condition = Just condition}) (Just . Sentence.effects)

-- | "... When you do, ..." and "When you pay this cost one or more times, ...",
-- a reflexive ability (CR 603.12).
prompting :: Grammar (Modal.Modal Card.Card Ability) -> Grammar [Clause.Clause Card.Card Ability]
prompting modal =
  let some = paying "you may pay one or more " (Grammar.exactly "{E}" PaidResource.Energy) ""
      then_ literal = hanging (Grammar.only (Prompting.whenDone literal modal))
   in Grammar.choice
        [ Grammar.mentioning ". when you do, " (Sentence.two (clause (Grammar.choice [some, any_])) (then_ ". when you do, ")),
          Grammar.mentioning ". when you pay this cost one or more times, " (Sentence.two (clause often) (then_ ". when you pay this cost one or more times, "))
        ]
